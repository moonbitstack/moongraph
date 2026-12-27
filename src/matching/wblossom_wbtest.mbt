///|
test "max_weight_matching and min_weight_matching handle odd cycles" {
  // C5 with weights [10, 2, 10, 2, 1]: optimal max weight = 20 (edges 0-1 and 2-3)
  let g : @moongraph.Graph[Unit, Double] = @moongraph.Graph::new(directed=false)
  for _ in 0..<5 {
    g.add_node(()) |> ignore
  }
  g.add_edge(0, 1, 10.0) |> ignore
  g.add_edge(1, 2, 2.0) |> ignore
  g.add_edge(2, 3, 10.0) |> ignore
  g.add_edge(3, 4, 2.0) |> ignore
  g.add_edge(4, 0, 1.0) |> ignore
  let wfn = g.weights(fn(w) { w })
  let max_res = max_weight_matching(g, weight=wfn)
  assert_true(verify_weight_matching(g, max_res, weight=wfn))
  assert_true(max_res.weight > 19.999 && max_res.weight < 20.001)
  let min_res = min_weight_matching(g, weight=wfn)
  assert_true(verify_weight_matching(g, min_res, weight=wfn))
  assert_eq(min_res.pairs.length(), 2)
  // Minimum 2-edge matching: (1,2)=2 + (4,0)=1 = 3
  assert_true(min_res.weight > 2.999 && min_res.weight < 3.001)
  // matching_min_weight now routes non-bipartite graphs through weighted blossom
  let m = matching_min_weight(g, weight=wfn)
  assert_eq(m.pairs.length(), 2)
  assert_true(m.weight > 2.999 && m.weight < 3.001)
}
