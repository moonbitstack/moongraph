///|
test "bfs_visit and dfs_visit honor Continue, Skip, and Stop" {
  let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=true)
  for _ in 0..<5 {
    g.add_node(()) |> ignore
  }
  g.add_edge(0, 1, ()) |> ignore
  g.add_edge(0, 2, ()) |> ignore
  g.add_edge(1, 3, ()) |> ignore
  g.add_edge(2, 4, ()) |> ignore
  let skipped = bfs_visit(g, 0, fn(u, _) {
    if u == 1 {
      Control::Skip
    } else {
      Control::Continue
    }
  })
  assert_true(skipped.contains(1))
  assert_true(skipped.contains(2))
  assert_true(skipped.contains(4))
  assert_true(!skipped.contains(3))
  let stopped = dfs_visit(g, 0, fn(u, _) {
    if u == 1 {
      Control::Stop
    } else {
      Control::Continue
    }
  })
  assert_eq(stopped, [0, 1])
}
