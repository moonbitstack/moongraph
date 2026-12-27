///|
test "dot round-trips directed graph with attributes and clusters" {
  let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=true)
  for _ in 0..<3 {
    g.add_node(()) |> ignore
  }
  g.add_edge(0, 1, ()) |> ignore
  g.add_edge(1, 2, ()) |> ignore
  let text = dot(
    g,
    name="demo",
    node_attr=fn(u) { Map([("label", "n" + u.to_string())]) },
    edge_attr=fn(e) { Map([("w", (e + 1).to_string())]) },
  )
  let parsed = parse_dot(text)
  assert_true(parsed.directed)
  assert_eq(parsed.name, "demo")
  assert_eq(@moongraph.Topology::node_count(parsed.graph), 3)
  assert_eq(@moongraph.Topology::edge_count(parsed.graph), 2)
  assert_eq(parsed.node_attrs[0].get("label"), Some("n0"))
  let clustered = parse_dot(
    "digraph c { subgraph cluster_a { a -> b [color=red]; } b -> c; }",
  )
  assert_eq(@moongraph.Topology::node_count(clustered.graph), 3)
  assert_eq(@moongraph.Topology::edge_count(clustered.graph), 2)
  assert_true(clustered.clusters.get("cluster_a") is Some(_))
}
