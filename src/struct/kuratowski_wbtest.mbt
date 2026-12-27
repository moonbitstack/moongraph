///|
test "kuratowski_subgraph certifies planar and non-planar graphs" {
  let k4 : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=false)
  for _ in 0..<4 {
    k4.add_node(()) |> ignore
  }
  for i in 0..<4 {
    for j in (i + 1)..<4 {
      k4.add_edge(i, j, ()) |> ignore
    }
  }
  assert_true(kuratowski_subgraph(k4) is None)
  let k5 : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=false)
  for _ in 0..<5 {
    k5.add_node(()) |> ignore
  }
  for i in 0..<5 {
    for j in (i + 1)..<5 {
      k5.add_edge(i, j, ()) |> ignore
    }
  }
  let obs = kuratowski_subgraph(k5)
  assert_true(obs is Some(edges) && edges.length() == 10)
  // K3,3 has 9 edges
  let k33 : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=false)
  for _ in 0..<6 {
    k33.add_node(()) |> ignore
  }
  for i in 0..<3 {
    for j in 3..<6 {
      k33.add_edge(i, j, ()) |> ignore
    }
  }
  let obs33 = kuratowski_subgraph(k33)
  assert_true(obs33 is Some(edges) && edges.length() == 9)
}
