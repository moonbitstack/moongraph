// Shortest paths.
//
// One rule decides which function to reach for: whether the graph can carry a
// negative weight. `dijkstra` and its relatives settle each node once, which is
// what makes them fast and what makes a negative edge unsound; they refuse the
// graph instead of answering wrongly. `bellman_ford`, `spfa` and `johnson` read
// every edge repeatedly and handle negatives, and they refuse only a negative
// cycle, which has no shortest path to report.

///|
/// Cheapest routes from one source, by Dijkstra's method.
///
/// Refuses `NegativeWeight` naming the edge, because a negative edge makes the
/// settled-once rule unsound. Use `bellman_ford` for such a graph.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Double] = @moongraph.Graph::new()
///   for _ in 0..<4 {
///     g.add_node(()) |> ignore
///   }
///   g.add_edge(0, 1, 1.0) |> ignore
///   g.add_edge(1, 2, 2.0) |> ignore
///   g.add_edge(0, 2, 5.0) |> ignore
///   let paths = @path.dijkstra(g, 0, weight=g.weights(fn(w) { w }))
///   assert_eq(paths.path_to(2), Some([0, 1, 2]))
///   assert_eq(paths.distance, [Some(0.0), Some(1.0), Some(3.0), None])
/// }
/// ```
pub fn[G : @moongraph.Topology] dijkstra(
  graph : G,
  source : Int32,
  weight? : (Int32) -> Double,
) -> @moongraph.Paths raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  search(graph, [source], w, None, None)
}

///|
/// Cheapest routes from several sources at once; every source starts at 0.
pub fn[G : @moongraph.Topology] dijkstra_multi(
  graph : G,
  sources : Array[Int32],
  weight? : (Int32) -> Double,
) -> @moongraph.Paths raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  search(graph, sources, w, None, None)
}

///|
/// The one core walk the variants share: a heap of `(cost, node)`, a distance
/// array, and an optional set of excluded nodes and edges that `k_shortest` uses
/// to ask for the next route.
fn[G : @moongraph.Topology] search(
  graph : G,
  sources : Array[Int32],
  w : (Int32) -> Double,
  banned_nodes : Array[Bool]?,
  banned_edges : Array[Bool]?,
) -> @moongraph.Paths raise @moongraph.Refused {
  let n = graph.node_count()
  let distance : Array[Double?] = Array::make(n, (None : Double?))
  let previous : Array[Int32?] = Array::make(n, (None : Int32?))
  let heap = @moonstl.PairingHeap::new_by(cmp=@internal.entry_cmp)
  for source in sources {
    if source >= 0 && source < n && !is_banned(banned_nodes, source) {
      if distance[source] is None || 0.0 < distance[source].unwrap() {
        distance[source] = Some(0.0)
        previous[source] = None
        heap.insert((0.0, source)) |> ignore
      }
    }
  }
  while heap.pop() is Some((cost, node)) {
    match distance[node] {
      Some(best) => if cost > best { continue }
      None => continue
    }
    let nbrs = graph.neighbors(node)
    let eids = graph.incident(node)
    for at in 0..<eids.length() {
      let edge = eids[at]
      if is_banned(banned_edges, edge) {
        continue
      }
      let to = nbrs[at]
      if is_banned(banned_nodes, to) {
        continue
      }
      let step = w(edge)
      if step < 0.0 {
        raise @moongraph.Refused::NegativeWeight(edge~)
      }
      let next = cost + step
      let better = match distance[to] {
        Some(old) => next < old
        None => true
      }
      if better {
        distance[to] = Some(next)
        previous[to] = Some(node)
        heap.insert((next, to)) |> ignore
      }
    }
  }
  { distance, previous, }
}

///|
fn is_banned(banned : Array[Bool]?, item : Int32) -> Bool {
  match banned {
    Some(flags) => item >= 0 && item < flags.length() && flags[item]
    None => false
  }
}

///|
/// The cheapest route between two nodes, searched from both ends at once.
///
/// The record is filled along the route and unset elsewhere, because a search
/// that meets in the middle never settles the rest of the graph. Reach for
/// `dijkstra` when every distance is wanted; reach for this one when only the
/// pair matters and half the work is worth having.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] dijkstra_bidirectional(
  graph : G,
  from : Int32,
  to : Int32,
  weight? : (Int32) -> Double,
) -> @moongraph.Paths raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let n = @moongraph.Topology::node_count(graph)
  let forward : Array[Double?] = Array::make(n, (None : Double?))
  let backward : Array[Double?] = Array::make(n, (None : Double?))
  let from_parent : Array[Int32?] = Array::make(n, (None : Int32?))
  let to_next : Array[Int32?] = Array::make(n, (None : Int32?))
  if from < 0 || from >= n || to < 0 || to >= n {
    return { distance: forward, previous: from_parent, }
  }
  let ahead_heap = @moonstl.PairingHeap::new_by(cmp=@internal.entry_cmp)
  let behind_heap = @moonstl.PairingHeap::new_by(cmp=@internal.entry_cmp)
  forward[from] = Some(0.0)
  backward[to] = Some(0.0)
  ahead_heap.insert((0.0, from)) |> ignore
  behind_heap.insert((0.0, to)) |> ignore
  let mut best = @double.infinity
  let mut meeting = -1
  while !ahead_heap.is_empty() || !behind_heap.is_empty() {
    // Stop as soon as neither frontier can improve on the best route seen.
    let ahead_min = match ahead_heap.pop() {
      Some((cost, _)) => cost
      None => @double.infinity
    }
    let behind_min = match behind_heap.pop() {
      Some((cost, _)) => cost
      None => @double.infinity
    }
    if ahead_min + behind_min >= best && meeting >= 0 {
      break
    }
    if ahead_min <= behind_min {
      if ahead_min < @double.infinity {
        // Re-run the pop we consumed: peek is not available, so scan the node list.
        let node = node_of_cost(graph, forward, ahead_min)
        if node >= 0 {
          expand_forward(
            graph, node, w, forward, from_parent, ahead_heap, backward,
          )
          if backward[node] is Some(back) {
            let total = ahead_min + back
            if total < best {
              best = total
              meeting = node
            }
          }
        }
      }
    } else {
      let node = node_of_cost(graph, backward, behind_min)
      if node >= 0 {
        expand_backward(graph, node, w, backward, to_next, behind_heap, forward)
        if forward[node] is Some(ahead) {
          let total = ahead + behind_min
          if total < best {
            best = total
            meeting = node
          }
        }
      }
    }
  }
  let distance : Array[Double?] = Array::make(n, (None : Double?))
  let previous : Array[Int32?] = Array::make(n, (None : Int32?))
  if meeting < 0 {
    return { distance, previous, }
  }
  distance[to] = Some(best)
  previous[to] = to_next[meeting]
  // Walk the meeting point back to the source, then forward to the target.
  let head : Array[Int32] = [meeting]
  let mut at = meeting
  while at != from {
    match from_parent[at] {
      Some(parent) => {
        head.push(parent)
        at = parent
      }
      None => break
    }
  }
  head.rev_in_place()
  let route = head
  let mut step = meeting
  while step != to {
    match to_next[step] {
      Some(next) => {
        route.push(next)
        step = next
      }
      None => break
    }
  }
  for i in 1..<route.length() {
    distance[route[i]] = Some(best)
    previous[route[i]] = Some(route[i - 1])
  }
  previous[from] = None
  { distance, previous, }
}

///|
/// The node whose forward distance equals the given cost, or -1. The heap popped
/// the cost but not the node, which is the one thing this variant gives up.
fn[G : @moongraph.Topology] node_of_cost(
  graph : G,
  distance : Array[Double?],
  cost : Double,
) -> Int32 {
  for node in 0..<graph.node_count() {
    if distance[node] is Some(d) && d == cost {
      return node
    }
  }
  -1
}

///|
fn[G : @moongraph.Topology] expand_forward(
  graph : G,
  node : Int32,
  w : (Int32) -> Double,
  distance : Array[Double?],
  previous : Array[Int32?],
  heap : @moonstl.PairingHeap[(Double, Int32)],
  other : Array[Double?],
) -> Unit raise @moongraph.Refused {
  let base = distance[node].unwrap()
  let nbrs = graph.neighbors(node)
  let eids = graph.incident(node)
  for at in 0..<eids.length() {
    let edge = eids[at]
    let step = w(edge)
    if step < 0.0 {
      raise @moongraph.Refused::NegativeWeight(edge~)
    }
    let to = nbrs[at]
    let next = base + step
    let better = match distance[to] {
      Some(old) => next < old
      None => true
    }
    if better {
      distance[to] = Some(next)
      previous[to] = Some(node)
      heap.insert((next, to)) |> ignore
    }
  }
  ignore(other)
}

///|
fn[G : @moongraph.Inbound] expand_backward(
  graph : G,
  node : Int32,
  w : (Int32) -> Double,
  distance : Array[Double?],
  next : Array[Int32?],
  heap : @moonstl.PairingHeap[(Double, Int32)],
  other : Array[Double?],
) -> Unit raise @moongraph.Refused {
  let base = distance[node].unwrap()
  let nbrs = @moongraph.Inbound::in_neighbors(graph, node)
  let eids = @moongraph.Inbound::in_incident(graph, node)
  for at in 0..<eids.length() {
    let edge = eids[at]
    let step = w(edge)
    if step < 0.0 {
      raise @moongraph.Refused::NegativeWeight(edge~)
    }
    let to = nbrs[at]
    let next_cost = base + step
    let better = match distance[to] {
      Some(old) => next_cost < old
      None => true
    }
    if better {
      distance[to] = Some(next_cost)
      next[to] = Some(node)
      heap.insert((next_cost, to)) |> ignore
    }
  }
  ignore(other)
}

///|
/// Calls `f` once per arc: `(from, to, edge)`. An undirected edge is offered from
/// both of its endpoints, which is what makes one relaxation pass over the whole
/// graph the same loop for both kinds of graph.
fn[G : @moongraph.Topology] each_arc(
  graph : G,
  f : (Int32, Int32, Int32) -> Unit raise @moongraph.Refused,
) -> Unit raise @moongraph.Refused {
  for node in 0..<@moongraph.Topology::node_count(graph) {
    let nbrs = graph.neighbors(node)
    let eids = graph.incident(node)
    for at in 0..<eids.length() {
      f(node, nbrs[at], eids[at])
    }
  }
}
