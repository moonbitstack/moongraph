///|
test "FordFulkerson, Isap, Hlpp match Dinitz; bounded flow and max_weight_closure" {
  let g : @moongraph.Graph[Unit, Double] = @moongraph.Graph::new(directed=true)
  for _ in 0..<6 {
    let _ = g.add_node(())
  }
  let _ = g.add_edge(0, 1, 16.0)
  let _ = g.add_edge(0, 2, 13.0)
  let _ = g.add_edge(1, 2, 10.0)
  let _ = g.add_edge(1, 3, 12.0)
  let _ = g.add_edge(2, 1, 4.0)
  let _ = g.add_edge(2, 4, 14.0)
  let _ = g.add_edge(3, 2, 9.0)
  let _ = g.add_edge(3, 5, 20.0)
  let _ = g.add_edge(4, 3, 7.0)
  let _ = g.add_edge(4, 5, 4.0)
  let cap = g.weights(fn(x) { x })
  let ref_flow = max_flow(g, 0, 5, capacity=cap, kind=Dinitz)
  assert_eq(ref_flow.value, 23.0)
  assert_eq(max_flow(g, 0, 5, capacity=cap, kind=FordFulkerson).value, 23.0)
  assert_eq(max_flow(g, 0, 5, capacity=cap, kind=Isap).value, 23.0)
  assert_eq(max_flow(g, 0, 5, capacity=cap, kind=Hlpp).value, 23.0)

  // Bounded circulation & bounded max/min s-t flow
  let circ_edges : Array[BoundedEdge] = [
    { from: 0, to: 1, lower: 2.0, upper: 5.0, },
    { from: 1, to: 2, lower: 1.0, upper: 4.0, },
    { from: 2, to: 0, lower: 2.0, upper: 5.0, },
  ]
  let circ = feasible_flow_bounds(3, circ_edges)
  assert_eq(circ.length(), 3)
  assert_true(circ[0] >= 2.0 && circ[0] <= 5.0)

  let st_edges : Array[BoundedEdge] = [
    { from: 0, to: 1, lower: 2.0, upper: 6.0, },
    { from: 1, to: 2, lower: 1.0, upper: 5.0, },
    { from: 0, to: 2, lower: 1.0, upper: 4.0, },
  ]
  let (mx, _) = max_flow_bounds(3, 0, 2, st_edges)
  let (mn, _) = min_flow_bounds(3, 0, 2, st_edges)
  assert_eq(mx, 9.0)
  assert_eq(mn, 3.0)

  // Max weight closure: node 0 (+5) requires node 1 (-2); node 2 (+3) requires node 3 (-4)
  let cg : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
    [(0, 1), (2, 3)],
    node=(),
    edge=(),
    directed=true,
  )
  let (best_w, chosen) = max_weight_closure(cg, [5.0, -2.0, 3.0, -4.0])
  assert_eq(best_w, 3.0)
  assert_eq(chosen, [0, 1])
}
