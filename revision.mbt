///|
/// Exact directional Boolean differences in a shared event identity space.
/// Probabilities are intentionally separate from the equivalence decision.
pub struct RevisionDelta {
  equivalent : Bool
  added : FaultGraph
  removed : FaultGraph
  changed : FaultGraph
}

///|
fn Builder::import_graph(
  self : Builder,
  graph : FaultGraph,
  identities : Array[Int32],
) -> Int32 raise GraphError {
  let imported = [0, 1]
  for i in 2..<graph.nodes.length() {
    let n = graph.nodes[i]
    let v = mk(self, identities[n.variable], 0, 1)
    // Rebuild by ITE through apply. A bare mk would violate ordering when
    // identities reorder variables between independently compiled revisions.
    let yes = apply(self, true, v, imported[n.high])
    let no = apply(self, true, negate(self, v, Map([])), imported[n.low])
    imported.push(apply(self, false, yes, no))
  }
  imported[graph.root]
}

///|
/// Event maps must be total and injective on each side. Unpaired identities
/// represent explicitly declared added or removed events, never name guesses.
pub fn FaultGraph::compare_revision(
  self : FaultGraph,
  other : FaultGraph,
  self_identities : Array[Int32],
  other_identities : Array[Int32],
  identities : Int32,
  node_limit~ : Int32 = 100000,
) -> RevisionDelta raise GraphError {
  if identities < 1 ||
    identities > 128 ||
    self_identities.length() != self.variables ||
    other_identities.length() != other.variables {
    raise InvalidGraph
  }
  for mapping in [self_identities, other_identities] {
    let seen : Map[Int32, Bool] = Map([])
    for identity in mapping {
      if identity < 0 || identity >= identities || seen.contains(identity) {
        raise InvalidGraph
      }
      seen[identity] = true
    }
  }
  for i in 0..<identities {
    if !self_identities.contains(i) && !other_identities.contains(i) {
      raise InvalidGraph
    }
  }
  if node_limit < 2 || node_limit > 1000000 {
    raise ResourceLimit
  }
  let builder : Builder = {
    nodes: [
      { variable: 129, low: 0, high: 0, },
      { variable: 129, low: 1, high: 1, },
    ],
    unique: Map([]),
    cache: Map([]),
    limit: node_limit,
  }
  let old = builder.import_graph(self, self_identities)
  let new = builder.import_graph(other, other_identities)
  let added = apply(builder, true, negate(builder, old, Map([])), new)
  let removed = apply(builder, true, old, negate(builder, new, Map([])))
  let changed = apply(builder, false, added, removed)
  fn graph(root : Int32) -> FaultGraph {
    { nodes: builder.nodes, root, variables: identities, coherent: false, }
  }
  {
    equivalent: old == new,
    added: graph(added),
    removed: graph(removed),
    changed: graph(changed),
  }
}

///|
pub fn FaultGraph::evaluate(
  self : FaultGraph,
  assignment : Array[Bool],
) -> Bool raise GraphError {
  if assignment.length() != self.variables {
    raise InvalidGraph
  }
  self.evaluate_total(assignment)
}

///|
/// Caller has checked that the assignment covers exactly the graph variables.
fn FaultGraph::evaluate_total(
  self : FaultGraph,
  assignment : Array[Bool],
) -> Bool {
  let mut id = self.root
  while id > 1 {
    let n = self.nodes[id]
    id = if assignment[n.variable] { n.high } else { n.low }
  }
  id == 1
}

///|
/// Deterministic total witness: prefer false branches; fill skipped events false.
/// None proves unsatisfiability, independently of zero-probability assignments.
pub fn FaultGraph::satisfying_assignment(self : FaultGraph) -> Array[Bool]? {
  if self.root == 0 {
    return None
  }
  let assignment = Array::make(self.variables, false)
  let mut id = self.root
  while id > 1 {
    let n = self.nodes[id]
    if n.low != 0 {
      id = n.low
    } else {
      assignment[n.variable] = true
      id = n.high
    }
  }
  Some(assignment)
}
