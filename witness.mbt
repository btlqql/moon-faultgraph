///|
/// A required event and a total state disproving sufficiency if it is freed.
/// The required value is assignment[variable] in the enclosing witness.
pub(all) struct WitnessCondition {
  variable : Int32
  without : Array[Bool]
}

///|
/// Every assignment agreeing with the listed conditions satisfies the graph.
/// Each condition is necessary for this explanation, not necessarily for others.
pub(all) struct SufficientWitness {
  assignment : Array[Bool]
  conditions : Array[WitnessCondition]
}

///|
/// Search for a false completion. Only a successful search writes to trial,
/// on the way back up the path. A failed branch cannot pollute its sibling.
fn FaultGraph::find_refutation(
  self : FaultGraph,
  id : Int32,
  fixed : Array[Bool],
  trial : Array[Bool],
  proved : Array[Int32],
  round : Int32,
) -> Bool {
  if id <= 1 {
    return id == 0
  }
  if proved[id] == round {
    return false
  }
  let node = self.nodes[id]
  let v = node.variable
  if (!fixed[v] || !trial[v]) &&
    self.find_refutation(node.low, fixed, trial, proved, round) {
    trial[v] = false
    return true
  }
  if (!fixed[v] || trial[v]) &&
    self.find_refutation(node.high, fixed, trial, proved, round) {
    trial[v] = true
    return true
  }
  proved[id] = round
  false
}

///|
/// Reduce the deterministic low-first witness to one irredundant sufficient
/// condition set. No prime-implicant enumeration or probability cutoffs.
/// None means the graph has no satisfying assignment.
pub fn FaultGraph::sufficient_witness(self : FaultGraph) -> SufficientWitness? {
  guard self.satisfying_assignment() is Some(assignment) else { return None }
  // Variables skipped on the chosen path are already free.
  let fixed = Array::make(self.variables, false)
  let mut id = self.root
  while id > 1 {
    let node = self.nodes[id]
    fixed[node.variable] = true
    id = if assignment[node.variable] { node.high } else { node.low }
  }
  let conditions = []
  let proved = Array::make(self.nodes.length(), -1)
  for variable in 0..<self.variables {
    if !fixed[variable] {
      continue
    }
    fixed[variable] = false
    let without = assignment.copy()
    if self.find_refutation(self.root, fixed, without, proved, variable) {
      // Further deletions can only relax constraints, so this refutation
      // remains valid for the final condition set.
      fixed[variable] = true
      conditions.push({ variable, without, })
    }
  }
  Some({ assignment, conditions, })
}

///|
/// Check a supplied explanation without relying on how it was generated.
/// Any irredundant sufficient set is accepted. A refutation can change
/// free events but must preserve every *other* condition.
pub fn FaultGraph::verify_witness(
  self : FaultGraph,
  proof : SufficientWitness,
) -> Bool {
  let values = proof.assignment
  let terms = proof.conditions
  if self.root == 0 ||
    values.length() != self.variables ||
    terms.length() > self.variables {
    return false
  }
  let fixed = Array::make(self.variables, false)
  for term in terms {
    let v = term.variable
    if v < 0 ||
      v >= self.variables ||
      fixed[v] ||
      term.without.length() != self.variables {
      return false
    }
    fixed[v] = true
  }
  // Nodes are built after their children. For every free variable both
  // branches must force the event. This also checks the total assignment.
  let forced = Array::make(self.root + 1, false)
  forced[1] = true
  for id in 2..<forced.length() {
    let node = self.nodes[id]
    let v = node.variable
    forced[id] = if !fixed[v] {
      forced[node.low] && forced[node.high]
    } else if values[v] {
      forced[node.high]
    } else {
      forced[node.low]
    }
  }
  if !forced[self.root] {
    return false
  }
  for dropped in terms {
    let state = dropped.without
    for term in terms {
      let v = term.variable
      if (state[v] != values[v]) != (v == dropped.variable) {
        return false
      }
    }
    if self.evaluate_total(state) {
      return false
    }
  }
  true
}
