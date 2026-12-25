// Additional max-flow solvers (Ford-Fulkerson, ISAP, HLPP), lower-upper
// bounded flow, and maximum-weight closure (Picard's reduction).

///|
/// Ford-Fulkerson max-flow via DFS augmenting paths.
pub fn Network::ford_fulkerson(
  self : Network,
  source : Int32,
  sink : Int32,
) -> Unit {
  let n = self.n
  let vis = Array::make(n, 0)
  let mut stamp = 1
  fn dfs(u : Int32, pushed : Double) -> Double {
    if u == sink {
      return pushed
    }
    vis[u] = stamp
    for arc in self.arcs[u] {
      let c = self.cap[arc]
      let v = self.to[arc]
      if c > 1.0e-12 && vis[v] != stamp {
        let tr = dfs(v, if pushed < c { pushed } else { c })
        if tr > 1.0e-12 {
          self.cap[arc] -= tr
          self.cap[self.pair[arc]] += tr
          return tr
        }
      }
    }
    0.0
  }

  while true {
    let pushed = dfs(source, 1.0e300)
    if pushed <= 1.0e-12 {
      break
    }
    self.value += pushed
    stamp += 1
  }
}

///|
/// Improved Shortest Augmenting Path (ISAP) max-flow with current-arc
/// optimization and gap heuristic.
pub fn Network::isap(self : Network, source : Int32, sink : Int32) -> Unit {
  let n = self.n
  if source == sink {
    return
  }
  let dist = Array::make(n, n)
  let gap = Array::make(n + 1, 0)
  let cur = Array::make(n, 0)
  let q : Array[Int32] = [sink]
  dist[sink] = 0
  let mut qh = 0
  while qh < q.length() {
    let v = q[qh]
    qh += 1
    for arc in self.arcs[v] {
      let rev = self.pair[arc]
      let u = self.to[arc]
      if self.cap[rev] > 1.0e-12 && dist[u] == n {
        dist[u] = dist[v] + 1
        q.push(u)
      }
    }
  }
  if dist[source] == n {
    return
  }
  for i = 0; i < n; i = i + 1 {
    if dist[i] < n {
      gap[dist[i]] += 1
    }
  }

  fn dfs(u : Int32, limit : Double) -> Double {
    if u == sink {
      return limit
    }
    let mut flow = 0.0
    let arcs = self.arcs[u]
    while cur[u] < arcs.length() {
      let arc = arcs[cur[u]]
      let v = self.to[arc]
      let c = self.cap[arc]
      if c > 1.0e-12 && dist[u] == dist[v] + 1 {
        let rem = limit - flow
        let pushed = dfs(v, if rem < c { rem } else { c })
        if pushed > 1.0e-12 {
          self.cap[arc] -= pushed
          self.cap[self.pair[arc]] += pushed
          flow += pushed
          if (limit - flow).abs() <= 1.0e-12 {
            return flow
          }
        }
      }
      cur[u] += 1
    }
    let du = dist[u]
    gap[du] -= 1
    if gap[du] == 0 {
      dist[source] = n
      return flow
    }
    let mut min_d = n - 1
    for arc in arcs {
      if self.cap[arc] > 1.0e-12 && dist[self.to[arc]] < min_d {
        min_d = dist[self.to[arc]]
      }
    }
    dist[u] = min_d + 1
    gap[dist[u]] += 1
    cur[u] = 0
    flow
  }

  while dist[source] < n {
    for i = 0; i < n; i = i + 1 {
      cur[i] = 0
    }
    self.value += dfs(source, 1.0e300)
  }
}

///|
/// Highest-Label Preflow-Push (HLPP) max-flow with global relabeling and gap
/// heuristic.
pub fn Network::hlpp(self : Network, source : Int32, sink : Int32) -> Unit {
  let n = self.n
  if source == sink {
    return
  }
  let height = Array::make(n, n)
  let excess = Array::make(n, 0.0)
  let count = Array::make(2 * n + 2, 0)
  let active = Array::make(n, false)
  let buckets : Array[Array[Int32]] = Array::makei(2 * n + 2, fn(_) { [] })
  let mut max_h = 0

  fn enqueue(u : Int32) -> Unit {
    if u != source &&
      u != sink &&
      !active[u] &&
      excess[u] > 1.0e-12 &&
      height[u] < n {
      active[u] = true
      buckets[height[u]].push(u)
      if height[u] > max_h {
        max_h = height[u]
      }
    }
  }

  // Backward BFS from sink for exact initial heights
  height[sink] = 0
  let q : Array[Int32] = [sink]
  let mut qh = 0
  while qh < q.length() {
    let v = q[qh]
    qh += 1
    for arc in self.arcs[v] {
      let u = self.to[arc]
      if self.cap[self.pair[arc]] > 1.0e-12 && height[u] == n {
        height[u] = height[v] + 1
        q.push(u)
      }
    }
  }
  if height[source] == n {
    return
  }
  height[source] = n
  for i = 0; i < n; i = i + 1 {
    if height[i] < 2 * n + 2 {
      count[height[i]] += 1
    }
  }
  for arc in self.arcs[source] {
    let c = self.cap[arc]
    if c > 1.0e-12 {
      let v = self.to[arc]
      self.cap[arc] = 0.0
      self.cap[self.pair[arc]] += c
      excess[v] += c
      enqueue(v)
    }
  }

  while max_h >= 0 {
    if buckets[max_h].length() == 0 {
      max_h -= 1
      continue
    }
    let u = buckets[max_h].pop().unwrap()
    active[u] = false
    if height[u] >= n || excess[u] <= 1.0e-12 {
      continue
    }
    let mut pushed_all = false
    for arc in self.arcs[u] {
      let v = self.to[arc]
      let c = self.cap[arc]
      if c > 1.0e-12 && height[u] == height[v] + 1 {
        let d = if excess[u] < c { excess[u] } else { c }
        self.cap[arc] -= d
        self.cap[self.pair[arc]] += d
        excess[u] -= d
        excess[v] += d
        enqueue(v)
        if excess[u] <= 1.0e-12 {
          pushed_all = true
          break
        }
      }
    }
    if !pushed_all && excess[u] > 1.0e-12 {
      let old_h = height[u]
      count[old_h] -= 1
      if count[old_h] == 0 && old_h < n {
        for v = 0; v < n; v = v + 1 {
          if v != source && v != sink && height[v] > old_h && height[v] < n {
            count[height[v]] -= 1
            height[v] = n + 1
          }
        }
      }
      let mut min_h = 2 * n
      for arc in self.arcs[u] {
        if self.cap[arc] > 1.0e-12 && height[self.to[arc]] + 1 < min_h {
          min_h = height[self.to[arc]] + 1
        }
      }
      height[u] = min_h
      if min_h < 2 * n + 2 {
        count[min_h] += 1
      }
      enqueue(u)
    }
  }
  self.value = excess[sink]
}

///|
/// Directed edge with lower and upper flow capacity bounds `[lower, upper]`.
pub(all) struct BoundedEdge {
  from : Int32
  to : Int32
  lower : Double
  upper : Double
}

///|
fn build_bounded_network(
  n : Int32,
  edges : Array[BoundedEdge],
) -> (Network, Array[Int32], Array[Double], Int32, Int32, Double) raise @moongraph.Refused {
  let ss = n
  let tt = n + 1
  let total_n = n + 2
  let arcs : Array[Array[Int32]] = Array::makei(total_n, fn(_) { [] })
  let to : Array[Int32] = []
  let cap : Array[Double] = []
  let edge : Array[Int32] = []
  let pair : Array[Int32] = []
  fn add_arc(u : Int32, v : Int32, c : Double, eid : Int32) -> Int32 {
    let f = to.length()
    let b = f + 1
    arcs[u].push(f)
    arcs[v].push(b)
    to.push(v)
    cap.push(c)
    edge.push(eid)
    pair.push(b)
    to.push(u)
    cap.push(0.0)
    edge.push(eid)
    pair.push(f)
    f
  }

  let balance = Array::make(n, 0.0)
  let fwd_arc : Array[Int32] = []
  let lowers : Array[Double] = []
  for eid = 0; eid < edges.length(); eid = eid + 1 {
    let e = edges[eid]
    if e.from < 0 || e.from >= n {
      raise @moongraph.Refused::OutOfRange(node=e.from)
    }
    if e.to < 0 || e.to >= n {
      raise @moongraph.Refused::OutOfRange(node=e.to)
    }
    if e.upper < e.lower || e.lower < 0.0 {
      raise @moongraph.Refused::NoSolution
    }
    balance[e.from] -= e.lower
    balance[e.to] += e.lower
    lowers.push(e.lower)
    fwd_arc.push(add_arc(e.from, e.to, e.upper - e.lower, eid))
  }
  let mut req = 0.0
  for u = 0; u < n; u = u + 1 {
    if balance[u] > 1.0e-12 {
      let _ = add_arc(ss, u, balance[u], -1)
      req += balance[u]
    } else if balance[u] < -1.0e-12 {
      let _ = add_arc(u, tt, -balance[u], -1)
    }
  }
  (
    { n: total_n, arcs, to, cap, edge, pair, value: 0.0, },
    fwd_arc,
    lowers,
    ss,
    tt,
    req,
  )
}

///|
/// Find a feasible circulation with edge lower/upper capacity bounds
/// `[lower, upper]` (no source/sink), returning flow per edge. Raises
/// `Refused::NoSolution` if no feasible circulation exists.
pub fn feasible_flow_bounds(
  node_count : Int32,
  edges : Array[BoundedEdge],
) -> Array[Double] raise @moongraph.Refused {
  let (net, fwd_arc, lowers, ss, tt, req) = build_bounded_network(
    node_count, edges,
  )
  net.dinitz(ss, tt)
  if (net.value - req).abs() > 1.0e-9 {
    raise @moongraph.Refused::NoSolution
  }
  Array::makei(edges.length(), fn(i) {
    let rev = net.pair[fwd_arc[i]]
    lowers[i] + net.cap[rev]
  })
}

///|
/// Maximum `source -> sink` flow subject to per-edge `[lower, upper]` capacity
/// bounds. Returns `(total_flow, per_edge_flow)`.
pub fn max_flow_bounds(
  node_count : Int32,
  source : Int32,
  sink : Int32,
  edges : Array[BoundedEdge],
) -> (Double, Array[Double]) raise @moongraph.Refused {
  if source < 0 || source >= node_count {
    raise @moongraph.Refused::OutOfRange(node=source)
  }
  if sink < 0 || sink >= node_count {
    raise @moongraph.Refused::OutOfRange(node=sink)
  }
  let (net, fwd_arc, lowers, ss, tt, req) = build_bounded_network(
    node_count, edges,
  )
  let inf = 1.0e100
  let f_ts = net.to.length()
  let b_ts = f_ts + 1
  net.arcs[sink].push(f_ts)
  net.arcs[source].push(b_ts)
  net.to.push(source)
  net.cap.push(inf)
  net.edge.push(-1)
  net.pair.push(b_ts)
  net.to.push(sink)
  net.cap.push(0.0)
  net.edge.push(-1)
  net.pair.push(f_ts)

  net.dinitz(ss, tt)
  if (net.value - req).abs() > 1.0e-9 {
    raise @moongraph.Refused::NoSolution
  }
  let base_flow = net.cap[b_ts]
  net.cap[f_ts] = 0.0
  net.cap[b_ts] = 0.0
  net.value = 0.0
  net.dinitz(source, sink)
  let total = base_flow + net.value
  let per_edge = Array::makei(edges.length(), fn(i) {
    let rev = net.pair[fwd_arc[i]]
    lowers[i] + net.cap[rev]
  })
  (total, per_edge)
}

///|
/// Minimum `source -> sink` flow subject to per-edge `[lower, upper]` capacity
/// bounds. Returns `(total_flow, per_edge_flow)`.
pub fn min_flow_bounds(
  node_count : Int32,
  source : Int32,
  sink : Int32,
  edges : Array[BoundedEdge],
) -> (Double, Array[Double]) raise @moongraph.Refused {
  if source < 0 || source >= node_count {
    raise @moongraph.Refused::OutOfRange(node=source)
  }
  if sink < 0 || sink >= node_count {
    raise @moongraph.Refused::OutOfRange(node=sink)
  }
  let (net, fwd_arc, lowers, ss, tt, req) = build_bounded_network(
    node_count, edges,
  )
  let inf = 1.0e100
  let f_ts = net.to.length()
  let b_ts = f_ts + 1
  net.arcs[sink].push(f_ts)
  net.arcs[source].push(b_ts)
  net.to.push(source)
  net.cap.push(inf)
  net.edge.push(-1)
  net.pair.push(b_ts)
  net.to.push(sink)
  net.cap.push(0.0)
  net.edge.push(-1)
  net.pair.push(f_ts)

  net.dinitz(ss, tt)
  if (net.value - req).abs() > 1.0e-9 {
    raise @moongraph.Refused::NoSolution
  }
  let base_flow = net.cap[b_ts]
  net.cap[f_ts] = 0.0
  net.cap[b_ts] = 0.0
  net.value = 0.0
  net.dinitz(sink, source)
  let total = base_flow - net.value
  let per_edge = Array::makei(edges.length(), fn(i) {
    let rev = net.pair[fwd_arc[i]]
    lowers[i] + net.cap[rev]
  })
  (total, per_edge)
}

///|
/// Maximum-weight closure of a directed graph (project selection / Picard's
/// min-cut reduction): picks a closed subset `S` (no edge leaves `S`) maximizing
/// `sum_{u in S} weights[u]`. Returns `(max_weight, selected_nodes)`.
pub fn[G : @moongraph.Topology] max_weight_closure(
  graph : G,
  weights : Array[Double],
) -> (Double, Array[Int32]) raise @moongraph.Refused {
  let n = graph.node_count()
  if weights.length() != n {
    raise @moongraph.Refused::NoSolution
  }
  let ss = n
  let tt = n + 1
  let total_n = n + 2
  let arcs : Array[Array[Int32]] = Array::makei(total_n, fn(_) { [] })
  let to : Array[Int32] = []
  let cap : Array[Double] = []
  let edge : Array[Int32] = []
  let pair : Array[Int32] = []
  fn add_arc(u : Int32, v : Int32, c : Double) -> Unit {
    let f = to.length()
    let b = f + 1
    arcs[u].push(f)
    arcs[v].push(b)
    to.push(v)
    cap.push(c)
    edge.push(-1)
    pair.push(b)
    to.push(u)
    cap.push(0.0)
    edge.push(-1)
    pair.push(f)
  }

  let mut pos_sum = 0.0
  for u = 0; u < n; u = u + 1 {
    if weights[u] > 0.0 {
      pos_sum += weights[u]
      add_arc(ss, u, weights[u])
    } else if weights[u] < 0.0 {
      add_arc(u, tt, -weights[u])
    }
    for v in graph.neighbors(u) {
      add_arc(u, v, 1.0e100)
    }
  }
  let net : Network = { n: total_n, arcs, to, cap, edge, pair, value: 0.0, }
  net.dinitz(ss, tt)
  let side = net.source_side(ss)
  let chosen : Array[Int32] = []
  for u = 0; u < n; u = u + 1 {
    if side[u] {
      chosen.push(u)
    }
  }
  (pos_sum - net.value, chosen)
}
