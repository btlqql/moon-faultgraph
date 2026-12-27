///|
fn exact_fields(
  fields : Map[String, Json],
  allowed : Array[String],
) -> Unit raise {
  for name, _ in fields {
    if !allowed.contains(name) {
      fail("unsupported revision field " + name)
    }
  }
}

///|
fn object(value : Json) -> Map[String, Json] raise {
  guard value is Object(fields) else { fail("expected object") }
  fields
}

///|
fn text(value : Json) -> String raise {
  guard value is String(value) else { fail("expected string") }
  value
}

///|
fn revision_model(
  value : Json,
  request_path : String,
) -> @mef.StaticModel raise {
  let fields = object(value)
  exact_fields(fields, ["mef", "top"])
  let source = text(field(value, "mef"))
  let top = requested_top(fields)
  @mef.parse_static(read_input(resolve_from(request_path, source)), top?)
}

///|
fn binding_detail(binding : @mef.ReferenceBinding) -> Json {
  Json::object({
    "context": Json(binding.context),
    "formula_path": Json(binding.formula_path),
    "scope": Json(binding.scope),
    "reference": Json(binding.reference),
    "requested_kind": Json(binding.requested_kind),
    "resolved_path": Json(binding.resolved_path),
    "resolved_kind": Json(binding.resolved_kind),
  })
}

///|
fn binding_report(model : @mef.StaticModel) -> Json {
  Json(model.bindings().map(binding_detail))
}

///|
fn bound_identity(
  binding : @mef.ReferenceBinding,
  paths : Array[String],
  mapping : Array[Int32],
  identities : Array[String],
) -> String? {
  if binding.resolved_kind == "define-basic-event" {
    for index, path in paths {
      if path == binding.resolved_path {
        return Some(identities[mapping[index]])
      }
    }
  }
  None
}

///|
fn identity_json(value : String?) -> Json {
  match value {
    Some(value) => Json(value)
    None => Json::null()
  }
}

///|
fn binding_changes(
  old : @mef.StaticModel,
  new : @mef.StaticModel,
  old_map : Array[Int32],
  new_map : Array[Int32],
  identities : Array[String],
) -> Json {
  let previous = old.bindings()
  let current = new.bindings()
  let old_paths = old.basic_event_paths()
  let new_paths = new.basic_event_paths()
  let current_sites : Map[(String, String), @mef.ReferenceBinding] = Map([])
  let seen : Map[(String, String), Bool] = Map([])
  let changes : Array[Json] = []
  for binding in current {
    current_sites[(binding.context, binding.formula_path)] = binding
  }
  for before in previous {
    let site = (before.context, before.formula_path)
    seen[site] = true
    let before_identity = bound_identity(before, old_paths, old_map, identities)
    match current_sites.get(site) {
      None =>
        changes.push(
          Json::object({
            "change": Json("removed_site"),
            "baseline": binding_detail(before),
            "revision": Json::null(),
            "baseline_identity": identity_json(before_identity),
            "revision_identity": Json::null(),
          }),
        )
      Some(after) => {
        let after_identity = bound_identity(
          after, new_paths, new_map, identities,
        )
        if before.reference != after.reference ||
          before.requested_kind != after.requested_kind ||
          before.resolved_path != after.resolved_path ||
          before.resolved_kind != after.resolved_kind ||
          before_identity != after_identity {
          changes.push(
            Json::object({
              "change": Json("changed_site"),
              "baseline": binding_detail(before),
              "revision": binding_detail(after),
              "baseline_identity": identity_json(before_identity),
              "revision_identity": identity_json(after_identity),
            }),
          )
        }
      }
    }
  }
  for after in current {
    if !seen.contains((after.context, after.formula_path)) {
      changes.push(
        Json::object({
          "change": Json("added_site"),
          "baseline": Json::null(),
          "revision": binding_detail(after),
          "baseline_identity": Json::null(),
          "revision_identity": identity_json(
            bound_identity(after, new_paths, new_map, identities),
          ),
        }),
      )
    }
  }
  Json(changes)
}

///|
fn identity_index(paths : Array[String], value : Json) -> Int32? raise {
  if value is Null {
    return None
  }
  let path = text(value)
  // Full declaration paths only: no short-name, wildcard, suffix or fuzzy match.
  for i, candidate in paths {
    if candidate == path {
      return Some(i)
    }
  }
  fail("unknown exact basic-event path " + path)
}

///|
fn replay_witness(
  region : @core.FaultGraph,
  old : @mef.StaticModel,
  new : @mef.StaticModel,
  old_map : Array[Int32],
  new_map : Array[Int32],
  names : Array[String],
  probabilities : Array[Double],
) -> Json raise {
  match region.sufficient_witness() {
    None => Json::null()
    Some(proof) => {
      if !region.verify_witness(proof) {
        fail("revision witness failed independent verification")
      }
      let assignment = proof.assignment
      let old_state = old.graph.evaluate(old_map.map(fn(i) { assignment[i] }))
      let new_state = new.graph.evaluate(new_map.map(fn(i) { assignment[i] }))
      let required = Array::make(names.length(), false)
      let conditions : Array[Json] = []
      let mut mass = 1.0
      for condition in proof.conditions {
        let v = condition.variable
        required[v] = true
        let p = probabilities[v]
        mass = mass * (if assignment[v] { p } else { 1.0 - p })
        let without = condition.without
        let flips = []
        for i, name in names {
          if without[i] != assignment[i] {
            flips.push(name)
          }
        }
        let before = old.graph.evaluate(old_map.map(fn(i) { without[i] }))
        let after = new.graph.evaluate(new_map.map(fn(i) { without[i] }))
        conditions.push(
          Json::object({
            "id": Json(names[v]),
            "occurs": Json(assignment[v]),
            "without": Json::object({
              "flip_ids": Json(flips),
              "baseline_top": Json(before),
              "revision_top": Json(after),
            }),
          }),
        )
      }
      let free = []
      for i, name in names {
        if !required[i] {
          free.push(name)
        }
      }
      Json::object({
        "verified": Json(true),
        "assignment": Json(
          Array::makei(names.length(), fn(i) {
            Json::object({ "id": Json(names[i]), "occurs": Json(assignment[i]) })
          }),
        ),
        "baseline_top": Json(old_state),
        "revision_top": Json(new_state),
        "sufficient_conditions": Json(conditions),
        "free_ids": Json(free),
        "condition_probability": Json(mass),
      })
    }
  }
}

///|
fn run_revision_review(review : Json, request_path : String) -> Json raise {
  let fields = object(review)
  exact_fields(fields, ["profile", "baseline", "revision", "identities"])
  if text(field(review, "profile")) != "moonfaultgraph-static-revision/1" {
    fail("unsupported revision profile")
  }
  let old = revision_model(field(review, "baseline"), request_path)
  let new = revision_model(field(review, "revision"), request_path)
  let old_paths = old.basic_event_paths()
  let new_paths = new.basic_event_paths()
  let old_map = Array::make(old_paths.length(), -1)
  let new_map = Array::make(new_paths.length(), -1)
  let rows = arr(field(review, "identities"))
  if rows.is_empty() || rows.length() > 128 {
    fail("revision identity count must be between 1 and 128")
  }
  let names : Array[String] = []
  let probabilities : Array[Double] = []
  let identity_report : Array[Json] = []
  for identity, row in rows {
    exact_fields(object(row), ["id", "baseline", "revision", "probability"])
    let name = text(field(row, "id"))
    if name.is_empty() ||
      name.length() > 256 ||
      name.contains("*") ||
      names.contains(name) {
      fail("identity id must be unique, nonempty and literal")
    }
    let a = identity_index(old_paths, field(row, "baseline"))
    let b = identity_index(new_paths, field(row, "revision"))
    if a is None && b is None {
      fail("identity has neither baseline nor revision event")
    }
    let original_probability = match a {
      None => Json::null()
      Some(i) => {
        if old_map[i] >= 0 {
          fail("duplicate baseline identity " + old_paths[i])
        }
        old_map[i] = identity
        Json(old.probabilities[i])
      }
    }
    let revision_probability = match b {
      None => Json::null()
      Some(i) => {
        if new_map[i] >= 0 {
          fail("duplicate revision identity " + new_paths[i])
        }
        new_map[i] = identity
        Json(new.probabilities[i])
      }
    }
    let p = num(field(row, "probability"))
    if p < 0.0 || p > 1.0 {
      fail("identity probability outside [0,1]")
    }
    names.push(name)
    probabilities.push(p)
    identity_report.push(
      Json::object({
        "id": Json(name),
        "baseline": field(row, "baseline"),
        "revision": field(row, "revision"),
        "baseline_declared_probability": original_probability,
        "revision_declared_probability": revision_probability,
        "analysis_probability": Json(p),
      }),
    )
  }
  for i, value in old_map {
    if value < 0 {
      fail("unbound baseline event " + old_paths[i])
    }
  }
  for i, value in new_map {
    if value < 0 {
      fail("unbound revision event " + new_paths[i])
    }
  }
  let delta = old.graph.compare_revision(
    new.graph,
    old_map,
    new_map,
    rows.length(),
  )
  let baseline_p = old.graph.probability(
    old_map.map(fn(i) { probabilities[i] }),
  )
  let revision_p = new.graph.probability(
    new_map.map(fn(i) { probabilities[i] }),
  )
  Json::object({
    "ok": Json(true),
    "profile": Json("moonfaultgraph-static-revision/1"),
    "equivalent": Json(delta.equivalent),
    "baseline_top": Json(old.top),
    "revision_top": Json(new.top),
    "identities": Json(identity_report),
    "baseline_bindings": binding_report(old),
    "revision_bindings": binding_report(new),
    "binding_changes": binding_changes(old, new, old_map, new_map, names),
    "baseline_probability": Json(baseline_p),
    "revision_probability": Json(revision_p),
    "added_probability": Json(delta.added.probability(probabilities)),
    "removed_probability": Json(delta.removed.probability(probabilities)),
    "changed_probability": Json(delta.changed.probability(probabilities)),
    "added_counterexample": replay_witness(
      delta.added,
      old,
      new,
      old_map,
      new_map,
      names,
      probabilities,
    ),
    "removed_counterexample": replay_witness(
      delta.removed,
      old,
      new,
      old_map,
      new_map,
      names,
      probabilities,
    ),
    "bdd_nodes": Json(delta.changed.node_count()),
  })
}
