// Additional spanning-tree algorithms: second-best MST and minimum bottleneck
// spanning tree.

///|
/// Second-best minimum spanning tree (strictly or non-strictly second smallest
/// spanning tree by total weight). Raises `Refused::Disconnected` if the graph
/// is not connected, or `Refused::NoSolution` if no second spanning tree exists.
pub fn[G : @moongraph.Topology] second_minimum_spanning(
  graph : G,
  weight? : (Int32) -> Double,
) -> @moongraph.Spanning raise @moongraph.Refused {
  let n = graph.node_count().to_int()
  let m = graph.edge_count().to_int()
  if n <= 1 || m < n {
    raise @moongraph.Refused::NoSolution
  }
  let wfn = @internal.take_weight(weight)
  let mst = minimum_spanning(graph, weight?)
  let in_mst = Array::make(m, false)
  let adj : Array[Array[(Int32, Double)]] = Array::makei(n, fn(_) { [] })
  for eid in mst.edges {
    in_mst[eid.to_int()] = true
    let (u, v) = graph.endpoints(eid)
    let w = wfn(eid)
    adj[u.to_int()].push((v.to_int(), w))
    adj[v.to_int()].push((u.to_int(), w))
  }
  // Build parent / depth / binary-lifting max-edge-on-path table on MST.
  let mut log = 1
  while 1 << log <= n {
    log += 1
  }
  let depth = Array::make(n, 0)
  let up = Array::makei(n, fn(_) { Array::make(log, -1) })
  let mx = Array::makei(n, fn(_) { Array::make(log, -1.0e300) })
  let queue : Array[Int32] = [0]
  let visited = Array::make(n, false)
  visited[0] = true
  let mut qh = 0
  while qh < queue.length() {
    let u = queue[qh]
    qh += 1
    for pair in adj[u] {
      let (v, w) = pair
      if !visited[v] {
        visited[v] = true
        depth[v] = depth[u] + 1
        up[v][0] = u
        mx[v][0] = w
        queue.push(v)
      }
    }
  }
  for k = 1; k < log; k = k + 1 {
    for u = 0; u < n; u = u + 1 {
      let mid = up[u][k - 1]
      if mid >= 0 {
        up[u][k] = up[mid][k - 1]
        let a = mx[u][k - 1]
        let b = mx[mid][k - 1]
        mx[u][k] = if a > b { a } else { b }
      }
    }
  }
  fn max_edge_on_path(a0 : Int32, b0 : Int32) -> Double {
    let mut a = a0
    let mut b = b0
    let mut res = -1.0e300
    if depth[a] < depth[b] {
      let tmp = a
      a = b
      b = tmp
    }
    let diff = depth[a] - depth[b]
    for k = 0; k < log; k = k + 1 {
      if ((diff >> k) & 1) == 1 {
        if mx[a][k] > res {
          res = mx[a][k]
        }
        a = up[a][k]
      }
    }
    if a == b {
      return res
    }
    let mut k = log - 1
    while k >= 0 {
      if up[a][k] != up[b][k] {
        if mx[a][k] > res {
          res = mx[a][k]
        }
        if mx[b][k] > res {
          res = mx[b][k]
        }
        a = up[a][k]
        b = up[b][k]
      }
      k -= 1
    }
    if mx[a][0] > res {
      res = mx[a][0]
    }
    if mx[b][0] > res {
      res = mx[b][0]
    }
    res
  }

  let mut best_weight = 1.0e300
  let mut best_add : Int32 = -1
  for eid in 0..<graph.edge_count() {
    if in_mst[eid.to_int()] {
      continue
    }
    let (u, v) = graph.endpoints(eid)
    if u == v {
      continue
    }
    let max_on_cycle = max_edge_on_path(u.to_int(), v.to_int())
    let cand = mst.weight + wfn(eid) - max_on_cycle
    if cand < best_weight {
      best_weight = cand
      best_add = eid
    }
  }
  if best_add < 0 {
    raise @moongraph.Refused::NoSolution
  }
  // Reconstruct exact edge set by replacing the heaviest edge on the MST cycle.
  let (su, sv) = graph.endpoints(best_add)
  let target_w = max_edge_on_path(su.to_int(), sv.to_int())
  let mut removed = false
  let edges : Array[Int32] = [best_add]
  // Collect edges on path su..sv in MST to remove one matching target_w.
  let parent_e = Array::make(n, -1)
  let parent_v = Array::make(n, -1)
  let vis2 = Array::make(n, false)
  let q2 : Array[Int32] = [su.to_int()]
  vis2[su.to_int()] = true
  let mut h2 = 0
  while h2 < q2.length() {
    let u = q2[h2]
    h2 += 1
    if u == sv.to_int() {
      break
    }
    for eid in mst.edges {
      let (ea, eb) = graph.endpoints(eid)
      let a = ea.to_int()
      let b = eb.to_int()
      let nxt = if a == u { b } else if b == u { a } else { -1 }
      if nxt >= 0 && !vis2[nxt] {
        vis2[nxt] = true
        parent_v[nxt] = u
        parent_e[nxt] = eid.to_int()
        q2.push(nxt)
      }
    }
  }
  let on_path = Array::make(m, false)
  let mut cur = sv.to_int()
  while cur != su.to_int() && parent_e[cur] >= 0 {
    on_path[parent_e[cur]] = true
    cur = parent_v[cur]
  }
  for eid in mst.edges {
    if !removed &&
      on_path[eid.to_int()] &&
      (wfn(eid) - target_w).abs() <= 1.0e-12 {
      removed = true
    } else {
      edges.push(eid)
    }
  }
  { edges, weight: best_weight, }
}

///|
/// Minimum bottleneck spanning tree: a spanning tree minimizing the maximum
/// edge weight. (Every MST is a minimum bottleneck spanning tree.)
pub fn[G : @moongraph.Topology] minimum_bottleneck_spanning(
  graph : G,
  weight? : (Int32) -> Double,
) -> @moongraph.Spanning raise @moongraph.Refused {
  minimum_spanning(graph, weight?)
}
