// Fleury's Eulerian path/circuit and Hamiltonian path/cycle search.

///|
/// Compute an Eulerian path (or circuit) using Fleury's bridge-avoidance rule.
/// Returns `None` if the graph has no Eulerian path.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] eulerian_path_fleury(
  graph : G,
) -> Array[Int32]? {
  if !has_eulerian_path(graph) {
    return None
  }
  let n = @moongraph.Topology::node_count(graph).to_int()
  let m = @moongraph.Topology::edge_count(graph).to_int()
  if m == 0 {
    return Some([])
  }
  let directed = @moongraph.Topology::directed(graph)
  let used = Array::make(m, false)
  let adj : Array[Array[(Int32, Int32)]] = Array::makei(n, fn(_) { [] })
  let deg = Array::make(n, 0)
  let in_deg = Array::make(n, 0)
  let out_deg = Array::make(n, 0)
  for eid in 0..<@moongraph.Topology::edge_count(graph) {
    let (u, v) = @moongraph.Topology::endpoints(graph, eid)
    let ui = u.to_int()
    let vi = v.to_int()
    adj[ui].push((v, eid))
    if directed {
      out_deg[ui] += 1
      in_deg[vi] += 1
    } else {
      deg[ui] += 1
      deg[vi] += 1
      if u != v {
        adj[vi].push((u, eid))
      }
    }
  }
  let mut start : Int32 = -1
  if directed {
    for i in 0..<@moongraph.Topology::node_count(graph) {
      let ii = i.to_int()
      if out_deg[ii] - in_deg[ii] == 1 {
        start = i
        break
      }
    }
    if start < 0 {
      for i in 0..<@moongraph.Topology::node_count(graph) {
        if out_deg[i.to_int()] > 0 {
          start = i
          break
        }
      }
    }
  } else {
    for i in 0..<@moongraph.Topology::node_count(graph) {
      if deg[i.to_int()] % 2 == 1 {
        start = i
        break
      }
    }
    if start < 0 {
      for i in 0..<@moongraph.Topology::node_count(graph) {
        if deg[i.to_int()] > 0 {
          start = i
          break
        }
      }
    }
  }
  if start < 0 {
    return Some([])
  }
  fn count_reachable(src : Int32) -> Int32 {
    let vis = Array::make(n, false)
    let q : Array[Int32] = [src]
    vis[src.to_int()] = true
    let mut qh = 0
    while qh < q.length() {
      let u = q[qh]
      qh += 1
      for pair in adj[u.to_int()] {
        let (v, eid) = pair
        if !used[eid.to_int()] && !vis[v.to_int()] {
          vis[v.to_int()] = true
          q.push(v)
        }
      }
    }
    q.length()
  }

  let path : Array[Int32] = [start]
  let mut cur = start
  for _step = 0; _step < m; _step = _step + 1 {
    let avail : Array[(Int32, Int32)] = []
    for pair in adj[cur.to_int()] {
      if !used[pair.1.to_int()] {
        avail.push(pair)
      }
    }
    if avail.length() == 0 {
      break
    }
    let mut chosen = avail[0]
    if avail.length() > 1 {
      let before = count_reachable(cur)
      for cand in avail {
        let (nxt, eid) = cand
        used[eid.to_int()] = true
        let after = count_reachable(nxt)
        used[eid.to_int()] = false
        if after == before {
          chosen = cand
          break
        }
      }
    }
    used[chosen.1.to_int()] = true
    cur = chosen.0
    path.push(cur)
  }
  Some(path)
}

///|
/// Find a Hamiltonian path visiting every node in `graph` exactly once, or
/// `None` if no Hamiltonian path exists.
pub fn[G : @moongraph.Topology] hamiltonian_path(graph : G) -> Array[Int32]? {
  let n = graph.node_count().to_int()
  if n == 0 {
    return Some([])
  }
  let vis = Array::make(n, false)
  let path : Array[Int32] = []
  fn dfs(u : Int32, count : Int32) -> Bool {
    if count == n {
      return true
    }
    for v in graph.neighbors(u) {
      let vi = v.to_int()
      if !vis[vi] {
        vis[vi] = true
        path.push(v)
        if dfs(v, count + 1) {
          return true
        }
        let _ = path.pop()
        vis[vi] = false
      }
    }
    false
  }

  for s in 0..<graph.node_count() {
    vis[s.to_int()] = true
    path.push(s)
    if dfs(s, 1) {
      return Some(path)
    }
    let _ = path.pop()
    vis[s.to_int()] = false
  }
  None
}

///|
/// Find a Hamiltonian cycle visiting every node in `graph` exactly once and
/// returning to the starting node, or `None` if none exists.
pub fn[G : @moongraph.Topology] hamiltonian_cycle(graph : G) -> Array[Int32]? {
  let n = graph.node_count().to_int()
  if n == 0 {
    return Some([])
  }
  if n == 1 {
    for v in graph.neighbors(0) {
      if v == 0 {
        return Some([0, 0])
      }
    }
    return None
  }
  let vis = Array::make(n, false)
  let path : Array[Int32] = [0]
  vis[0] = true
  fn dfs(u : Int32, count : Int32) -> Bool {
    if count == n {
      for v in graph.neighbors(u) {
        if v == 0 {
          path.push(0)
          return true
        }
      }
      return false
    }
    for v in graph.neighbors(u) {
      let vi = v.to_int()
      if !vis[vi] {
        vis[vi] = true
        path.push(v)
        if dfs(v, count + 1) {
          return true
        }
        let _ = path.pop()
        vis[vi] = false
      }
    }
    false
  }

  if dfs(0, 1) {
    Some(path)
  } else {
    None
  }
}
