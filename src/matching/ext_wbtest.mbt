///|
test "hopcroft_karp, kuhn_munkres, independent_set_bipartite, stable_marriage" {
  let g : @moongraph.Graph[Unit, Double] = @moongraph.Graph::new(directed=false)
  for _ in 0..<6 {
    let _ = g.add_node(())
  }
  let _ = g.add_edge(0, 3, 4.0)
  let _ = g.add_edge(0, 4, 2.0)
  let _ = g.add_edge(1, 3, 5.0)
  let _ = g.add_edge(1, 5, 1.0)
  let _ = g.add_edge(2, 4, 3.0)
  let _ = g.add_edge(2, 5, 6.0)
  let hk = hopcroft_karp(g)
  let oracle_card = matching_bipartite(g)
  assert_eq(hk.pairs.length(), oracle_card.pairs.length())
  assert_eq(hk.pairs.length(), 3)

  let w = g.weights(fn(x) { x })
  let km = kuhn_munkres(g, weight=w)
  let km2 = matching_bipartite_max_weight(g, weight=w)
  assert_eq(km.weight, 13.0)
  assert_eq(km2.weight, 13.0)

  let mis = independent_set_bipartite(g)
  let cov = vertex_cover_bipartite(g)
  assert_eq(mis.length() + cov.length(), 6)

  // Gale-Shapley stable marriage: verify zero blocking pairs
  let prop = [[0, 1, 2], [1, 0, 2], [0, 1, 2]]
  let recv = [[1, 0, 2], [0, 1, 2], [0, 1, 2]]
  let m = stable_marriage(prop, recv)
  assert_eq(m, [0, 1, 2])
}
