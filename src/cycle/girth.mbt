///|
/// The length of the shortest cycle, following the arcs of a directed graph, or `None`
/// when the graph has no closed walk.
///
/// A self-loop makes the girth 1, and two parallel edges make it 2.
///
/// A directed graph is read through its arcs, so its girth is the shortest closed walk
/// that follows them: a graph whose undirected shadow has a cycle but whose arcs never
/// come back has no girth at all. An undirected girth is the shortest cycle seen from
/// every node in turn; for a directed one the walk starts and returns at the same node and
/// the cost is the number of arcs it used.
pub fn[G : @moongraph.Topology] girth(graph : G) -> Int32? {
  if @moongraph.Topology::directed(graph) {
    directed_girth(graph)
  } else {
    undirected_girth(graph)
  }
}

///|
/// The shortest cycle of an undirected graph, by a breadth-first walk from every node.
///
/// The edge a walk arrived on is the one edge that cannot close a cycle: any other edge
/// reaching a node already placed joins two paths and closes a walk of their lengths
/// plus that edge. Reading the arrival by edge rather than by node is what makes a pair
/// of parallel edges a cycle of two.
fn[G : @moongraph.Topology] undirected_girth(graph : G) -> Int32? {
  let n = @moongraph.Topology::node_count(graph)
  let mut best : Int32? = None
  for start in 0..<n {
    let depth : Array[Int32] = Array::make(n, -1)
    let entry : Array[Int32] = Array::make(n, -1)
    let queue : Array[Int32] = [start]
    depth[start] = 0
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      let nbrs = @moongraph.Topology::neighbors(graph, node)
      let edges = @moongraph.Topology::incident(graph, node)
      for at in 0..<nbrs.length() {
        let nbr = nbrs[at]
        if nbr == node {
          return Some(1)
        }
        if depth[nbr] < 0 {
          depth[nbr] = depth[node] + 1
          entry[nbr] = edges[at]
          queue.push(nbr)
        } else if entry[node] != edges[at] {
          let length = depth[node] + depth[nbr] + 1
          best = match best {
            Some(old) => if length < old { Some(length) } else { Some(old) }
            None => Some(length)
          }
        }
      }
    }
  }
  best
}

///|
/// The shortest cycle of a directed graph: a breadth-first walk from every node, and
/// every arc that lands back on the node the walk started from closes one.
///
/// A walk to a node is the cheapest way there, so the arc home closes the cheapest cycle
/// through that start; the cheapest of those is the girth.
fn[G : @moongraph.Topology] directed_girth(graph : G) -> Int32? {
  let n = @moongraph.Topology::node_count(graph)
  let mut best : Int32? = None
  for start in 0..<n {
    let depth : Array[Int32] = Array::make(n, -1)
    let queue : Array[Int32] = [start]
    depth[start] = 0
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      for nbr in @moongraph.Topology::neighbors(graph, node) {
        if nbr == start {
          let length = depth[node] + 1
          best = match best {
            Some(old) => if length < old { Some(length) } else { Some(old) }
            None => Some(length)
          }
        }
        if depth[nbr] < 0 {
          depth[nbr] = depth[node] + 1
          queue.push(nbr)
        }
      }
    }
    match best {
      Some(1) => return best
      _ => ()
    }
  }
  best
}

///|
/// A set of edges whose removal leaves a graph without cycles, chosen greedily.
///
/// Refuses nothing: a graph that is already acyclic gives an empty set. The set is
/// a heuristic answer, not the smallest possible one.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] feedback_arc_set(
  graph : G,
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  // Ordering by decreasing out-minus-in puts the sources first; every edge that
  // points backwards in that order closes a cycle now or later.
  let order : Array[Int32] = Array::makei(n, fn(i) { i })
  let score = fn(node : Int32) {
    @moongraph.Topology::incident(graph, node).length() -
    @moongraph.Inbound::in_incident(graph, node).length()
  }
  order.sort_by(fn(a, b) {
    let sa = score(a)
    let sb = score(b)
    if sa != sb {
      sb - sa
    } else {
      a - b
    }
  })
  let position : Array[Int32] = Array::make(n, 0)
  for i in 0..<n {
    position[order[i]] = i
  }
  let out : Array[Int32] = []
  for node in 0..<n {
    let nbrs = @moongraph.Topology::neighbors(graph, node)
    let eids = @moongraph.Topology::incident(graph, node)
    for at in 0..<eids.length() {
      if position[nbrs[at]] <= position[node] {
        out.push(eids[at])
      }
    }
  }
  out.sort()
  out
}

///|
/// The smallest cost-to-weight ratio over all cycles.
///
/// Found by binary search: for a candidate ratio `r`, the graph reweighted as
/// `cost - r * weight` has a negative cycle exactly when a cycle beats `r`.
pub fn[G : @moongraph.Topology] min_cycle_ratio(
  graph : G,
  cost~ : (Int32) -> Double,
  weight? : (Int32) -> Double,
) -> Double raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    raise @moongraph.Refused::NoSolution
  }
  let mut low = -1.0e18
  let mut high = 1.0e18
  for edge in 0..<@moongraph.Topology::edge_count(graph) {
    let ratio = cost(edge) / w(edge)
    if ratio < low {
      low = ratio
    }
    if ratio > high {
      high = ratio
    }
  }
  for _ in 0..<100 {
    let mid = (low + high) / 2.0
    if has_negative_cycle(graph, cost, w, mid) {
      high = mid
    } else {
      low = mid
    }
  }
  (low + high) / 2.0
}

///|
/// Whether the graph has a cycle with a negative total under `cost - ratio * weight`.
fn[G : @moongraph.Topology] has_negative_cycle(
  graph : G,
  cost : (Int32) -> Double,
  w : (Int32) -> Double,
  ratio : Double,
) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  let distance : Array[Double] = Array::make(n, 0.0)
  for _ in 0..<n {
    let mut changed : Bool = false
    for node in 0..<n {
      let nbrs = @moongraph.Topology::neighbors(graph, node)
      let eids = @moongraph.Topology::incident(graph, node)
      for at in 0..<eids.length() {
        let step = cost(eids[at]) - ratio * w(eids[at])
        if distance[node] + step < distance[nbrs[at]] - 1.0e-12 {
          distance[nbrs[at]] = distance[node] + step
          changed = true
        }
      }
    }
    if !changed {
      return false
    }
  }
  true
}
