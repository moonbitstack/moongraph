///|
test "network_simplex solves and certifies min-cost flow" {
  let supplies = [4.0, 0.0, -4.0]
  let arcs : Array[FlowArc] = [
    { from: 0, to: 1, low: 0.0, high: 3.0, cost: 1.0, },
    { from: 1, to: 2, low: 0.0, high: 3.0, cost: 2.0, },
    { from: 0, to: 2, low: 0.0, high: 4.0, cost: 5.0, },
  ]
  let res = network_simplex(3, supplies, arcs)
  assert_true(res.feasible)
  // Optimal: 3 units via 0->1->2 (cost 9) + 1 unit via 0->2 (cost 5) = 14
  assert_true(res.cost > 13.999 && res.cost < 14.001)
  assert_true(verify_min_cost_flow(3, supplies, arcs, res))
}

///|
test "network_simplex detects infeasible supply" {
  let supplies = [5.0, -5.0]
  let arcs : Array[FlowArc] = [
    { from: 0, to: 1, low: 0.0, high: 2.0, cost: 1.0, },
  ]
  let res = network_simplex(2, supplies, arcs)
  assert_true(!res.feasible)
}
