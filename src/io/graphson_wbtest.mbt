///|
test "graphson round-trip directed and undirected" {
  let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
    [(0, 1), (1, 2), (2, 0)],
    node=(),
    edge=(),
    directed=true,
  )
  let s = graphson(g)
  let g2 = parse_graphson(s)
  assert_eq(g2.node_count(), 3)
  assert_eq(g2.edge_count(), 3)
  assert_true(g2.directed())
}
