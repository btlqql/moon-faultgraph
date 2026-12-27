///|
/// The original trip depends on A. The revised one trips on A, B or C.
/// For a *new* trip, A must be working. Either B or C failing suffices.
fn main {
  try {
    let old = @fg.compile([@fg.Event(0)], 1)
    let revised = @fg.compile(
      [@fg.Event(0), @fg.Event(1), @fg.Event(2), @fg.Or(0, 1), @fg.Or(2, 3)],
      3,
    )
    let delta = old.compare_revision(revised, [0], [0, 1, 2], 3)
    guard delta.added.sufficient_witness() is Some(proof) else {
      fail("missing added region")
    }
    assert_true(delta.added.verify_witness(proof))
    assert_false(delta.removed.verify_witness(proof))
    assert_eq(proof.assignment, [false, false, true])
    assert_eq(proof.conditions.map(fn(c) { c.variable }), [0, 2])
    for b in [false, true] {
      assert_false(old.evaluate([false]))
      assert_true(revised.evaluate([false, b, true]))
    }
    // A single working A cannot by itself force a new trip.
    let incomplete = { ..proof, conditions: [proof.conditions[0]], }
    assert_false(delta.added.verify_witness(incomplete))
    println("verified: A=false C=true B=free; incomplete proof rejected")
  } catch {
    error => abort(error.to_string())
  }
}
