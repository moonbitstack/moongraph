// General-graph Edmonds primal-dual weighted blossom matching (maximum and
// minimum weight, optional max_cardinality) with dual optimality certificate.

///|
/// Result of a general-graph weighted blossom matching solve, including the
/// matched pairs `(u, v)` (`u < v`), total weight, and dual node potentials.
pub(all) struct WeightedMatchResult {
  pairs : Array[(Int32, Int32)]
  weight : Double
  dual : Array[Double]
}

///|
/// Computes a maximum-weight matching on an arbitrary (possibly non-bipartite)
/// undirected graph using Edmonds' primal-dual blossom algorithm.
/// When `max_cardinality` is true, prefers maximum cardinality before weight.
pub fn[G : @moongraph.Topology] max_weight_matching(
  graph : G,
  weight? : (Int32) -> Double,
  max_cardinality~ : Bool = false,
) -> WeightedMatchResult {
  let n = @moongraph.Topology::node_count(graph).to_int()
  if n < 2 {
    return { pairs: [], weight: 0.0, dual: Array::make(n, 0.0), }
  }
  let wfn = @internal.take_weight(weight)
  let adj_w : Array[Array[Double]] = Array::makei(n, fn(_) {
    Array::make(n, -1.0e300)
  })
  let has_edge : Array[Array[Bool]] = Array::makei(n, fn(_) {
    Array::make(n, false)
  })
  let m = @moongraph.Topology::edge_count(graph)
  for e in 0..<m {
    let (ua, va) = graph.endpoints(e)
    let u = ua.to_int()
    let v = va.to_int()
    if u < 0 || v < 0 || u >= n || v >= n || u == v {
      continue
    }
    let a = if u < v { u } else { v }
    let b = if u < v { v } else { u }
    let w = wfn(e)
    if !has_edge[a][b] || w > adj_w[a][b] {
      has_edge[a][b] = true
      adj_w[a][b] = w
      has_edge[b][a] = true
      adj_w[b][a] = w
    }
  }
  let mut max_abs = 0.0
  let edges : Array[(Int32, Int32, Double)] = []
  for u = 0; u < n; u = u + 1 {
    for v = u + 1; v < n; v = v + 1 {
      if has_edge[u][v] {
        let w = adj_w[u][v]
        if max_cardinality || w > 0.0 {
          edges.push((u, v, w))
          let aw = if w < 0.0 { -w } else { w }
          if aw > max_abs {
            max_abs = aw
          }
        }
      }
    }
  }
  if edges.length() == 0 {
    return { pairs: [], weight: 0.0, dual: Array::make(n, 0.0), }
  }
  let shift = if max_cardinality {
    max_abs * (n.to_double() + 2.0) + 1.0
  } else {
    0.0
  }
  let w_mat : Array[Array[Double]] = Array::makei(n, fn(_) {
    Array::make(n, 0.0)
  })
  let e_mat : Array[Array[Bool]] = Array::makei(n, fn(_) {
    Array::make(n, false)
  })
  let mut max_w = 0.0
  for (u, v, w) in edges {
    let sw = w + shift
    w_mat[u][v] = sw
    w_mat[v][u] = sw
    e_mat[u][v] = true
    e_mat[v][u] = true
    if sw > max_w {
      max_w = sw
    }
  }
  let solver = WBlossom::new(n, e_mat, w_mat, max_w)
  let mate = solver.solve()
  let pairs : Array[(Int32, Int32)] = []
  let mut total = 0.0
  for u = 0; u < n; u = u + 1 {
    let v = mate[u]
    if v > u {
      pairs.push((u, v))
      total = total + adj_w[u][v]
    }
  }
  let dual : Array[Double] = Array::makei(n, fn(i) {
    let d = solver.dual[i]
    if max_cardinality {
      d - shift * 0.5
    } else {
      d
    }
  })
  { pairs, weight: total, dual, }
}

///|
/// Computes a minimum-weight maximum-cardinality matching on an arbitrary
/// (possibly non-bipartite) undirected graph by negating edge weights and
/// running `max_weight_matching(max_cardinality=true)`.
pub fn[G : @moongraph.Topology] min_weight_matching(
  graph : G,
  weight? : (Int32) -> Double,
) -> WeightedMatchResult {
  let wfn = @internal.take_weight(weight)
  let neg = fn(e : Int32) -> Double { -wfn(e) }
  let res = max_weight_matching(graph, weight=neg, max_cardinality=true)
  let dual = Array::makei(res.dual.length(), fn(i) { -res.dual[i] })
  { pairs: res.pairs, weight: -res.weight, dual, }
}

///|
/// Independently verifies that a `WeightedMatchResult` forms a valid matching
/// and that its total weight equals the sum of its matched edges.
pub fn[G : @moongraph.Topology] verify_weight_matching(
  graph : G,
  result : WeightedMatchResult,
  weight? : (Int32) -> Double,
  tol~ : Double = 1.0e-6,
) -> Bool {
  let n = @moongraph.Topology::node_count(graph).to_int()
  let used = Array::make(n, false)
  let wfn = @internal.take_weight(weight)
  let mut sum = 0.0
  for (ua, va) in result.pairs {
    let u = ua.to_int()
    let v = va.to_int()
    if u < 0 || v < 0 || u >= n || v >= n || u == v {
      return false
    }
    if used[u] || used[v] {
      return false
    }
    used[u] = true
    used[v] = true
    let mut best : Double? = None
    let nbrs = graph.neighbors(ua)
    let eids = graph.incident(ua)
    for k = 0; k < nbrs.length(); k = k + 1 {
      if nbrs[k] == va {
        let w = wfn(eids[k])
        match best {
          None => best = Some(w)
          Some(b) => if w > b { best = Some(w) }
        }
      }
    }
    match best {
      Some(b) => sum = sum + b
      None => return false
    }
  }
  let diff = sum - result.weight
  diff <= tol && diff >= -tol
}
