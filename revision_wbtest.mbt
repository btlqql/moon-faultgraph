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
