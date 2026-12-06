// Additional bipartite matching, weighted matching, independent set, and
// Gale-Shapley stable marriage algorithms.

///|
/// Maximum-cardinality bipartite matching via Hopcroft-Karp (`O(E sqrt(V))`).
/// Raises `Refused::NotA(kind="bipartite", ...)` if `graph` is not bipartite.
pub fn[G : @moongraph.Topology] hopcroft_karp(
  graph : G,
) -> @moongraph.Matching raise @moongraph.Refused {
  let color = match bipartition(graph) {
    Some(c) => c
    None => raise @moongraph.Refused::NotA(kind="bipartite", what="graph")
  }
  let n = graph.node_count().to_int()
  let pair_u = Array::make(n, -1)
  let pair_v = Array::make(n, -1)
  let dist = Array::make(n, -1)
  let inf = 2147483647

  fn bfs() -> Bool {
    let q : Array[Int32] = []
    let mut found_free = false
    for u = 0; u < n; u = u + 1 {
      if color[u] == 0 {
        if pair_u[u] < 0 {
          dist[u] = 0
          q.push(u)
        } else {
          dist[u] = inf
        }
      }
    }
    let mut qh = 0
    while qh < q.length() {
      let u = q[qh]
      qh += 1
      for v32 in graph.neighbors(u) {
        let v = v32.to_int()
        if color[v] == 1 {
          let pu = pair_v[v]
          if pu < 0 {
            found_free = true
          } else if dist[pu] == inf {
            dist[pu] = dist[u] + 1
            q.push(pu)
          }
        }
      }
    }
    found_free
  }

  fn dfs(u : Int32) -> Bool {
    for v32 in graph.neighbors(u) {
      let v = v32.to_int()
      if color[v] == 1 {
        let pu = pair_v[v]
        if pu < 0 || (dist[pu] == dist[u] + 1 && dfs(pu)) {
          pair_v[v] = u
          pair_u[u] = v
          return true
        }
      }
    }
    dist[u] = inf
    false
  }

  while bfs() {
    for u = 0; u < n; u = u + 1 {
      if color[u] == 0 && pair_u[u] < 0 {
        let _ = dfs(u)
      }
    }
  }
  let pairs : Array[(Int32, Int32)] = []
  for u = 0; u < n; u = u + 1 {
    if color[u] == 0 && pair_u[u] >= 0 {
      pairs.push((u, pair_u[u]))
    }
  }
  { pairs, weight: pairs.length().to_double(), }
}

///|
/// Maximum-weight bipartite matching via Kuhn-Munkres (Hungarian algorithm)
/// on a bipartite graph (automatically padded with zero-weight dummy pairs for
/// unbalanced sides). Raises `Refused::NotA` if not bipartite.
pub fn[G : @moongraph.Topology] kuhn_munkres(
  graph : G,
  weight? : (Int32) -> Double,
) -> @moongraph.Matching raise @moongraph.Refused {
  let color = match bipartition(graph) {
    Some(c) => c
    None => raise @moongraph.Refused::NotA(kind="bipartite", what="graph")
  }
  let wfn = @internal.take_weight(weight)
  let n = graph.node_count().to_int()
  let left : Array[Int32] = []
  let right : Array[Int32] = []
  let r_idx = Array::make(n, -1)
  for u in 0..<graph.node_count() {
    if color[u.to_int()] == 0 {
      left.push(u)
    } else {
      r_idx[u.to_int()] = right.length()
      right.push(u)
    }
  }
  let nl = left.length()
  let nr = right.length()
  if nl == 0 || nr == 0 {
    return { pairs: [], weight: 0.0, }
  }
  let dim = if nl > nr { nl } else { nr }
  let neg_inf = -1.0e100
  let mat = Array::makei(dim, fn(_) { Array::make(dim, 0.0) })
  let has_edge = Array::makei(dim, fn(_) { Array::make(dim, false) })
  for i = 0; i < nl; i = i + 1 {
    let u = left[i]
    let nbrs = graph.neighbors(u)
    let incs = graph.incident(u)
    for k = 0; k < nbrs.length(); k = k + 1 {
      let v = nbrs[k]
      let j = r_idx[v.to_int()]
      if j >= 0 {
        let w = wfn(incs[k])
        if !has_edge[i][j] || w > mat[i][j] {
          mat[i][j] = w
          has_edge[i][j] = true
        }
      }
    }
  }
  // Standard O(dim^3) Hungarian / Kuhn-Munkres for maximum weight matching
  // (using cost = -mat[i][j] for positive-weight edges, 0 for dummy/unselected).
  let inf = 1.0e100
  let u_pot = Array::make(dim + 1, 0.0)
  let v_pot = Array::make(dim + 1, 0.0)
  let p = Array::make(dim + 1, 0)
  let way = Array::make(dim + 1, 0)
  for i = 1; i <= dim; i = i + 1 {
    p[0] = i
    let mut j0 = 0
    let minv = Array::make(dim + 1, inf)
    let used = Array::make(dim + 1, false)
    while true {
      used[j0] = true
      let i0 = p[j0]
      let mut delta = inf
      let mut j1 = 0
      for j = 1; j <= dim; j = j + 1 {
        if !used[j] {
          let w = if has_edge[i0 - 1][j - 1] && mat[i0 - 1][j - 1] > 0.0 {
            mat[i0 - 1][j - 1]
          } else {
            0.0
          }
          let cur = -w - u_pot[i0] - v_pot[j]
          if cur < minv[j] {
            minv[j] = cur
            way[j] = j0
          }
          if minv[j] < delta {
            delta = minv[j]
            j1 = j
          }
        }
      }
      for j = 0; j <= dim; j = j + 1 {
        if used[j] {
          u_pot[p[j]] += delta
          v_pot[j] -= delta
        } else {
          minv[j] -= delta
        }
      }
      j0 = j1
      if p[j0] == 0 {
        break
      }
    }
    while true {
      let j1 = way[j0]
      p[j0] = p[j1]
      j0 = j1
      if j0 == 0 {
        break
      }
    }
  }
  let pairs : Array[(Int32, Int32)] = []
  let mut total = 0.0
  for j = 1; j <= dim; j = j + 1 {
    let i = p[j]
    if i > 0 &&
      i <= nl &&
      j <= nr &&
      has_edge[i - 1][j - 1] &&
      mat[i - 1][j - 1] > 0.0 {
      pairs.push((left[i - 1], right[j - 1]))
      total += mat[i - 1][j - 1]
    }
  }
  ignore(neg_inf)
  { pairs, weight: total, }
}

///|
/// Alias for `kuhn_munkres`: maximum-weight bipartite matching.
pub fn[G : @moongraph.Topology] matching_bipartite_max_weight(
  graph : G,
  weight? : (Int32) -> Double,
) -> @moongraph.Matching raise @moongraph.Refused {
  kuhn_munkres(graph, weight?)
}

///|
/// Maximum independent set of a bipartite graph (complement of minimum vertex
/// cover via Konig's theorem).
pub fn[G : @moongraph.Topology] independent_set_bipartite(
  graph : G,
) -> Array[Int32] raise @moongraph.Refused {
  if bipartition(graph) is None {
    raise @moongraph.Refused::NotA(kind="bipartite", what="graph")
  }
  let n = graph.node_count().to_int()
  let cover = vertex_cover_bipartite(graph)
  let in_cover = Array::make(n, false)
  for u in cover {
    in_cover[u.to_int()] = true
  }
  let out : Array[Int32] = []
  for u in 0..<graph.node_count() {
    if !in_cover[u.to_int()] {
      out.push(u)
    }
  }
  out
}

///|
/// Gale-Shapley stable marriage solver.
/// `proposers_pref[i]` is proposer `i`'s ranked preference list of receivers,
/// and `receivers_pref[j]` is receiver `j`'s ranked preference list of proposers.
/// Returns `match_of_proposer` where `match_of_proposer[i]` is the matched
/// receiver index for proposer `i`.
pub fn stable_marriage(
  proposers_pref : Array[Array[Int32]],
  receivers_pref : Array[Array[Int32]],
) -> Array[Int32] raise @moongraph.Refused {
  let n = proposers_pref.length()
  if receivers_pref.length() != n {
    raise @moongraph.Refused::NoSolution
  }
  if n == 0 {
    return []
  }
  let rank = Array::makei(n, fn(_) { Array::make(n, n) })
  for j = 0; j < n; j = j + 1 {
    for r = 0; r < receivers_pref[j].length(); r = r + 1 {
      let p = receivers_pref[j][r].to_int()
      if p >= 0 && p < n {
        rank[j][p] = r
      }
    }
  }
  let next_idx = Array::make(n, 0)
  let match_r = Array::make(n, -1)
  let match_p = Array::make(n, -1)
  let free_q : Array[Int32] = Array::makei(n, fn(i) { i })
  let mut qh = 0
  while qh < free_q.length() {
    let p = free_q[qh]
    qh += 1
    if next_idx[p] >= proposers_pref[p].length() {
      continue
    }
    let j = proposers_pref[p][next_idx[p]].to_int()
    next_idx[p] += 1
    let cur = match_r[j]
    if cur < 0 {
      match_r[j] = p
      match_p[p] = j
    } else if rank[j][p] < rank[j][cur] {
      match_r[j] = p
      match_p[p] = j
      match_p[cur] = -1
      free_q.push(cur)
    } else {
      free_q.push(p)
    }
  }
  Array::makei(n, fn(i) { match_p[i] })
}
