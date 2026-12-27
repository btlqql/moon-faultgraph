"""Exercise acceptance, schema rejection and scope rejection across both stages."""

import argparse
from hashlib import sha256
import json
import math
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

from validate_mef_standard import DEFAULT_CACHE, ROOT, SCHEMA_VERSION


def run(script, *paths, cache, succeeds):
    result = subprocess.run(
        [sys.executable, "-B", str(ROOT / "scripts" / script), "--cache-dir", str(cache), *map(str, paths)],
        cwd=ROOT, check=False, capture_output=True, encoding="utf-8", timeout=180,
    )
    if (result.returncode == 0) != succeeds:
        raise AssertionError(result.stdout + result.stderr)
    return json.loads(result.stdout)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache-dir", type=Path, default=DEFAULT_CACHE)
    args = parser.parse_args()
    cache = args.cache_dir.resolve()
    cache.mkdir(parents=True, exist_ok=True)
    examples = ROOT / "examples"
    request = examples / "revision-review.json"
    event_tree = examples / "mef-schema-event-tree.xml"
    report = run("review_revision.py", request, cache=cache, succeeds=True)
    assert report["standard_validation"]["version"] == SCHEMA_VERSION
    assert report["equivalent"] is False
    assert report["added_counterexample"]["verified"] is True
    assert report["removed_counterexample"]["verified"] is True
    for document in report["standard_validation"]["documents"]:
        assert document["sha256"] == sha256(Path(document["path"]).read_bytes()).hexdigest()
        assert document["valid"]

    rewrite = run("review_revision.py", examples / "revision-equivalent-review.json", cache=cache, succeeds=True)
    assert rewrite["standard_validation"]["valid"] and rewrite["equivalent"] is True
    assert rewrite["added_counterexample"] is None and rewrite["removed_counterexample"] is None

    relay = run("review_revision.py", examples / "revision-relay-review.json", cache=cache, succeeds=True)
    assert relay["standard_validation"]["valid"]
    proof = relay["added_counterexample"]
    assert proof["verified"] is True
    assert proof["free_ids"] == ["train-b"]
    assert [(row["id"], row["occurs"]) for row in proof["sufficient_conditions"]] == [
        ("grid", False), ("train-a", False), ("relay", True)
    ]
    assert math.isclose(proof["condition_probability"], .03528)
    assert math.isclose(relay["added_probability"], .119952)
    assert math.isclose(relay["removed_probability"], .084672)

    grammar = run("validate_mef_standard.py", event_tree, cache=cache, succeeds=True)
    assert grammar["valid"]

    with TemporaryDirectory(dir=cache, prefix="test-") as directory:
        workspace = Path(directory)
        changed = workspace / "request.json"
        case = json.loads(request.read_bytes())
        selected = case["revision_review"]
        selected["revision"]["mef"] = str(examples / selected["revision"]["mef"])
        selected["baseline"]["mef"] = str(event_tree)
        changed.write_text(json.dumps(case), encoding="utf-8")
        semantic_rejection = run("review_revision.py", changed, cache=cache, succeeds=False)
        assert semantic_rejection["stage"] == "static_review"
        assert semantic_rejection["standard_validation"]["valid"]

        invalid = workspace / "schema-invalid.xml"
        invalid.write_text("<opsa-mef><unknown-field/></opsa-mef>", encoding="utf-8")
        selected["baseline"]["mef"] = str(invalid)
        changed.write_text(json.dumps(case), encoding="utf-8")
        schema_rejection = run("review_revision.py", changed, cache=cache, succeeds=False)
        assert schema_rejection["stage"] == "schema"
        assert [doc["valid"] for doc in schema_rejection["standard_validation"]["documents"]] == [False, True]

    print(f"{SCHEMA_VERSION}: both revision inputs validated before MoonBit; counterexamples returned")
    print("Relay revision verified: three sufficient conditions, one free event, coverage 0.03528")
    print("Event-tree XML passed the official grammar and received an explicit static-profile rejection")
    print("Well-formed XML with an unknown MEF element stopped at the schema gate")


if __name__ == "__main__":
    sys.exit(main())
