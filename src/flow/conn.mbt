///|
/// The smallest number of edges whose removal disconnects the graph.
pub fn[G : @moongraph.Topology] edge_connectivity(
  graph : G,
  capacity? : (Int32) -> Double,
) -> Int32 {
  let cap = @internal.take_weight(capacity)
  let n = @moongraph.Topology::node_count(graph)
  if n <= 1 {
    return 0
  }
  let mut best = -1.0
  for node in 1..<n {
    let net = Network::build(graph, cap)
    let value = try {
      net.solve(0, node, Dinitz)
      net.value
    } catch {
      _ => 0.0
    }
    if best < 0.0 || value < best {
      best = value
    }
  }
  best.to_int()
}

///|
/// The smallest number of edges whose removal separates the two nodes.
pub fn[G : @moongraph.Topology] edge_connectivity_pair(
  graph : G,
  from : Int32,
  to : Int32,
) -> Int32 {
  let net = Network::build(graph, fn(_) { 1.0 })
  let value = try {
    net.solve(from, to, Dinitz)
    net.value
  } catch {
    _ => 0.0
  }
  value.to_int()
}

///|
/// The smallest number of nodes whose removal disconnects the graph, other than the
/// two that are being separated.
pub fn[G : @moongraph.Topology] node_connectivity(graph : G) -> Int32 {
  let n = @moongraph.Topology::node_count(graph)
  if n <= 1 {
    return 0
  }
  let mut best = -1
  for node in 1..<n {
    let value = node_connectivity_pair(graph, 0, node)
    if best < 0 || value < best {
      best = value
    }
  }
  best
}

///|
/// The smallest number of nodes other than the two ends whose removal separates them.
///
/// The graph is split in two per node, joined by one capacity, so that cutting a node
/// costs one and cutting an edge costs nothing to forbid.
pub fn[G : @moongraph.Topology] node_connectivity_pair(
  graph : G,
  from : Int32,
  to : Int32,
) -> Int32 {
  let n = @moongraph.Topology::node_count(graph)
  if from == to {
    return 0
  }
  let net = split_network(graph, from, to)
  let value = try {
    net.solve(from * 2, to * 2 + 1, Dinitz)
    net.value
  } catch {
    _ => 0.0
  }
  // A node cut is bounded by the smallest degree, because every route has to leave
  // one of the two ends; a graph whose only routes are direct has that as its answer.
  let mut ceiling = n
  for node in [from, to] {
    if @moongraph.Topology::neighbors(graph, node).length() < ceiling {
      ceiling = @moongraph.Topology::neighbors(graph, node).length()
    }
  }
  let answer = value.to_int()
  if answer > ceiling {
    ceiling
  } else {
    answer
  }
}

///|
/// The edges of one smallest cut anywhere in the graph.
pub fn[G : @moongraph.Topology] min_edge_cut(graph : G) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Int32] = []
  if n <= 1 {
    return out
  }
  let cut = min_cut_global(graph)
  for node in 0..<n {
    if cut.source_side[node] {
      let eids = @moongraph.Topology::incident(graph, node)
      for edge in eids {
        let (a, b) = @moongraph.Topology::endpoints(graph, edge)
        let other = if a == node { b } else { a }
        if other >= 0 &&
          other < n &&
          !cut.source_side[other] &&
          !out.contains(edge) {
          out.push(edge)
        }
      }
    }
  }
  out.sort()
  out
}

///|
/// The nodes of one smallest separating set.
pub fn[G : @moongraph.Topology] min_node_cut(graph : G) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Int32] = []
  if n <= 2 {
    return out
  }
  let mut best = -1
  let mut best_pair = (0, 0)
  for a in 0..<n {
    for b in (a + 1)..<n {
      let value = node_connectivity_pair(graph, a, b)
      if best < 0 || value < best {
        best = value
        best_pair = (a, b)
      }
    }
  }
  let net = split_network(graph, best_pair.0, best_pair.1)
  let _ = net.solve(best_pair.0 * 2, best_pair.1 * 2 + 1, Dinitz) catch {
    _ => ()
  }
  let side = net.source_side(best_pair.0 * 2)
  for node in 0..<n {
    if node == best_pair.0 || node == best_pair.1 {
      continue
    }
    // A node whose two halves fall on different sides was cut.
    if side[node * 2] && !side[node * 2 + 1] {
      out.push(node)
    }
  }
  ignore(net)
  out
}

///|
/// Routes between the two nodes that share no edge, as many as the edge connectivity
/// allows.
pub fn[G : @moongraph.Topology] edge_disjoint_paths(
  graph : G,
  from : Int32,
  to : Int32,
) -> Array[Array[Int32]] {
  let cap = fn(_) { 1.0 }
  let net = Network::build(graph, cap)
  let _ = net.solve(from, to, Dinitz) catch { _ => () }
  net.paths(graph, from, to)
}

///|
/// Routes between the two nodes that share no node but the ends.
pub fn[G : @moongraph.Topology] node_disjoint_paths(
  graph : G,
  from : Int32,
  to : Int32,
) -> Array[Array[Int32]] {
  let n = @moongraph.Topology::node_count(graph)
  let net = split_network(graph, from, to)
  let _ = net.solve(from * 2, to * 2 + 1, Dinitz) catch { _ => () }
  let split_paths = net.paths_split(from * 2, to * 2 + 1)
  let out : Array[Array[Int32]] = []
  for path in split_paths {
    let nodes : Array[Int32] = []
    for node in path {
      let original = node / 2
      if nodes.length() == 0 || nodes[nodes.length() - 1] != original {
        nodes.push(original)
      }
    }
    ignore(n)
    out.push(nodes)
  }
  out
}

///|
/// The pieces that stay joined after any `k - 1` edges are removed.
pub fn[G : @moongraph.Topology] k_edge_components(
  graph : G,
  k : Int32,
) -> Array[Array[Int32]] {
  let n = @moongraph.Topology::node_count(graph)
  let comp : Array[Int32] = Array::make(n, -1)
  let mut count = 0
  for start in 0..<n {
    if comp[start] >= 0 {
      continue
    }
    comp[start] = count
    let queue : Array[Int32] = [start]
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      for nbr in @moongraph.Topology::neighbors(graph, node) {
        if comp[nbr] < 0 && edge_connectivity_pair(graph, node, nbr) >= k {
          comp[nbr] = count
          queue.push(nbr)
        }
      }
    }
    count = count + 1
  }
  let out : Array[Array[Int32]] = Array::makei(count, fn(_) {
    ([] : Array[Int32])
  })
  for node in 0..<n {
    out[comp[node]].push(node)
  }
  out
}

///|
/// The pieces that stay joined after any `k - 1` nodes are removed.
pub fn[G : @moongraph.Topology] k_components(graph : G) -> Array[Array[Int32]] {
  let n = @moongraph.Topology::node_count(graph)
  let connectivity = node_connectivity(graph)
  if connectivity <= 1 {
    return [Array::makei(n, fn(i) { i })]
  }
  let comp : Array[Int32] = Array::make(n, -1)
  let mut count = 0
  for start in 0..<n {
    if comp[start] >= 0 {
      continue
    }
    comp[start] = count
    let queue : Array[Int32] = [start]
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      for nbr in @moongraph.Topology::neighbors(graph, node) {
        if comp[nbr] < 0 &&
          node_connectivity_pair(graph, node, nbr) >= connectivity {
          comp[nbr] = count
          queue.push(nbr)
        }
      }
    }
    count = count + 1
  }
  let out : Array[Array[Int32]] = Array::makei(count, fn(_) {
    ([] : Array[Int32])
  })
  for node in 0..<n {
    out[comp[node]].push(node)
  }
  out
}

///|
/// The graph split into two nodes per node, joined by a capacity of one, so that a
/// minimum cut through it names a set of nodes rather than a set of edges.
pub fn[G : @moongraph.Topology] split_network(
  graph : G,
  source : Int32,
  sink : Int32,
) -> Network {
  let n = @moongraph.Topology::node_count(graph)
  let arcs : Array[Array[Int32]] = Array::makei(n * 2, fn(_) {
    ([] : Array[Int32])
  })
  let to : Array[Int32] = []
  let cap : Array[Double] = []
  let edge : Array[Int32] = []
  let pair : Array[Int32] = []
  let link = fn(from : Int32, into : Int32, capacity : Double, tag : Int32) {
    let forward = to.length()
    let backward = forward + 1
    arcs[from].push(forward)
    arcs[into].push(backward)
    to.push(into)
    cap.push(capacity)
    edge.push(tag)
    pair.push(backward)
    to.push(from)
    cap.push(0.0)
    edge.push(tag)
    pair.push(forward)
  }
  for node in 0..<n {
    // The ends are never cut, so their halves are joined by an infinite capacity.
    let capacity = if node == source || node == sink { 1.0e18 } else { 1.0 }
    link(node * 2, node * 2 + 1, capacity, -1)
  }
  for node in 0..<n {
    let nbrs = @moongraph.Topology::neighbors(graph, node)
    let eids = @moongraph.Topology::incident(graph, node)
    for at in 0..<eids.length() {
      // An edge costs nothing to cut, so it gets an infinite capacity.
      link(node * 2 + 1, nbrs[at] * 2, 1.0e18, eids[at])
    }
  }
  { n: n * 2, arcs, to, cap, edge, pair, value: 0.0, }
}
