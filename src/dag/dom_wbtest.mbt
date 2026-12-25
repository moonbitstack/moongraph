///|
test "topological_order_dfs, dag_dp, dominator_tree, and minimum_path_cover" {
  let g : @moongraph.Graph[Unit, Double] = @moongraph.Graph::new(directed=true)
  for _ in 0..<6 {
    let _ = g.add_node(())
  }
  let _ = g.add_edge(0, 1, 2.0)
  let _ = g.add_edge(0, 2, 1.0)
  let _ = g.add_edge(1, 3, 3.0)
  let _ = g.add_edge(2, 3, 1.0)
  let _ = g.add_edge(3, 4, 4.0)
  let _ = g.add_edge(2, 5, 2.0)
  let order = topological_order_dfs(g)
  assert_eq(order.length(), 6)
  let pos = Array::make(6, 0)
  for i = 0; i < 6; i = i + 1 {
    pos[order[i]] = i
  }
  for eid in 0..<g.edge_count() {
    let (u, v) = g.endpoints(eid)
    assert_true(pos[u] < pos[v])
  }

  let w = g.weights(fn(x) { x })
  let dp = dag_dp(g, fn(_) { 0.0 }, fn(_u, _v, eid, du, dv) {
    let cand = du + w(eid)
    if cand > dv {
      cand
    } else {
      dv
    }
  })
  let mut mx = 0.0
  for x in dp {
    if x > mx {
      mx = x
    }
  }
  assert_eq(mx, longest_path_length(g, weight=w))

  // Lengauer-Tarjan dominator_tree matches dominators oracle
  let lt = dominator_tree(g, 0)
  let dom_oracle = dominators(g, 0)
  assert_eq(lt, dom_oracle)

  // Minimum path cover covers all 6 vertices in vertex-disjoint directed paths
  let cover = minimum_path_cover(g)
  let seen = Array::make(6, 0)
  for path in cover {
    for u in path {
      seen[u] += 1
    }
  }
  for c in seen {
    assert_eq(c, 1)
  }
  assert_eq(cover.length(), 2)
}
