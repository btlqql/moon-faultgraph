///|
test "binding provenance records exact declaration rather than shared spelling" {
  let model = parse_static(scoped_trees, top="Plant.Top")
  assert_true(model.basic_event_paths().contains("Plant.TrainA.Failure"))
  assert_true(model.basic_event_paths().contains("Plant.TrainB.Unit.Failure"))
  assert_true(model.basic_event_paths().contains("Failure"))
  let bindings = model.bindings()
  assert_true(
    bindings.any(fn(b) {
      b.context == "Plant.TrainA.Check" &&
      b.reference == "Failure" &&
      b.scope == "Plant.TrainA" &&
      b.resolved_path == "Plant.TrainA.Failure" &&
      b.resolved_kind == "define-basic-event"
    }),
  )
  assert_true(
    bindings.any(fn(b) {
      b.context == "Aux.Backup" &&
      b.reference == "Failure" &&
      b.resolved_path == "Failure"
    }),
  )
  let snapshot = model.basic_event_paths()
  snapshot.clear()
  assert_true(!model.basic_event_paths().is_empty())
}
