"""Validate both MEF documents against the upstream grammar, then review them."""

import argparse
import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

from validate_mef_standard import DEFAULT_CACHE, ROOT, XML_LIMIT, snapshot_inputs, validation


def unique_fields(pairs):
    fields = {}
    for key, value in pairs:
        if key in fields:
            raise ValueError(f"duplicate request field: {key}")
        fields[key] = value
    return fields


def review(request, cache):
    with request.open("rb") as file:
        data = file.read(XML_LIMIT + 1)
    if len(data) > XML_LIMIT:
        raise ValueError(f"request is larger than {XML_LIMIT} bytes")
    model = json.loads(data.decode("utf-8"), object_pairs_hook=unique_fields)
    selected = model["revision_review"]
    sides = [selected[side] for side in ("baseline", "revision")]
    sources = [request.parent / entry["mef"] for entry in sides]
    cache = cache.resolve()
    cache.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix="review-", dir=cache) as directory:
        workspace = Path(directory)
        inputs = snapshot_inputs(workspace, sources)
        standard = validation(workspace, cache, inputs)
        if not standard["valid"]:
            return {"ok": False, "stage": "schema", "standard_validation": standard}

        # Feed MoonBit the same byte snapshots that Jing inspected.
        for entry, (_, snapshot) in zip(sides, inputs, strict=True):
            entry["mef"] = str(snapshot)
        staged = workspace / "request.json"
        staged.write_text(json.dumps(model), encoding="utf-8")
        run = subprocess.run(
            ["moon", "run", "cmd/main", "--target", "js", "--", str(staged)],
            cwd=ROOT, capture_output=True, encoding="utf-8", errors="replace", timeout=120,
        )
        if run.stderr:
            sys.stderr.write(run.stderr)
        try:
            report = json.loads(run.stdout)
        except json.JSONDecodeError:
            return {
                "ok": False, "stage": "static_review", "standard_validation": standard,
                "diagnostics": run.stdout.strip() or "MoonBit did not return a JSON report",
            }
        report["standard_validation"] = standard
        if run.returncode or report.get("ok") is not True:
            report.update(ok=False, stage="static_review")
        return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("request", type=Path)
    parser.add_argument("--cache-dir", type=Path, default=DEFAULT_CACHE)
    args = parser.parse_args()
    try:
        report = review(args.request.resolve(), args.cache_dir)
    except (KeyError, TypeError, OSError, ValueError, subprocess.SubprocessError) as error:
        report = {"ok": False, "stage": "preflight", "diagnostics": str(error)}
    print(json.dumps(report, ensure_ascii=True, indent=2))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
