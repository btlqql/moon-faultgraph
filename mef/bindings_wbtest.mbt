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

///|
test "repeated references retain distinct formula positions" {
  let source =
    #|<opsa-mef><define-fault-tree name="T">
    #|<define-gate name="Top"><or><basic-event name="A"/><and><basic-event name="A"/><not><basic-event name="A"/></not></and></or></define-gate>
    #|</define-fault-tree><model-data><define-basic-event name="A"><float value="0.1"/></define-basic-event></model-data></opsa-mef>
  let bindings = parse_static(source).bindings()
  assert_eq(bindings.length(), 3)
  assert_eq(bindings[0].formula_path, "formula/0")
  assert_eq(bindings[1].formula_path, "formula/1/0")
  assert_eq(bindings[2].formula_path, "formula/1/1/0")
  assert_true(
    bindings.all(fn(b) { b.context == "T.Top" && b.resolved_path == "A" }),
  )
}
