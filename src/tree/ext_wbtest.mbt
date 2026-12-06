///|
test "second_minimum_spanning, minimum_bottleneck_spanning, diameter, lca_offline, hld, diff, virtual_tree, centroid, edge_divide, dsu_on_tree, euler_tour, tree_isomorphic" {
  // Spanning extensions
  let gw : @moongraph.Graph[Unit, Double] = @moongraph.Graph::new(
    directed=false,
  )
  for _ in 0..<4 {
    let _ = gw.add_node(())
  }
  let _ = gw.add_edge(0, 1, 1.0)
  let _ = gw.add_edge(1, 2, 2.0)
  let _ = gw.add_edge(2, 3, 3.0)
  let _ = gw.add_edge(0, 2, 4.0)
  let _ = gw.add_edge(1, 3, 5.0)
  let ww = gw.weights(fn(x) { x })
  let mst = minimum_spanning(gw, weight=ww)
  assert_eq(mst.weight, 6.0)
  let second = second_minimum_spanning(gw, weight=ww)
  assert_eq(second.weight, 8.0)
  let mbst = minimum_bottleneck_spanning(gw, weight=ww)
  assert_eq(mbst.weight, 6.0)

  // Tree queries & decompositions on a 7-node tree
  let t : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
    [(0, 1), (0, 2), (1, 3), (1, 4), (2, 5), (4, 6)],
    node=(),
    edge=(),
    directed=false,
  )
  let (_, _, diam) = tree_diameter(t)
  assert_eq(diam, 5.0)

  let lca_oracle = Lca::new(t, 0)
  let queries = [(3, 6), (5, 6), (3, 4), (1, 6), (2, 2)]
  let offline = lca_offline(t, 0, queries)
  for i = 0; i < queries.length(); i = i + 1 {
    let (a, b) = queries[i]
    assert_eq(offline[i], lca_oracle.of(a, b).unwrap())
  }

  let hld = Hld::new(t, 0)
  for i = 0; i < queries.length(); i = i + 1 {
    let (a, b) = queries[i]
    assert_eq(hld.lca(a, b), lca_oracle.of(a, b).unwrap())
  }
  assert_true(hld.path_segments(3, 6).length() >= 1)
  let (sl, sr) = hld.subtree_range(1)
  assert_eq(sr - sl + 1, 4)

  let diff = TreeDiff::new(t, 0)
  diff.add_path_nodes(3, 6, 5.0)
  diff.add_path_edges(3, 6, 2.0)
  let (nv, ev) = diff.resolve()
  assert_eq(nv[1], 5.0)
  assert_eq(nv[0], 0.0)
  assert_eq(ev[6], 2.0)
  assert_eq(ev[1], 0.0)

  let (vnodes, vedges) = virtual_tree(t, 0, [3, 6, 5])
  assert_true(vnodes.contains(1))
  assert_eq(vedges.length(), vnodes.length() - 1)

  let ct = centroid_decompose(t)
  assert_true(ct.root >= 0 && ct.root < 7)

  let mut div_calls = 0
  edge_divide(t, fn(_u, _v, _eid, _nodes) { div_calls += 1 })
  assert_eq(div_calls, 6)

  let bag = Array::make(7, 0)
  let counts = Array::make(7, 0)
  let mut active_cnt = 0
  dsu_on_tree(
    t,
    0,
    fn(u) {
      if bag[u] == 0 {
        active_cnt += 1
      }
      bag[u] += 1
    },
    fn(u) {
      bag[u] -= 1
      if bag[u] == 0 {
        active_cnt -= 1
      }
    },
    fn(u) { counts[u] = active_cnt },
  )
  assert_eq(counts[0], 7)
  assert_eq(counts[1], 4)
  assert_eq(counts[2], 2)

  let (tin, tout, ord) = euler_tour(t, 0)
  assert_eq(ord.length(), 7)
  assert_eq(tout[0] - tin[0] + 1, 7)

  let t2 : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
    [(0, 2), (0, 1), (2, 4), (2, 3), (1, 5), (3, 6)],
    node=(),
    edge=(),
    directed=false,
  )
  assert_true(tree_isomorphic(t, 0, t2, 0))
  let t3 : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
    [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6)],
    node=(),
    edge=(),
    directed=false,
  )
  assert_true(!tree_isomorphic(t, 0, t3, 0))
}
