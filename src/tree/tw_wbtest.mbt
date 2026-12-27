///|
test "treewidth_decompose produces valid decompositions for trees, cycles, and K4" {
  // Path on 5 nodes has treewidth 1
  let p : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=false)
  for _ in 0..<5 {
    p.add_node(()) |> ignore
  }
  for i in 0..<4 {
    p.add_edge(i, i + 1, ()) |> ignore
  }
  let td_p = treewidth_decompose(p, order=ElimOrder::MinFill)
  assert_eq(td_p.width, 1)
  assert_true(is_valid_tree_decomp(p, td_p))
  let nice = to_nice_tree_decomp(td_p)
  assert_true(nice.root >= 0 && nice.nodes.length() > 0)
  // Cycle C5 has treewidth 2
  let c : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=false)
  for _ in 0..<5 {
    c.add_node(()) |> ignore
  }
  for i in 0..<5 {
    c.add_edge(i, (i + 1) % 5, ()) |> ignore
  }
  let td_c = treewidth_decompose(c, order=ElimOrder::MinDegree)
  assert_eq(td_c.width, 2)
  assert_true(is_valid_tree_decomp(c, td_c))
  // K4 has treewidth 3
  let k4 : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=false)
  for _ in 0..<4 {
    k4.add_node(()) |> ignore
  }
  for i in 0..<4 {
    for j in (i + 1)..<4 {
      k4.add_edge(i, j, ()) |> ignore
    }
  }
  let td_k4 = treewidth_decompose(k4, order=ElimOrder::MaxCardinality)
  assert_eq(td_k4.width, 3)
  assert_true(is_valid_tree_decomp(k4, td_k4))
}
