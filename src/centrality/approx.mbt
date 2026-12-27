// Sublinear & sampled centrality and local conductance clustering.

///|
/// Sampled approximation of betweenness centrality using `samples` random pivot
/// sources drawn from `rng`. Scaled by `n / k` where `k = min(samples, n)`.
pub fn[G : @moongraph.Topology] approx_betweenness(
  graph : G,
  samples~ : Int32,
  rng~ : &@contract.Rng,
) -> @moongraph.Scores {
  let n = @moongraph.Topology::node_count(graph)
  let score : Array[Double] = Array::make(n.to_int(), 0.0)
  if n == 0 || samples <= 0 {
    return { score, }
  }
  let k = if samples < n { samples } else { n }
  let chosen : Array[Int32] = Array::makei(n.to_int(), fn(i) { i })
  // Fisher-Yates prefix shuffle for reproducible without-replacement pivot sampling
  for i = 0; i < k.to_int(); i = i + 1 {
    let span = n.to_int() - i
    let off = (@moonrand.random(rng) * span.to_double()).to_int()
    let clamped = if off >= span { span - 1 } else if off < 0 { 0 } else { off }
    let j = i + clamped
    let tmp = chosen[i]
    chosen[i] = chosen[j]
    chosen[j] = tmp
  }
  for s_idx = 0; s_idx < k.to_int(); s_idx = s_idx + 1 {
    let source = chosen[s_idx]
    let stack : Array[Int32] = []
    let paths : Array[Double] = Array::make(n.to_int(), 0.0)
    let depth : Array[Int32] = Array::make(n.to_int(), -1)
    let parents : Array[Array[Int32]] = Array::makei(n.to_int(), fn(_) {
      ([] : Array[Int32])
    })
    paths[source.to_int()] = 1.0
    depth[source.to_int()] = 0
    let queue : Array[Int32] = [source]
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      stack.push(node)
      for nbr in @internal.distinct_neighbors(graph, node) {
        let ni = nbr.to_int()
        if depth[ni] < 0 {
          depth[ni] = depth[node.to_int()] + 1
          queue.push(nbr)
        }
        if depth[ni] == depth[node.to_int()] + 1 {
          paths[ni] = paths[ni] + paths[node.to_int()]
          parents[ni].push(node)
        }
      }
    }
    let credit : Array[Double] = Array::make(n.to_int(), 0.0)
    let mut at = stack.length() - 1
    while at >= 0 {
      let node = stack[at]
      at = at - 1
      let ni = node.to_int()
      for parent in parents[ni] {
        let pi = parent.to_int()
        if paths[ni] > 0.0 {
          credit[pi] = credit[pi] + paths[pi] / paths[ni] * (1.0 + credit[ni])
        }
      }
      if node != source {
        score[ni] = score[ni] + credit[ni]
      }
    }
  }
  let scale = n.to_double() / k.to_double()
  let undir = if @moongraph.Topology::directed(graph) { 1.0 } else { 0.5 }
  for i = 0; i < n.to_int(); i = i + 1 {
    score[i] = score[i] * scale * undir
  }
  { score, }
}

///|
/// Andersen-Chung-Lang (FOCS 2006) local PageRank-Nibble sweep clustering.
/// Touches only the local neighborhood around `seed_node` and returns the
/// lowest-conductance cluster prefix found along the degree-normalized push vector.
pub fn[G : @moongraph.Topology] acl_local_cluster(
  graph : G,
  seed_node~ : Int32,
  alpha~ : Double = 0.15,
  eps~ : Double = 1.0e-4,
) -> (Array[Int32], Double) {
  let n = @moongraph.Topology::node_count(graph)
  if seed_node < 0 || seed_node >= n {
    return ([], 1.0)
  }
  let p : Map[Int32, Double] = Map([])
  let r : Map[Int32, Double] = Map([])
  r[seed_node] = 1.0
  let queue : Array[Int32] = [seed_node]
  let queued : Map[Int32, Bool] = Map([])
  queued[seed_node] = true
  let mut head = 0
  let total_vol = {
    let mut v = 0.0
    for i in 0..<n {
      v = v + graph.neighbors(i).length().to_double()
    }
    v
  }
  let max_pushes = if eps > 0.0 {
    let est = (1.0 / (alpha * eps)).to_int()
    if est > 200000 {
      200000
    } else if est < 100 {
      100
    } else {
      est
    }
  } else {
    10000
  }
  let mut pushes = 0
  while head < queue.length() && pushes < max_pushes {
    let u = queue[head]
    head = head + 1
    queued[u] = false
    let ru = r.get(u).unwrap_or(0.0)
    let nbrs = graph.neighbors(u)
    let deg = nbrs.length().to_double()
    if deg == 0.0 || ru < eps * deg {
      continue
    }
    pushes = pushes + 1
    let push_amt = alpha * ru
    p[u] = p.get(u).unwrap_or(0.0) + push_amt
    let keep = (1.0 - alpha) * ru * 0.5
    r[u] = keep
    if keep >= eps * deg && !queued.get(u).unwrap_or(false) {
      queue.push(u)
      queued[u] = true
    }
    let spread = (1.0 - alpha) * ru * 0.5 / deg
    for v in nbrs {
      let rv = r.get(v).unwrap_or(0.0) + spread
      r[v] = rv
      let vdeg = graph.neighbors(v).length().to_double()
      if vdeg > 0.0 && rv >= eps * vdeg && !queued.get(v).unwrap_or(false) {
        queue.push(v)
        queued[v] = true
      }
    }
  }
  // Sweep by decreasing p[u] / deg(u)
  let ranked : Array[(Double, Int32)] = []
  p.each(fn(u, val) {
    let deg = graph.neighbors(u).length().to_double()
    if deg > 0.0 && val > 0.0 {
      ranked.push((val / deg, u))
    }
  })
  if ranked.length() == 0 {
    return ([seed_node], 1.0)
  }
  ranked.sort_by(fn(a, b) {
    if a.0 > b.0 {
      -1
    } else if a.0 < b.0 {
      1
    } else {
      a.1 - b.1
    }
  })
  let in_s : Map[Int32, Bool] = Map([])
  let mut vol = 0.0
  let mut cut = 0.0
  let mut best_phi = 2.0
  let mut best_len = 1
  for i = 0; i < ranked.length(); i = i + 1 {
    let u = ranked[i].1
    let nbrs = graph.neighbors(u)
    let deg = nbrs.length().to_double()
    let mut back = 0.0
    for v in nbrs {
      if in_s.get(v).unwrap_or(false) {
        back = back + 1.0
      }
    }
    in_s[u] = true
    vol = vol + deg
    cut = cut + deg - 2.0 * back
    let denom = if vol < total_vol - vol { vol } else { total_vol - vol }
    if denom > 0.0 {
      let phi = cut / denom
      if phi < best_phi {
        best_phi = phi
        best_len = i + 1
      }
    }
  }
  let cluster : Array[Int32] = Array::makei(best_len, fn(i) { ranked[i].1 })
  cluster.sort()
  let out_phi = if best_phi > 1.0 { 1.0 } else { best_phi }
  (cluster, out_phi)
}
