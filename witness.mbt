///|
/// A required event and a total state disproving sufficiency if it is freed.
/// The required value is assignment[variable] in the enclosing witness.
pub struct WitnessCondition {
  variable : Int32
  without : Array[Bool]
}

///|
/// Every assignment agreeing with the listed conditions satisfies the graph.
/// Each condition is necessary for this explanation, not necessarily for others.
pub struct SufficientWitness {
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
