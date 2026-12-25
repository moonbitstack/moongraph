///|
test "bfs_bidirectional, bfs_01, ucs, and ida_star match dijkstra oracle" {
  let g : @moongraph.Graph[Unit, Double] = @moongraph.Graph::from_edges(
    [(0, 1), (1, 2), (2, 3), (0, 4), (4, 5), (5, 3)],
    node=(),
    edge=1.0,
    directed=true,
  )
  let bi = bfs_bidirectional(g, 0, 3)
  assert_eq(bi.distance[3], Some(3.0))
  assert_eq(bi.path_to(3).unwrap().length(), 4)

  // 0-1 BFS vs Dijkstra on mixed 0/1 weights
  let g01 : @moongraph.Graph[Unit, Double] = @moongraph.Graph::new(
    directed=true,
  )
  for _ in 0..<5 {
    let _ = g01.add_node(())
  }
  let _ = g01.add_edge(0, 1, 1.0)
  let _ = g01.add_edge(0, 2, 0.0)
  let _ = g01.add_edge(2, 3, 0.0)
  let _ = g01.add_edge(3, 1, 0.0)
  let _ = g01.add_edge(1, 4, 1.0)
  let w01 = g01.weights(fn(w) { w })
  let d01 = bfs_01(g01, 0, weight=w01)
  let oracle = dijkstra(g01, 0, weight=w01)
  for u in 0..<5 {
    assert_eq(d01.distance[u], oracle.distance[u])
  }

  // UCS & IDA* vs Dijkstra on weighted graph
  let gw : @moongraph.Graph[Unit, Double] = @moongraph.Graph::new(
    directed=false,
  )
  for _ in 0..<5 {
    let _ = gw.add_node(())
  }
  let _ = gw.add_edge(0, 1, 2.0)
  let _ = gw.add_edge(1, 4, 5.0)
  let _ = gw.add_edge(0, 2, 1.0)
  let _ = gw.add_edge(2, 3, 1.0)
  let _ = gw.add_edge(3, 4, 2.0)
  let ww = gw.weights(fn(w) { w })
  let ucs_res = ucs(gw, 0, 4, weight=ww)
  let dij_res = dijkstra(gw, 0, weight=ww)
  assert_eq(ucs_res.distance[4], dij_res.distance[4])
  let ida_path = ida_star(gw, 0, 4, weight=ww, estimate=fn(_) { 0.0 }).unwrap()
  assert_eq(path_weight(gw, ida_path, weight=ww), dij_res.distance[4].unwrap())
}
