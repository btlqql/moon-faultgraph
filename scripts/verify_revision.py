"""Independent exhaustive oracle for revision audit. Python stdlib only.

Truth is evaluated from generated source formulas, not MoonBit BDDs or reports.
All generated XML is synthetic and can be redistributed under this repository's license.
"""
from __future__ import annotations

import copy
import itertools
import json
import math
import os
from pathlib import Path
import random
import subprocess
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parents[1]
WORK = ROOT / "_build" / "revision-oracle"
WORK.mkdir(parents=True, exist_ok=True)
MOON = os.environ.get("MOON_BIN", "moon")
RNG = random.Random(20261207)


def run(request, expected=True):
    path = WORK / "request.json"
    path.write_text(json.dumps(request), encoding="utf-8")
    process = subprocess.run(
        ["node", str(ROOT / "_build/js/debug/build/cmd/main/main.js"), str(path)],
        cwd=ROOT, text=True, encoding="utf-8", capture_output=True,
    )
    result = json.loads(process.stdout)
    assert result["ok"] == expected and (process.returncode == 0) == expected, (result, process.stderr)
    return result


def formula_tree(variables):
    nodes = [("event", i) for i in variables]
    for _ in range(12):
        op = RNG.choice(("and", "or", "not", "xor", "nand", "nor", "atleast"))
        a, b = RNG.randrange(len(nodes)), RNG.randrange(len(nodes))
        nodes.append((op, a) if op == "not" else (op, a, b, RNG.choice((1, 2))))
    return nodes


def truth(nodes, assignment):
    result = []
    for node in nodes:
        op, a, *rest = node
        if op == "event":
            value = assignment[a]
        elif op == "not":
            value = not result[a]
        else:
            b, threshold = rest
            left, right = result[a], result[b]
            value = {
                "and": left and right, "or": left or right,
                "xor": left != right, "nand": not (left and right),
                "nor": not (left or right), "atleast": int(left) + int(right) >= threshold,
            }[op]
        result.append(value)
    return result[-1]


def check_explanation(witness, desired, states, names):
    """Recompute every completion and each counterfactual from the source formulas."""
    matches = [bits for bits, (outcome, _) in states.items() if outcome == desired]
    assert (witness is not None) == bool(matches)
    if not matches:
        return
    # Product order lists False before True, including identities omitted by a formula.
    assert witness["verified"] is True
    assert [row["id"] for row in witness["assignment"]] == names
    seed = tuple(row["occurs"] for row in witness["assignment"])
    assert seed == matches[0]
    assert (witness["baseline_top"], witness["revision_top"]) == desired
    conditions = witness["sufficient_conditions"]
    fixed = {names.index(row["id"]): row["occurs"] for row in conditions}
    assert len(fixed) == len(conditions) and list(fixed) == sorted(fixed)
    assert all(seed[i] == value for i, value in fixed.items())
    assert witness["free_ids"] == [name for i, name in enumerate(names) if i not in fixed]
    covered = 0.0
    for bits, (outcome, weight) in states.items():
        if all(bits[i] == value for i, value in fixed.items()):
            assert outcome == desired, (witness, bits, outcome)
            covered += weight
    assert math.isclose(witness["condition_probability"], covered, abs_tol=1e-12)
    for row in conditions:
        without = row["without"]
        flips = without["flip_ids"]
        assert flips == [name for name in names if name in flips]
        assert set(flips) - set(witness["free_ids"]) == {row["id"]}
        alternative = tuple(bit != (name in flips) for bit, name in zip(seed, names))
        outcome, _ = states[alternative]
        assert outcome != desired
        assert (without["baseline_top"], without["revision_top"]) == outcome


def write_model(name, variables, nodes):
    declaration_order = list(variables)
    RNG.shuffle(declaration_order)
    declarations = [f'<define-basic-event name="E{i}" role="private"><float value="0.5"/></define-basic-event>'
                    for i in declaration_order]
    for index, node in enumerate(nodes):
        op, a, *rest = node
        if op == "event":
            body = f'<basic-event name="E{a}"/>'
        elif op == "not":
            body = f'<not><gate name="G{a}"/></not>'
        else:
            b, threshold = rest
            attr = f' min="{threshold}"' if op == "atleast" else ""
            body = f'<{op}{attr}><gate name="G{a}"/><gate name="G{b}"/></{op}>'
        declarations.append(f'<define-gate name="G{index}" role="private">{body}</define-gate>')
    declarations.append(f'<define-gate name="Top" role="private"><gate name="G{len(nodes)-1}"/></define-gate>')
    path = WORK / f"{name}.xml"
    path.write_text(f'<opsa-mef><define-fault-tree name="{escape(name)}">' + "".join(declarations)
                    + "</define-fault-tree></opsa-mef>", encoding="utf-8")
    return {"mef": path.name, "top": f"{name}.Top"}


subprocess.run([MOON, "build", "--target", "js", "--deny-warn"], cwd=ROOT, check=True)
summary = []
explanations = 0
relaxations = 0
with_free_events = 0
for case in range(96):
    count = RNG.randrange(1, 7)
    universe = list(range(count))
    left_vars = [i for i in universe if RNG.random() < .75] or [universe[0]]
    right_vars = [i for i in universe if i not in left_vars or RNG.random() < .75] or [universe[-1]]
    left_nodes = formula_tree(left_vars)
    if case % 3 == 0:
        right_vars = left_vars.copy()
        right_nodes = left_nodes.copy()
    else:
        right_nodes = formula_tree(right_vars)
    identities = sorted(set(left_vars + right_vars))
    probabilities = {i: RNG.choice((0.0, .03, .2, .5, .8, 1.0)) for i in identities}
    order = identities.copy()
    RNG.shuffle(order)
    review = {
        "profile": "moonfaultgraph-static-revision/1",
        "baseline": write_model("Baseline", left_vars, left_nodes),
        "revision": write_model("Revision", right_vars, right_nodes),
        "identities": [{"id": f"physical-{i}", "baseline": f"Baseline.E{i}" if i in left_vars else None,
                        "revision": f"Revision.E{i}" if i in right_vars else None,
                        "probability": probabilities[i]} for i in order],
    }
    report = run({"revision_review": review})
    sums = dict(baseline_probability=0.0, revision_probability=0.0, added_probability=0.0,
                removed_probability=0.0, changed_probability=0.0)
    differences = False
    states = {}
    for bits in itertools.product((False, True), repeat=len(order)):
        assignment = dict(zip(order, bits))
        old, new = truth(left_nodes, assignment), truth(right_nodes, assignment)
        weight = math.prod(probabilities[i] if assignment[i] else 1 - probabilities[i] for i in identities)
        states[bits] = ((old, new), weight)
        for key, condition in zip(sums, (old, new, new and not old, old and not new, old != new)):
            if condition:
                sums[key] += weight
        differences |= old != new
    assert report["equivalent"] == (not differences), (case, report)
    for key, expected in sums.items():
        assert math.isclose(report[key], expected, abs_tol=1e-12), (case, key, report[key], expected)
    assert math.isclose(report["revision_probability"] - report["baseline_probability"],
                        report["added_probability"] - report["removed_probability"], abs_tol=1e-12)
    for key, desired in (("added_counterexample", (False, True)), ("removed_counterexample", (True, False))):
        witness = report[key]
        check_explanation(witness, desired, states, [f"physical-{i}" for i in order])
        if witness:
            explanations += 1
            relaxations += len(witness["sufficient_conditions"])
            with_free_events += int(bool(witness["free_ids"]))
    summary.append({"case": case, "variables": len(identities), "equivalent": report["equivalent"]})

# Scope drift: unchanged scalar risk is not a proof of logical equivalence.
review = json.loads((ROOT / "examples/revision-review.json").read_text(encoding="utf-8"))
for side in ("baseline", "revision"):
    review["revision_review"][side]["mef"] = str(ROOT / "examples" / review["revision_review"][side]["mef"])
report = run(review)
assert not report["equivalent"]
assert math.isclose(report["baseline_probability"], .118)
assert math.isclose(report["revision_probability"], .118)
assert math.isclose(report["added_probability"], .0882)
assert math.isclose(report["removed_probability"], .0882)
assert any(b["reference"] == "Power" and b["resolved_path"] == "Plant.TrainA.Power" for b in report["baseline_bindings"])
assert any(b["reference"] == "Power" and b["resolved_path"] == "Plant.TrainB.Power" for b in report["revision_bindings"])
changes = report["binding_changes"]
assert len(changes) == 3
assert any(change["change"] == "changed_site" and
           change["baseline"]["context"] == change["revision"]["context"] == "Plant.Top" and
           change["baseline"]["resolved_path"] == "Plant.TrainA.Trip" and
           change["revision"]["resolved_path"] == "Plant.TrainB.Trip" for change in changes)
assert any(change["change"] == "removed_site" and change["baseline_identity"] == "train-a" for change in changes)
assert any(change["change"] == "added_site" and change["revision_identity"] == "train-b" for change in changes)
(WORK / "scope-drift-report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
equivalent = copy.deepcopy(review)
equivalent["revision_review"]["revision"]["mef"] = str(ROOT / "examples/revision-equivalent.xml")
assert run(equivalent)["equivalent"]

# A local declaration shadows a public event without changing the spelling or
# reference position. The paired audit must reveal the changed physical identity.
shadow_before = '''<opsa-mef><define-fault-tree name="T">
<define-gate name="Top"><basic-event name="Power"/></define-gate>
<define-component name="Backup" role="private"><define-basic-event name="Power"><float value="0.1"/></define-basic-event></define-component>
</define-fault-tree><model-data><define-basic-event name="Power"><float value="0.1"/></define-basic-event></model-data></opsa-mef>'''
shadow_after = '''<opsa-mef><define-fault-tree name="T">
<define-gate name="Top"><basic-event name="Power"/></define-gate>
<define-basic-event name="Power" role="private"><float value="0.1"/></define-basic-event>
</define-fault-tree><model-data><define-basic-event name="Power"><float value="0.1"/></define-basic-event></model-data></opsa-mef>'''
(WORK / "shadow-before.xml").write_text(shadow_before, encoding="utf-8")
(WORK / "shadow-after.xml").write_text(shadow_after, encoding="utf-8")
shadow = {"revision_review": {
    "profile": "moonfaultgraph-static-revision/1",
    "baseline": {"mef": "shadow-before.xml", "top": "T.Top"},
    "revision": {"mef": "shadow-after.xml", "top": "T.Top"},
    "identities": [
        {"id": "source-a", "baseline": "Power", "revision": "Power", "probability": .1},
        {"id": "source-b", "baseline": "T.Backup.Power", "revision": "T.Power", "probability": .1},
    ],
}}
shadow_report = run(shadow)
assert not shadow_report["equivalent"]
assert len(shadow_report["binding_changes"]) == 1
changed = shadow_report["binding_changes"][0]
assert changed["change"] == "changed_site"
assert changed["baseline"]["formula_path"] == changed["revision"]["formula_path"] == "formula"
assert changed["baseline"]["reference"] == changed["revision"]["reference"] == "Power"
assert changed["baseline_identity"] == "source-a" and changed["revision_identity"] == "source-b"

# A declaration rename is a changed reference site, not an identity change.
(WORK / "renamed.xml").write_text(shadow_before.replace('name="Power"', 'name="Supply"'), encoding="utf-8")
renamed = copy.deepcopy(shadow)
renamed["revision_review"]["revision"]["mef"] = "renamed.xml"
renamed["revision_review"]["identities"][0]["revision"] = "Supply"
renamed["revision_review"]["identities"][1]["revision"] = "T.Backup.Supply"
renamed_report = run(renamed)
assert renamed_report["equivalent"]
assert len(renamed_report["binding_changes"]) == 1
assert renamed_report["binding_changes"][0]["baseline_identity"] == "source-a"
assert renamed_report["binding_changes"][0]["revision_identity"] == "source-a"
unchanged = copy.deepcopy(shadow)
unchanged["revision_review"]["revision"] = copy.deepcopy(unchanged["revision_review"]["baseline"])
unchanged["revision_review"]["identities"][1]["revision"] = "T.Backup.Power"
assert run(unchanged)["binding_changes"] == []

# Identity assumptions must be explicit and complete. Invalid maps fail closed.
invalid = []
for field, value in (("baseline", "Plant.*.Power"), ("revision", "Power")):
    bad = copy.deepcopy(review)
    bad["revision_review"]["identities"][1][field] = value
    invalid.append(bad)
bad = copy.deepcopy(review)
bad["revision_review"]["identities"].pop()
invalid.append(bad)
bad = copy.deepcopy(review)
bad["revision_review"]["identities"].append(copy.deepcopy(bad["revision_review"]["identities"][1]))
invalid.append(bad)
bad = copy.deepcopy(review)
bad["revision_review"]["identities"][1]["revision"] = "Plant.TrainB.Power"
invalid.append(bad)
bad = copy.deepcopy(review)
bad["revision_review"]["profile"] = "moonfaultgraph-static-revision/2"
invalid.append(bad)
bad = copy.deepcopy(review)
bad["revision_review"]["auto_match"] = True
invalid.append(bad)
for request in invalid:
    run(request, expected=False)

result = {"seed": 20261207, "generated_cases": summary, "invalid_identity_requests": len(invalid),
          "explanations": explanations, "relaxations": relaxations, "with_free_events": with_free_events,
          "paired_binding_audit": {"moved_gate": True, "same_spelling_shadow": True,
                                   "identity_preserving_rename": True, "unchanged_empty": True},
          "scope_drift": {key: report[key] for key in ("equivalent", "baseline_probability", "revision_probability",
                                                     "added_probability", "removed_probability", "changed_probability")}}
(WORK / "comparison.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
print(f"Verified {len(summary)} independent truth tables, witnesses, paired binding changes, scoped drift, equivalent rewrite and {len(invalid)} rejected maps.")
print(f"Checked {explanations} sufficient explanations ({with_free_events} with free events) and {relaxations} refutations.")
