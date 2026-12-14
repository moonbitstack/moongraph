// Algebraic shortest paths and transitive closure parameterized over
// `@alg.Semiring`.

///|
/// Algebraic all-pairs closure over any `@alg.Semiring` (e.g. tropical min-plus
/// shortest paths, max-min widest paths, or boolean reachability).
pub fn[G : @moongraph.Topology, S : @alg.Semiring] closure(
  g : G,
  weight : (Int32) -> S,
) -> Array[Array[S]] {
  let n = g.node_count()
  let d : Array[Array[S]] = Array::makei(n, fn(i) {
    Array::makei(n, fn(j) { if i == j { S::one() } else { S::zero() } })
  })
  let m = g.edge_count()
  for e = 0; e < m; e = e + 1 {
    let (u, v) = g.endpoints(e)
    let w = weight(e)
    d[u][v] = d[u][v].sr_add(w)
    if !g.directed() {
      d[v][u] = d[v][u].sr_add(w)
    }
  }
  for k = 0; k < n; k = k + 1 {
    for i = 0; i < n; i = i + 1 {
      for j = 0; j < n; j = j + 1 {
        d[i][j] = d[i][j].sr_add(d[i][k].sr_mul(d[k][j]))
      }
    }
  }
  d
}

///|
/// Single-source algebraic relaxation over any `@alg.Semiring` using up to
/// `n - 1` Bellman-Ford rounds with early exit on fixed point.
pub fn[G : @moongraph.Topology, S : @alg.Semiring + Eq] single_source_semiring(
  g : G,
  source : Int32,
  weight : (Int32) -> S,
) -> Array[S] {
  let n = g.node_count()
  let dist : Array[S] = Array::make(n, @alg.Semiring::zero())
  if source < 0 || source >= n {
    return dist
  }
  dist[source] = @alg.Semiring::one()
  let m = g.edge_count()
  for _iter = 1; _iter < n; _iter = _iter + 1 {
    let mut changed = false
    for e = 0; e < m; e = e + 1 {
      let (u, v) = g.endpoints(e)
      let w = weight(e)
      let cand_uv = @alg.Semiring::sr_add(
        dist[v],
        @alg.Semiring::sr_mul(dist[u], w),
      )
      if cand_uv != dist[v] {
        dist[v] = cand_uv
        changed = true
      }
      if !g.directed() {
        let cand_vu = @alg.Semiring::sr_add(
          dist[u],
          @alg.Semiring::sr_mul(dist[v], w),
        )
        if cand_vu != dist[u] {
          dist[u] = cand_vu
          changed = true
        }
      }
    }
    if !changed {
      break
    }
  }
  dist
}
