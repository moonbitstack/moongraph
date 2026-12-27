///|
/// Independently verifies a `MinCostResult` in O(V + E) time: checks supply
/// conservation at every node, capacity bounds on every arc, and reduced-cost
/// complementary slackness against the returned dual node potentials.
pub fn verify_min_cost_flow(
  node_count : Int32,
  supplies : Array[Double],
  arcs : Array[FlowArc],
  result : MinCostResult,
  tol~ : Double = 1.0e-6,
) -> Bool {
  if !result.feasible {
    return false
  }
  let n = node_count.to_int()
  if result.flows.length() != arcs.length() || result.potentials.length() != n {
    return false
  }
  let net : Array[Double] = Array::make(n, 0.0)
  for i = 0; i < arcs.length(); i = i + 1 {
    let a = arcs[i]
    let f = result.flows[i]
    if f < a.low - tol || f > a.high + tol {
      return false
    }
    let u = a.from.to_int()
    let v = a.to.to_int()
    net[u] = net[u] + f
    net[v] = net[v] - f
    let rc = a.cost - result.potentials[u] + result.potentials[v]
    if f > a.low + tol && rc > tol {
      return false
    }
    if f < a.high - tol && rc < -tol {
      return false
    }
  }
  for i = 0; i < n; i = i + 1 {
    let want = if i < supplies.length() { supplies[i] } else { 0.0 }
    let diff = net[i] - want
    if diff > tol || diff < -tol {
      return false
    }
  }
  true
}
