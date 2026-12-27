// The predicates and decompositions that answer "what shape is this".

///|
/// A two-colouring of the graph, or `None` when an odd cycle makes one impossible.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   assert_eq(@struct.bipartition(g), Some([0, 1, 0]))
/// }
/// ```
pub fn[G : @moongraph.Topology] bipartition(graph : G) -> Array[Int32]? {
  let n = @moongraph.Topology::node_count(graph)
  let colour : Array[Int32] = Array::make(n, -1)
  for start in 0..<n {
    if colour[start] >= 0 {
      continue
    }
    colour[start] = 0
    let queue : Array[Int32] = [start]
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      for nbr in @moongraph.Topology::neighbors(graph, node) {
        if nbr == node {
          return None
        }
        if colour[nbr] < 0 {
          colour[nbr] = 1 - colour[node]
          queue.push(nbr)
        } else if colour[nbr] == colour[node] {
          return None
        }
      }
    }
  }
  Some(colour)
}

///|
/// Whether the graph has two colours.
pub fn[G : @moongraph.Topology] is_bipartite(graph : G) -> Bool {
  bipartition(graph) is Some(_)
}

///|
/// Whether the graph is connected and has one edge fewer than nodes.
pub fn[G : @moongraph.Topology] is_tree(graph : G) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  let m = @moongraph.Topology::edge_count(graph)
  if n == 0 || m != n - 1 {
    false
  } else {
    connected(graph)
  }
}

///|
/// Whether every component is a tree.
pub fn[G : @moongraph.Topology] is_forest(graph : G) -> Bool {
  !has_cycle(graph)
}

///|
/// Whether the directed graph is a tree with every edge pointing away from its root.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] is_arborescence(
  graph : G,
) -> Bool {
  if !@moongraph.Topology::directed(graph) || !is_tree(graph) {
    return false
  }
  let n = @moongraph.Topology::node_count(graph)
  let mut roots = 0
  for node in 0..<n {
    let incoming = @moongraph.Inbound::in_incident(graph, node).length()
    if incoming == 0 {
      roots = roots + 1
    } else if incoming > 1 {
      return false
    }
  }
  roots == 1
}

///|
/// Whether every node has at most one edge entering it.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] is_branching(
  graph : G,
) -> Bool {
  for node in 0..<@moongraph.Topology::node_count(graph) {
    if @moongraph.Inbound::in_incident(graph, node).length() > 1 {
      return false
    }
  }
  true
}

///|
/// Whether the graph is connected when direction is ignored.
fn[G : @moongraph.Topology] connected(graph : G) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    return true
  }
  let seen : Array[Bool] = Array::make(n, false)
  let queue : Array[Int32] = [0]
  seen[0] = true
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if !seen[nbr] {
        seen[nbr] = true
        queue.push(nbr)
      }
    }
  }
  queue.length() == n
}

///|
/// Whether any component has more edges than a tree would.
fn[G : @moongraph.Topology] has_cycle(graph : G) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  let parts = @internal.disjoint_new(n)
  let counted : Array[Bool] = Array::make(
    @moongraph.Topology::edge_count(graph),
    false,
  )
  for node in 0..<n {
    let nbrs = @moongraph.Topology::neighbors(graph, node)
    let eids = @moongraph.Topology::incident(graph, node)
    for at in 0..<eids.length() {
      let edge = eids[at]
      let other = nbrs[at]
      if other == node {
        return true
      }
      // An undirected edge is reported from both ends; counting it once is enough.
      if edge >= 0 && edge < counted.length() {
        if counted[edge] {
          continue
        }
        counted[edge] = true
      }
      if !parts.union(node, other) {
        return true
      }
    }
  }
  false
}

///|
/// Whether the graph can be drawn in the plane without crossed edges.
///
/// This is the left-right test: one depth first search, then a walk over the return
/// edges that decides whether they fit on the two sides of the search tree. It is
/// exact, so a graph that has a subdivided `K5` or `K3,3` in it is refused however
/// that shape is hidden, and a graph that has neither is accepted. A self-loop and a
/// parallel edge change nothing: planarity is a property of the underlying simple
/// graph.
///
/// ```mbt check
/// test {
///   let pentagon : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2), (2, 3), (3, 4), (4, 0)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   assert_true(@struct.is_planar(pentagon))
///   let complete : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [
///       (0, 1),
///       (0, 2),
///       (0, 3),
///       (0, 4),
///       (1, 2),
///       (1, 3),
///       (1, 4),
///       (2, 3),
///       (2, 4),
///       (3, 4),
///     ],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   assert_false(@struct.is_planar(complete))
/// }
/// ```
pub fn[G : @moongraph.Topology] is_planar(graph : G) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  if n < 3 {
    return true
  }
  // The test wants a simple graph: one entry per pair of nodes, no loops. Which
  // direction the edge was given in makes no difference to a drawing in the plane.
  let pairs : Array[(Int32, Int32)] = []
  for edge in 0..<@moongraph.Topology::edge_count(graph) {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a < 0 || b < 0 || a >= n || b >= n || a == b {
      continue
    }
    if a < b {
      pairs.push((a, b))
    } else {
      pairs.push((b, a))
    }
  }
  pairs.sort_by(fn(x, y) { if x.0 != y.0 { x.0 - y.0 } else { x.1 - y.1 } })
  let distinct : Array[(Int32, Int32)] = []
  for pair in pairs {
    if distinct.length() == 0 || distinct[distinct.length() - 1] != pair {
      distinct.push(pair)
    }
  }
  let m = distinct.length()
  // Euler's bound: a simple planar graph on three or more nodes has at most 3n - 6
  // edges. It is only a filter — the test below is what answers.
  if m > 3 * n - 6 {
    return false
  }
  let adjacency : Array[Array[(Int32, Int32)]] = Array::makei(n, fn(_) {
    ([] : Array[(Int32, Int32)])
  })
  for id in 0..<m {
    let (a, b) = distinct[id]
    adjacency[a].push((b, id))
    adjacency[b].push((a, id))
  }
  for node in 0..<n {
    adjacency[node].sort_by(fn(x, y) { x.0 - y.0 })
  }
  planar_with(adjacency, m)
}
