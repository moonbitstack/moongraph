// Additional DAG algorithms: DFS topological order, generic DAG DP,
// Lengauer-Tarjan dominator tree, and minimum disjoint path cover.

///|
/// Topological order computed via post-order DFS. Raises `Refused::Cycle` if
/// the graph contains a directed cycle.
pub fn[G : @moongraph.Topology] topological_order_dfs(
  graph : G,
) -> Array[Int32] raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph).to_int()
  let state = Array::make(n, 0) // 0=unvisited, 1=visiting, 2=done
  let rev : Array[Int32] = []
  let stack : Array[Int32] = []
  fn dfs(u : Int32) -> Unit raise @moongraph.Refused {
    let ui = u.to_int()
    state[ui] = 1
    stack.push(u)
    for v in @moongraph.Topology::neighbors(graph, u) {
      let vi = v.to_int()
      if state[vi] == 1 {
        let cyc : Array[Int32] = []
        let mut idx = stack.length() - 1
        while idx >= 0 {
          cyc.push(stack[idx])
          if stack[idx] == v {
            break
          }
          idx -= 1
        }
        cyc.rev_in_place()
        raise @moongraph.Refused::Cycle(nodes=cyc)
      }
      if state[vi] == 0 {
        dfs(v)
      }
    }
    let _ = stack.pop()
    state[ui] = 2
    rev.push(u)
  }

  for i in 0..<graph.node_count() {
    if state[i.to_int()] == 0 {
      dfs(i)
    }
  }
  rev.rev_in_place()
  rev
}

///|
/// Generic dynamic programming over a DAG in topological order.
/// Initializes each node `u` with `init(u)`, then relaxes each directed edge
/// `(u -> v, eid)` via `relax(u, v, eid, dp[u], dp[v]) -> T`.
pub fn[G : @moongraph.Topology, T] dag_dp(
  graph : G,
  init : (Int32) -> T,
  relax : (Int32, Int32, Int32, T, T) -> T,
) -> Array[T] raise @moongraph.Refused {
  let order = topological_order(graph)
  let n = @moongraph.Topology::node_count(graph).to_int()
  let dp : Array[T] = Array::makei(n, fn(i) { init(i) })
  for u in order {
    let nbrs = graph.neighbors(u)
    let incs = graph.incident(u)
    for k = 0; k < nbrs.length(); k = k + 1 {
      let v = nbrs[k]
      let eid = incs[k]
      dp[v.to_int()] = relax(u, v, eid, dp[u.to_int()], dp[v.to_int()])
    }
  }
  dp
}

///|
/// Immediate dominators computed via Lengauer-Tarjan (`O((V + E) alpha(V))`).
/// Returns an array `idom` where `idom[u]` is the immediate dominator of `u`
/// (`None` for `root` and unreachable nodes).
pub fn[G : @moongraph.Topology + @moongraph.Inbound] dominator_tree(
  graph : G,
  root : Int32,
) -> Array[Int32?] raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if root < 0 || root >= n {
    raise @moongraph.Refused::OutOfRange(node=root)
  }
  let ni = n.to_int()
  let idom : Array[Int32?] = Array::make(ni, None)
  idom[root.to_int()] = Some(root)
  let dfnum = Array::make(ni, -1)
  let vertex : Array[Int32] = []
  let parent = Array::make(ni, -1)
  let semi = Array::make(ni, 0)
  let ancestor = Array::make(ni, -1)
  let label = Array::makei(ni, fn(i) { i })
  let bucket : Array[Array[Int32]] = Array::makei(ni, fn(_) { [] })
  let raw_idom = Array::make(ni, -1)

  fn dfs(u : Int32) -> Unit {
    let ui = u.to_int()
    dfnum[ui] = vertex.length()
    vertex.push(u)
    semi[ui] = dfnum[ui]
    for v in @moongraph.Topology::neighbors(graph, u) {
      let vi = v.to_int()
      if dfnum[vi] < 0 {
        parent[vi] = ui
        dfs(v)
      }
    }
  }

  fn compress(v : Int32) -> Unit {
    if ancestor[v] >= 0 && ancestor[ancestor[v]] >= 0 {
      compress(ancestor[v])
      if semi[label[ancestor[v]]] < semi[label[v]] {
        label[v] = label[ancestor[v]]
      }
      ancestor[v] = ancestor[ancestor[v]]
    }
  }

  fn eval(v : Int32) -> Int32 {
    if ancestor[v] < 0 {
      return v
    }
    compress(v)
    label[v]
  }

  dfs(root)
  let m = vertex.length()
  let mut i = m - 1
  while i >= 1 {
    let w = vertex[i].to_int()
    for p in @moongraph.Inbound::in_neighbors(graph, vertex[i]) {
      let pi = p.to_int()
      if dfnum[pi] >= 0 {
        let u = eval(pi)
        if semi[u] < semi[w] {
          semi[w] = semi[u]
        }
      }
    }
    bucket[vertex[semi[w]].to_int()].push(vertex[i])
    let pw = parent[w]
    ancestor[w] = pw
    for v in bucket[pw] {
      let vi = v.to_int()
      let u = eval(vi)
      raw_idom[vi] = if semi[u] < semi[vi] { u } else { pw }
    }
    bucket[pw].clear()
    i -= 1
  }
  for j = 1; j < m; j = j + 1 {
    let w = vertex[j].to_int()
    if raw_idom[w] != vertex[semi[w]].to_int() {
      raw_idom[w] = raw_idom[raw_idom[w]]
    }
    idom[w] = Some(raw_idom[w])
  }
  idom
}

///|
/// Minimum vertex-disjoint path cover of a DAG via maximum bipartite matching on
/// the split graph (`u_out -> v_in`). Returns the cover as an array of directed
/// vertex paths.
pub fn[G : @moongraph.Topology] minimum_path_cover(
  graph : G,
) -> Array[Array[Int32]] raise @moongraph.Refused {
  let _ = topological_order(graph)
  let n = @moongraph.Topology::node_count(graph).to_int()
  if n == 0 {
    return []
  }
  // Kuhn/augmenting-path bipartite matching on L = 0..<n, R = 0..<n
  let match_l = Array::make(n, -1)
  let match_r = Array::make(n, -1)
  let seen = Array::make(n, false)
  fn dfs_match(u : Int32) -> Bool {
    for v in graph.neighbors(u) {
      let vi = v.to_int()
      if seen[vi] {
        continue
      }
      seen[vi] = true
      if match_r[vi] < 0 || dfs_match(match_r[vi]) {
        match_r[vi] = u
        match_l[u] = vi
        return true
      }
    }
    false
  }

  for u = 0; u < n; u = u + 1 {
    for k = 0; k < n; k = k + 1 {
      seen[k] = false
    }
    let _ = dfs_match(u)
  }
  let paths : Array[Array[Int32]] = []
  for u = 0; u < n; u = u + 1 {
    if match_r[u] < 0 {
      let path : Array[Int32] = []
      let mut cur = u
      while cur >= 0 {
        path.push(cur)
        cur = match_l[cur]
      }
      paths.push(path)
    }
  }
  paths
}
