///|
test "VF2++ finds induced subgraph mappings, monomorphisms, and honors labels" {
  // Triangle inside K4
  let tri : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=false,
  )
  for i in 0..<3 {
    tri.add_node(i) |> ignore
  }
  tri.add_edge(0, 1, ()) |> ignore
  tri.add_edge(1, 2, ()) |> ignore
  tri.add_edge(2, 0, ()) |> ignore
  let k4 : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(directed=false)
  for i in 0..<4 {
    k4.add_node(i % 3) |> ignore
  }
  for i in 0..<4 {
    for j in (i + 1)..<4 {
      k4.add_edge(i, j, ()) |> ignore
    }
  }
  let all = subgraph_mappings(tri, k4, induced=true)
  assert_eq(all.length(), 24)
  let labeled = subgraph_mapping(tri, k4, node_eq=fn(u, v) {
    tri.node_data(u) == k4.node_data(v)
  })
  assert_true(labeled is Some(_))
  // P3 is not an induced subgraph of K3, but is a monomorphism
  let p3 : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=false)
  for _ in 0..<3 {
    p3.add_node(()) |> ignore
  }
  p3.add_edge(0, 1, ()) |> ignore
  p3.add_edge(1, 2, ()) |> ignore
  let k3 : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=false)
  for _ in 0..<3 {
    k3.add_node(()) |> ignore
  }
  k3.add_edge(0, 1, ()) |> ignore
  k3.add_edge(1, 2, ()) |> ignore
  k3.add_edge(2, 0, ()) |> ignore
  assert_true(subgraph_mapping(p3, k3, induced=true) is None)
  assert_true(monomorphism(p3, k3) is Some(_))
}
