///|
test "iddfs agrees with bfs shortest hop distance" {
  let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
    [(0, 1), (0, 2), (1, 3), (2, 4), (3, 5), (4, 5)],
    node=(),
    edge=(),
    directed=false,
  )
  let p = match iddfs(g, 0, 5) {
    Some(x) => x
    None => fail("expected path")
  }
  let bfs_p = bfs_tree(g, 0).path_to(5).unwrap()
  assert_eq(p.length(), bfs_p.length())
  assert_eq(p[0], 0)
  assert_eq(p[p.length() - 1], 5)
  assert_true(iddfs(g, 0, 5, max_depth=1) is None)
  let disconnected : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
    [(0, 1), (2, 3)],
    node=(),
    edge=(),
    directed=false,
  )
  assert_true(iddfs(disconnected, 0, 3) is None)
}
