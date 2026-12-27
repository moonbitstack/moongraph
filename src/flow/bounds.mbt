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
