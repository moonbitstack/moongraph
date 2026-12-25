///|
test "edge_biconnected_components and block_cut_tree" {
  // Two triangles joined by a bridge (2-3)
  let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
    [(0, 1), (1, 2), (2, 0), (2, 3), (3, 4), (4, 5), (5, 3)],
    node=(),
    edge=(),
    directed=false,
  )
  let ebc = edge_biconnected_components(g)
  assert_eq(ebc.length(), 2)
  assert_eq(ebc[0], [0, 1, 2])
  assert_eq(ebc[1], [3, 4, 5])

  let bct = block_cut_tree(g)
  assert_eq(bct.articulations, [2, 3])
  assert_eq(bct.blocks.length(), 3)
  assert_eq(bct.tree.node_count(), 5)
}
