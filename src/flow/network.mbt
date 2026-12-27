// Maximum flow, minimum cut, and the connectivity numbers that are flow in disguise.

///|
/// A residual network over a graph: two arcs per edge, capacities that fall as flow
/// is sent, and the reverse arc that gives it back.
pub struct Network {
  n : Int32
  arcs : Array[Array[Int32]]
  to : Array[Int32]
  cap : Array[Double]
  edge : Array[Int32]
  pair : Array[Int32]
  mut value : Double
}

///|
pub fn[G : @moongraph.Topology] Network::build(
  graph : G,
  capacity : (Int32) -> Double,
) -> Network {
  let n = @moongraph.Topology::node_count(graph)
  let arcs : Array[Array[Int32]] = Array::makei(n, fn(_) { ([] : Array[Int32]) })
  let to : Array[Int32] = []
  let cap : Array[Double] = []
  let edge : Array[Int32] = []
  let pair : Array[Int32] = []
  for node in 0..<n {
    let nbrs = @moongraph.Topology::neighbors(graph, node)
    let eids = @moongraph.Topology::incident(graph, node)
    for at in 0..<eids.length() {
      let forward = to.length()
      let backward = forward + 1
      if nbrs[at] < 0 || nbrs[at] >= n {
        continue
      }
      arcs[node].push(forward)
      arcs[nbrs[at]].push(backward)
      to.push(nbrs[at])
      cap.push(capacity(eids[at]))
      edge.push(eids[at])
      pair.push(backward)
      to.push(node)
      cap.push(0.0)
      edge.push(eids[at])
      pair.push(forward)
    }
  }
  { n, arcs, to, cap, edge, pair, value: 0.0, }
}

///|
/// The capacity still free on the forward arc of an edge.
pub fn Network::residual_forward(self : Network, edge : Int32) -> Double {
  let mut total = 0.0
  for node in 0..<self.n {
    for arc in self.arcs[node] {
      if self.edge[arc] == edge && self.pair[arc] > arc {
        total = total + self.cap[arc]
      }
    }
  }
  total
}

///|
/// Whether any residual arc leaves the given set of nodes, which is what rules a node
/// set out as a cut of least capacity.
///
/// The arcs are read directly rather than through the original edges: an undirected
/// edge is two arcs, and its reverse arc still holds capacity after the one that
/// carries flow is used up.
fn Network::leaks(self : Network, side : Array[Bool]) -> Bool {
  for node in 0..<self.n {
    if !side[node] {
      continue
    }
    for arc in self.arcs[node] {
      if self.cap[arc] > 0.0 && !side[self.to[arc]] {
        return true
      }
    }
  }
  false
}

///|
/// The nodes the source can still reach, which is the source side of the cut.
pub fn Network::source_side(self : Network, source : Int32) -> Array[Bool] {
  self.reachable(source)
}

///|
pub fn Network::reachable(self : Network, source : Int32) -> Array[Bool] {
  let seen : Array[Bool] = Array::make(self.n, false)
  let queue : Array[Int32] = [source]
  seen[source] = true
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    for arc in self.arcs[node] {
      let nbr = self.to[arc]
      if !seen[nbr] && self.cap[arc] > 0.0 {
        seen[nbr] = true
        queue.push(nbr)
      }
    }
  }
  seen
}

///|
/// The flow per original edge, after a solve.
pub fn[G : @moongraph.Topology] Network::report(
  self : Network,
  graph : G,
) -> @moongraph.Flow {
  let out : Array[Double] = Array::make(
    @moongraph.Topology::edge_count(graph),
    0.0,
  )
  // The flow on an edge is what has been pushed back along its reverse arc.
  for node in 0..<self.n {
    for arc in self.arcs[node] {
      let reverse = self.pair[arc]
      if reverse > arc && self.edge[arc] >= 0 && self.edge[arc] < out.length() {
        let pushed = self.cap[reverse]
        if pushed > 0.0 {
          out[self.edge[arc]] = pushed
        }
      }
    }
  }
  { value: self.value, flow: out, }
}

///|
/// The routes the flow takes: one at a time, each found in the graph of arcs that still
/// carry flow and then removed from it, so the next search looks for a different route.
pub fn[G] Network::paths(
  self : Network,
  graph : G,
  from : Int32,
  to : Int32,
) -> Array[Array[Int32]] {
  ignore(graph)
  // How much flow still has to be accounted for on each arc.
  let left : Array[Double] = Array::make(self.to.length(), 0.0)
  for node in 0..<self.n {
    for arc in self.arcs[node] {
      if self.pair[arc] > arc {
        left[arc] = self.cap[self.pair[arc]]
      }
    }
  }
  let out : Array[Array[Int32]] = []
  let mut rounds = 0
  while rounds <= self.n {
    rounds = rounds + 1
    let previous : Array[Int32] = Array::make(self.n, -1)
    let seen : Array[Bool] = Array::make(self.n, false)
    let queue : Array[Int32] = [from]
    seen[from] = true
    let mut head = 0
    while head < queue.length() && !seen[to] {
      let node = queue[head]
      head = head + 1
      for arc in self.arcs[node] {
        if left[arc] > 0.0 && !seen[self.to[arc]] {
          seen[self.to[arc]] = true
          previous[self.to[arc]] = arc
          queue.push(self.to[arc])
        }
      }
    }
    if !seen[to] {
      break
    }
    let route : Array[Int32] = [to]
    let mut at = to
    let mut amount = @double.infinity
    while at != from && previous[at] >= 0 {
      let arc = previous[at]
      if left[arc] < amount {
        amount = left[arc]
      }
      at = self.to[self.pair[arc]]
      route.push(at)
    }
    route.rev_in_place()
    at = to
    while at != from && previous[at] >= 0 {
      let arc = previous[at]
      left[arc] = left[arc] - amount
      at = self.to[self.pair[arc]]
    }
    out.push(route)
  }
  out
}

///|
/// The same, over a network whose nodes are half-nodes.
pub fn Network::paths_split(
  self : Network,
  from : Int32,
  to : Int32,
) -> Array[Array[Int32]] {
  let stub : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new()
  self.paths(stub, from, to)
}

///|
/// Sends as much as it can from `source` to `sink` along routes of least weight, and
/// answers how much moved.
pub fn Network::shift(
  self : Network,
  source : Int32,
  sink : Int32,
  cost : (Int32) -> Double,
) -> Double {
  let n = self.n
  let distance : Array[Double] = Array::make(n, @double.infinity)
  let previous : Array[Int32] = Array::make(n, -1)
  distance[source] = 0.0
  // Bellman-Ford over the residual arcs: reverse arcs carry negative weights, so a
  // heap is not enough.
  for _ in 0..<n {
    let mut changed = false
    for node in 0..<n {
      if distance[node] == @double.infinity {
        continue
      }
      for arc in self.arcs[node] {
        if self.cap[arc] <= 0.0 {
          continue
        }
        let step = if self.pair[arc] > arc {
          cost(self.edge[arc])
        } else {
          -cost(self.edge[arc])
        }
        let next = distance[node] + step
        if next < distance[self.to[arc]] - 1.0e-12 {
          distance[self.to[arc]] = next
          previous[self.to[arc]] = arc
          changed = true
        }
      }
    }
    if !changed {
      break
    }
  }
  if previous[sink] < 0 {
    return 0.0
  }
  let mut amount = @double.infinity
  let mut at = sink
  while at != source && previous[at] >= 0 {
    let arc = previous[at]
    if self.cap[arc] < amount {
      amount = self.cap[arc]
    }
    at = self.to[self.pair[arc]]
  }
  if amount == @double.infinity {
    return 0.0
  }
  at = sink
  while at != source && previous[at] >= 0 {
    let arc = previous[at]
    self.cap[arc] = self.cap[arc] - amount
    self.cap[self.pair[arc]] = self.cap[self.pair[arc]] + amount
    at = self.to[self.pair[arc]]
  }
  self.value = self.value + amount
  amount
}

///|
/// Runs one solver to completion.
pub fn Network::solve(
  self : Network,
  source : Int32,
  sink : Int32,
  kind : FlowMethod,
) -> Unit raise @moongraph.Refused {
  if source < 0 || source >= self.n || sink < 0 || sink >= self.n {
    raise @moongraph.Refused::OutOfRange(node=source)
  }
  if source == sink {
    return
  }
  match kind {
    Dinitz => self.dinitz(source, sink)
    PushRelabel => self.push_relabel(source, sink)
    EdmondsKarp => self.edmonds_karp(source, sink)
    BoykovKolmogorov => self.boykov_kolmogorov(source, sink)
    FordFulkerson => self.ford_fulkerson(source, sink)
    Isap => self.isap(source, sink)
    Hlpp => self.hlpp(source, sink)
    ShortestAugmenting => {
      // One route at a time along the cheapest residual route, until none is left.
      let mut rounds = 0
      while rounds <= self.n * self.n {
        rounds = rounds + 1
        if self.shift(source, sink, fn(_) { 1.0 }) <= 0.0 {
          break
        }
      }
    }
  }
}

///|
/// Dinitz: build a level graph by breadth-first search, then push a blocking flow
/// through it, and repeat while the sink is still reachable.
pub fn Network::dinitz(self : Network, source : Int32, sink : Int32) -> Unit {
  let n = self.n
  let level : Array[Int32] = Array::make(n, -1)
  while true {
    for node in 0..<n {
      level[node] = -1
    }
    level[source] = 0
    let queue : Array[Int32] = [source]
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      for arc in self.arcs[node] {
        if self.cap[arc] > 0.0 && level[self.to[arc]] < 0 {
          level[self.to[arc]] = level[node] + 1
          queue.push(self.to[arc])
        }
      }
    }
    if level[sink] < 0 {
      break
    }
    let cursor : Array[Int32] = Array::make(n, 0)
    while true {
      let pushed = self.push_along(
        source, sink, @double.infinity, level, cursor,
      )
      if pushed <= 0.0 {
        break
      }
      self.value = self.value + pushed
    }
  }
}

///|
/// Pushes what it can along one route of the level graph, resuming from the cursor so
/// an arc that is full is never looked at twice in one phase.
pub fn Network::push_along(
  self : Network,
  node : Int32,
  sink : Int32,
  limit : Double,
  level : Array[Int32],
  cursor : Array[Int32],
) -> Double {
  if node == sink {
    return limit
  }
  while cursor[node] < self.arcs[node].length() {
    let arc = self.arcs[node][cursor[node]]
    let nbr = self.to[arc]
    if self.cap[arc] > 0.0 && level[nbr] == level[node] + 1 {
      let room = if self.cap[arc] < limit { self.cap[arc] } else { limit }
      let pushed = self.push_along(nbr, sink, room, level, cursor)
      if pushed > 0.0 {
        self.cap[arc] = self.cap[arc] - pushed
        self.cap[self.pair[arc]] = self.cap[self.pair[arc]] + pushed
        return pushed
      }
    }
    cursor[node] = cursor[node] + 1
  }
  0.0
}
