///|
/// Up to `k` cheapest routes between two nodes, cheapest first, without repeats.
///
/// A route is a node sequence, so two routes that use different parallel edges
/// between the same nodes count as one; the cheapest of those edges is the one the
/// cost is computed with, exactly as `shortest` does.
pub fn[G : @moongraph.Topology] k_shortest(
  graph : G,
  from : Int32,
  to : Int32,
  k : Int32,
  weight? : (Int32) -> Double,
) -> Array[Array[Int32]] raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let out : Array[Array[Int32]] = []
  if k <= 0 {
    return out
  }
  let first = match shortest(graph, from, to, weight=w) {
    Some(route) => route
    None => return out
  }
  out.push(first)
  let candidates : Array[Array[Int32]] = []
  let candidate_cost : Array[Double] = []
  while out.length() < k {
    let previous = out[out.length() - 1]
    for at in 1..<previous.length() {
      let root = previous.exact_view(start=0, end=at).to_owned()
      let spur_from = root[root.length() - 1]
      // A route that shares this root may not reuse the edge it took out of the
      // spur node; banning the whole target node would rule out every route that
      // ends there, which is most of them.
      let banned_edges : Array[Bool] = Array::make(graph.edge_count(), false)
      for route in out {
        if route.length() > at {
          let mut same_root = true
          for i in 0..<at {
            if route[i] != root[i] {
              same_root = false
              break
            }
          }
          if same_root {
            let nbrs = graph.neighbors(spur_from)
            let eids = graph.incident(spur_from)
            for k in 0..<eids.length() {
              if nbrs[k] == route[at] {
                banned_edges[eids[k]] = true
              }
            }
          }
        }
      }
      let paths = search(graph, [spur_from], w, None, Some(banned_edges))
      match paths.path_to(to) {
        Some(spur) => {
          let joined : Array[Int32] = []
          for i in 0..<(root.length() - 1) {
            joined.push(root[i])
          }
          for node in spur {
            joined.push(node)
          }
          if !out.contains(joined) && !candidates.contains(joined) {
            candidates.push(joined)
            candidate_cost.push(cost_of(graph, joined, w))
          }
        }
        None => ()
      }
    }
    if candidates.length() == 0 {
      break
    }
    let mut best = 0
    for i in 1..<candidates.length() {
      if candidate_cost[i] < candidate_cost[best] {
        best = i
      }
    }
    out.push(candidates[best])
    candidates.remove(best) |> ignore
    candidate_cost.remove(best) |> ignore
  }
  out
}

///|
/// The cost of a node sequence, taking the cheapest edge between each pair.
fn[G : @moongraph.Topology] cost_of(
  graph : G,
  route : Array[Int32],
  w : (Int32) -> Double,
) -> Double {
  let mut total = 0.0
  for i in 1..<route.length() {
    match cheapest_edge(graph, route[i - 1], route[i], w) {
      Some(edge) => total = total + w(edge)
      None => ()
    }
  }
  total
}

///|
/// The cheapest edge between two adjacent nodes, which is what a node sequence
/// means when the graph has parallel edges.
fn[G : @moongraph.Topology] cheapest_edge(
  graph : G,
  from : Int32,
  to : Int32,
  w : (Int32) -> Double,
) -> Int32? {
  let nbrs = graph.neighbors(from)
  let eids = graph.incident(from)
  let mut best : Int32? = None
  let mut best_cost = 0.0
  for at in 0..<eids.length() {
    if nbrs[at] == to {
      let edge = eids[at]
      let cost = w(edge)
      if best is None || cost < best_cost {
        best = Some(edge)
        best_cost = cost
      }
    }
  }
  best
}

///|
/// The route that keeps the least capacity as high as possible: the widest path.
///
/// `distance[n]` is the bottleneck of the best route to `n` — the smallest edge
/// weight along it — not the sum. Useful when the weights are capacities,
/// bandwidths or confidences and the route is only as good as its worst link.
pub fn[G : @moongraph.Topology] widest(
  graph : G,
  source : Int32,
  weight? : (Int32) -> Double,
) -> @moongraph.Paths raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let n = graph.node_count()
  let distance : Array[Double?] = Array::make(n, (None : Double?))
  let previous : Array[Int32?] = Array::make(n, (None : Int32?))
  if source < 0 || source >= n {
    return { distance, previous, }
  }
  distance[source] = Some(@double.infinity)
  let heap = @moonstl.PairingHeap::new_by(cmp=@internal.entry_cmp)
  // The heap is a min-heap, so the bottleneck is stored negated.
  heap.insert((-@double.infinity, source)) |> ignore
  let settled : Array[Bool] = Array::make(n, false)
  while heap.pop() is Some((negated, node)) {
    if settled[node] {
      continue
    }
    settled[node] = true
    let base = -negated
    let nbrs = graph.neighbors(node)
    let eids = graph.incident(node)
    for at in 0..<eids.length() {
      let edge = eids[at]
      let to = nbrs[at]
      let step = w(edge)
      if step < 0.0 {
        raise @moongraph.Refused::NegativeWeight(edge~)
      }
      let bottleneck = if base < step { base } else { step }
      let better = match distance[to] {
        Some(old) => bottleneck > old
        None => true
      }
      if better {
        distance[to] = Some(bottleneck)
        previous[to] = Some(node)
        heap.insert((-bottleneck, to)) |> ignore
      }
    }
  }
  { distance, previous, }
}

///|
/// The cheapest route between two nodes, by whichever method the weights allow.
///
/// A graph whose edges are all non-negative takes the Dijkstra path; one with a
/// negative edge takes Bellman-Ford. The check costs one pass over the edges,
/// which is cheaper than making the caller decide.
pub fn[G : @moongraph.Topology] shortest(
  graph : G,
  from : Int32,
  to : Int32,
  weight? : (Int32) -> Double,
) -> Array[Int32]? raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  if from < 0 ||
    from >= graph.node_count() ||
    to < 0 ||
    to >= graph.node_count() {
    return None
  }
  let mut negative = false
  each_arc(graph, fn(_, _, edge) { if w(edge) < 0.0 { negative = true } })
  let paths = if negative {
    bellman_ford(graph, from, weight=w)
  } else {
    dijkstra(graph, from, weight=w)
  }
  paths.path_to(to)
}

///|
/// Whether any route joins the two nodes. Directed graphs follow the edge
/// direction, as every other function here does.
pub fn[G : @moongraph.Topology] has_path(
  graph : G,
  from : Int32,
  to : Int32,
) -> Bool {
  let n = graph.node_count()
  if from < 0 || from >= n || to < 0 || to >= n {
    return false
  }
  if from == to {
    return true
  }
  let seen : Array[Bool] = Array::make(n, false)
  let queue : Array[Int32] = [from]
  seen[from] = true
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    for nbr in graph.neighbors(node) {
      if nbr == to {
        return true
      }
      if !seen[nbr] {
        seen[nbr] = true
        queue.push(nbr)
      }
    }
  }
  false
}

///|
/// The cost of walking a node sequence, taking the cheapest edge between each
/// consecutive pair.
///
/// Refuses `Disconnected` when the sequence names two nodes with no edge between
/// them: a sequence that does not describe a walk has no weight, and answering 0
/// would hide the mistake.
pub fn[G : @moongraph.Topology] path_weight(
  graph : G,
  path : Array[Int32],
  weight? : (Int32) -> Double,
) -> Double raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let mut total = 0.0
  for i in 1..<path.length() {
    match cheapest_edge(graph, path[i - 1], path[i], w) {
      Some(edge) => total = total + w(edge)
      None =>
        raise @moongraph.Refused::Disconnected(from=path[i - 1], to=path[i])
    }
  }
  total
}
