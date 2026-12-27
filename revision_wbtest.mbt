///|
test "revision equivalence rebuilds reversed variable orders" {
  let old = compile([Event(0), Event(1), Not(1), And(0, 2)], 2)
  let renamed = compile([Event(0), Event(1), Not(0), And(2, 1)], 2)
  let result = old.compare_revision(renamed, [0, 1], [1, 0], 2)
  assert_true(result.equivalent)
  assert_eq(result.changed.satisfying_assignment(), None)
}

///|
test "equal probability revisions have opposite reproducible differences" {
  let old = compile([Event(0), Event(1), Not(1), And(0, 2)], 2)
  let new = compile([Event(0), Event(1), Not(0), And(2, 1)], 2)
  let delta = old.compare_revision(new, [0, 1], [0, 1], 2)
  assert_true(!delta.equivalent)
  assert_eq(delta.added.probability([0.5, 0.5]), 0.25)
  assert_eq(delta.removed.probability([0.5, 0.5]), 0.25)
  assert_eq(delta.changed.probability([0.5, 0.5]), 0.5)
  assert_eq(delta.added.satisfying_assignment(), Some([false, true]))
  assert_eq(delta.removed.satisfying_assignment(), Some([true, false]))
  assert_true(delta.added.evaluate([false, true]))
  // Logical change survives even when every counterexample has zero mass.
  assert_eq(delta.changed.probability([0.0, 0.0]), 0.0)
  assert_true(!delta.equivalent)
}

///|
test "revision identities reject collapse and support declared added variables" {
  let old = compile([Event(0)], 1)
  let new = compile([Event(0), Event(1), Or(0, 1)], 2)
  let delta = old.compare_revision(new, [0], [0, 1], 2)
  assert_eq(delta.added.satisfying_assignment(), Some([false, true]))
  assert_eq(delta.removed.satisfying_assignment(), None)
  for
    (left, right, count) in [
      ([0], [0, 0], 1),
      ([0], [0, 2], 2),
      ([], [0, 1], 2),
      ([0], [0, 1], 3),
    ] {
    try old.compare_revision(new, left, right, count) catch {
      InvalidGraph => ()
      e => raise e
    } noraise {
      _ => fail("invalid identity mapping accepted")
    }
  }
}

///|
test "directional witness clears redundant path conditions" {
  let old = compile([Event(0)], 1)
  let new = compile([Event(0), Event(1), Event(2), Or(0, 1), Or(2, 3)], 3)
  let delta = old.compare_revision(new, [0], [0, 1, 2], 3)
  guard delta.added.sufficient_witness() is Some(proof) else {
    fail("missing added region")
  }
  assert_eq(proof.assignment, [false, false, true])
  assert_eq(proof.conditions.map(fn(c) { c.variable }), [0, 2])
  for b in [false, true] {
    assert_true(delta.added.evaluate([false, b, true]))
  }
  for c in proof.conditions {
    assert_false(delta.added.evaluate(c.without))
    for other in proof.conditions {
      let i = other.variable
      assert_eq(c.without[i] != proof.assignment[i], c.variable == i)
    }
  }
  assert_true(delta.removed.sufficient_witness() is None)
}

///|
test "a refutation may also need to change an unconstrained event" {
  let graph = compile([Event(0), Event(1), And(0, 1), Not(2)], 2)
  guard graph.sufficient_witness() is Some(proof) else { fail("no witness") }
  assert_eq(proof.assignment, [false, false])
  assert_eq(proof.conditions.length(), 1)
  assert_eq(proof.conditions[0].variable, 0)
  assert_eq(proof.conditions[0].without, [true, true])
}

///|
test "constant behavior has empty proof or no proof" {
  let always = compile([Event(0), Not(0), Or(0, 1)], 1)
  let never = compile([Event(0), Not(0), And(0, 1)], 1)
  guard always.sufficient_witness() is Some(proof) else { fail("no witness") }
  assert_true(proof.conditions.is_empty())
  assert_true(never.sufficient_witness() is None)
}

///|
test "128 identities and 2^64 alternative explanations need one witness" {
  let gates : Array[Gate] = []
  for pair in 0..<64 {
    let start = gates.length()
    gates.push(Event(pair * 2))
    gates.push(Event(pair * 2 + 1))
    gates.push(Or(start, start + 1))
    if pair > 0 {
      gates.push(And(start - 1, start + 2))
    }
  }
  let graph = compile(gates, 128)
  guard graph.sufficient_witness() is Some(proof) else { fail("no witness") }
  assert_true(graph.verify_witness(proof))
  assert_eq(proof.conditions.length(), 64)
  for index, condition in proof.conditions {
    assert_eq(condition.variable, 2 * index + 1)
    assert_true(proof.assignment[condition.variable])
    assert_false(graph.evaluate(condition.without))
  }
}

///|
test "all 256 three-event functions have sufficient and irredundant explanations" {
  // The eight-bit truth mask is the oracle. Build the input as a sum of
  // minterms and check the proof against the bits, independently of the BDD.
  let states = Array::makei(8, fn(i) {
    [(i & 4) != 0, (i & 2) != 0, (i & 1) != 0]
  })
  for mask in 0..<256 {
    let gates : Array[Gate] = [
      Event(0),
      Event(1),
      Event(2),
      Not(0),
      Not(1),
      Not(2),
      And(0, 3),
    ]
    let mut first = -1
    for index, state in states {
      if (mask & (1 << index)) == 0 {
        continue
      }
      if first == -1 {
        first = index
      }
      let start = gates.length()
      gates.push(
        And(if state[0] { 0 } else { 3 }, if state[1] { 1 } else { 4 }),
      )
      gates.push(And(start, if state[2] { 2 } else { 5 }))
      gates.push(Or(start - 1, start + 1))
    }
    let graph = compile(gates, 3)
    guard graph.sufficient_witness() is Some(proof) else {
      assert_eq(mask, 0)
      continue
    }
    assert_true(graph.verify_witness(proof))
    for i in 0..<proof.conditions.length() {
      let fewer = []
      for j, term in proof.conditions {
        if i != j {
          fewer.push(term)
        }
      }
      assert_false(graph.verify_witness({ ..proof, conditions: fewer, }))
    }
    assert_true(first >= 0)
    assert_eq(proof.assignment, states[first])
    for index, state in states {
      if proof.conditions.all(fn(c) {
          state[c.variable] == proof.assignment[c.variable]
        }) {
        assert_true((mask & (1 << index)) != 0)
      }
    }
    for dropped in proof.conditions {
      guard states.search(dropped.without) is Some(index) else {
        fail("invalid refutation")
      }
      assert_eq(mask & (1 << index), 0)
      for kept in proof.conditions {
        let i = kept.variable
        assert_eq(
          dropped.without[i] != proof.assignment[i],
          dropped.variable == i,
        )
      }
    }
  }
}

///|
test "an independently supplied explanation need not match extraction order" {
  let graph = compile([Event(0), Event(1), Or(0, 1)], 2)
  // Low-first extraction would instead set the second event.
  let proof : SufficientWitness = {
    assignment: [true, true],
    conditions: [{ variable: 0, without: [false, false], }],
  }
  assert_true(graph.verify_witness(proof))
  // Flipping only the first event leaves the second one true.
  assert_false(
    graph.verify_witness({
      ..proof,
      conditions: [{ variable: 0, without: [false, true], }],
    }),
  )
}

///|
test "malformed and cross-region proofs fail without indexing invalid states" {
  let graph = compile([Event(0), Event(1), And(0, 1)], 2)
  let opposite = compile([Event(0), Event(1), And(0, 1), Not(2)], 2)
  guard graph.sufficient_witness() is Some(proof) else { fail("no proof") }
  let a = proof.conditions[0]
  let b = proof.conditions[1]
  assert_true(graph.verify_witness({ ..proof, conditions: [b, a], }))
  assert_false(opposite.verify_witness(proof))
  assert_false(graph.verify_witness({ ..proof, assignment: [true], }))
  for
    invalid in [
      [a, a],
      [{ ..a, variable: -1, }, b],
      [a, { ..b, variable: 2, }],
      [a, { ..b, without: [false], }],
      [a, { ..b, without: [false, false], }],
    ] {
    assert_false(graph.verify_witness({ ..proof, conditions: invalid, }))
  }
}
