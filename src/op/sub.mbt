///|
/// The graph with every node payload put through `f`, and the edges kept as they are.
///
/// This is alga's `nmap`: a graph whose nodes carry different data over the same shape. Node
/// numbers are untouched, so an edge that ran from `u` to `v` still does.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(directed=false)
///   g.add_node(7) |> ignore
///   g.add_node(9) |> ignore
///   g.add_edge(0, 1, ()) |> ignore
///   let named = @op.nmap(g, fn(node) { "n" + node.to_string() })
///   assert_eq(named.node_data(1), "n9")
///   assert_eq(named.edge_count(), 1)
/// }
/// ```
pub fn[N, E, M] nmap(
  graph : @moongraph.Graph[N, E],
  f : (N) -> M,
) -> @moongraph.Graph[M, E] {
  let out : @moongraph.Graph[M, E] = @moongraph.Graph::new(
    directed=graph.directed(),
  )
  for node in 0..<graph.node_count() {
    out.add_node(f(graph.node_data(node))) |> ignore
  }
  for edge in graph.edges() {
    let (from, to) = graph.endpoints(edge)
    out.add_edge(from, to, graph.edge_data(edge)) |> ignore
  }
  out
}

///|
/// The graph with every edge payload put through `f`, and the nodes kept as they are.
///
/// This is alga's `emap`. It is how a weight becomes a cost, or a label becomes a length,
/// without rebuilding the shape.
pub fn[N, E, F] emap(
  graph : @moongraph.Graph[N, E],
  f : (E) -> F,
) -> @moongraph.Graph[N, F] {
  let out : @moongraph.Graph[N, F] = @moongraph.Graph::new(
    directed=graph.directed(),
  )
  for node in 0..<graph.node_count() {
    out.add_node(graph.node_data(node)) |> ignore
  }
  for edge in graph.edges() {
    let (from, to) = graph.endpoints(edge)
    out.add_edge(from, to, f(graph.edge_data(edge))) |> ignore
  }
  out
}

///|
/// Both at once: alga's `gmap`, the node payloads through `node_f` and the edge payloads
/// through `edge_f`.
pub fn[N, E, M, F] gmap(
  graph : @moongraph.Graph[N, E],
  node_f : (N) -> M,
  edge_f : (E) -> F,
) -> @moongraph.Graph[M, F] {
  let out : @moongraph.Graph[M, F] = @moongraph.Graph::new(
    directed=graph.directed(),
  )
  for node in 0..<graph.node_count() {
    out.add_node(node_f(graph.node_data(node))) |> ignore
  }
  for edge in graph.edges() {
    let (from, to) = graph.endpoints(edge)
    out.add_edge(from, to, edge_f(graph.edge_data(edge))) |> ignore
  }
  out
}

///|
/// A copy of the graph with one node and every edge touching it taken out.
///
/// The nodes above it move down by one, exactly as `Graph::remove_node` moves them, so a
/// caller holding old node numbers has to adjust the ones past `node`. Removing a number the
/// graph does not have changes nothing.
pub fn[N, E] remove_vertex(
  graph : @moongraph.Graph[N, E],
  node : Int32,
) -> @moongraph.Graph[N, E] {
  let out = clone(graph)
  out.remove_node(node)
  out
}

///|
/// A copy of the graph with one edge between two nodes taken out: the first one found, which
/// in a simple graph is the only one. Asking for an edge the graph does not have changes
/// nothing.
///
/// This is alga's `removeEdge` and NetworkX's `remove_edge(u, v)`, by endpoints rather than by
/// edge number; `Graph::remove_edge` is the one that takes a number.
pub fn[N, E] remove_edge(
  graph : @moongraph.Graph[N, E],
  from : Int32,
  to : Int32,
) -> @moongraph.Graph[N, E] {
  let out = clone(graph)
  let found = out.find_edges(from, to)
  if found.length() > 0 {
    out.remove_edge(found[0])
  }
  out
}

///|
/// The two graphs side by side, with every node of the first joined to every node of the
/// second: alga's `connect`.
///
/// The first graph keeps its numbers and the second moves up by the first one's node count, so
/// this is `disjoint_union` plus the complete join between the two halves. The result has
/// `na + nb` nodes and `ea + eb + na · nb` edges.
///
/// ```mbt check
/// test {
///   let a : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1)],
///     node=0,
///     edge=(),
///     directed=false,
///   )
///   let b : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1)],
///     node=0,
///     edge=(),
///     directed=false,
///   )
///   let joined = @op.connect(a, b)
///   // Two nodes in each half, so four joining edges on top of the two kept.
///   assert_eq(joined.edge_count(), 6)
///   assert_eq(joined.node_count(), 4)
/// }
/// ```
pub fn connect(
  a : @moongraph.Graph[Int32, Unit],
  b : @moongraph.Graph[Int32, Unit],
) -> @moongraph.Graph[Int32, Unit] {
  let out = disjoint_union(a, b)
  let half = a.node_count()
  for left in 0..<half {
    for right in 0..<b.node_count() {
      out.add_edge(left, half + right, ()) |> ignore
    }
  }
  out
}

///|
/// The graph with an edge from every node to every node it can reach, itself included: the
/// reflexive transitive closure, alga's `closure`.
///
/// One breadth-first walk per node settles it, so the cost is `O(n · (n + m))`. On an
/// undirected graph it turns each connected piece into a complete graph with a loop on every
/// node; on a directed one it is the reachability relation as edges.
pub fn closure(
  graph : @moongraph.Graph[Int32, Unit],
) -> @moongraph.Graph[Int32, Unit] {
  let out = clone(graph)
  let n = graph.node_count()
  for start in 0..<n {
    let seen : Array[Bool] = Array::make(n, false)
    let queue : Array[Int32] = [start]
    seen[start] = true
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      for next in graph.neighbors(node) {
        if !seen[next] {
          seen[next] = true
          queue.push(next)
        }
      }
    }
    for to in 0..<n {
      if seen[to] && out.find_edge(start, to) is None {
        out.add_edge(start, to, ()) |> ignore
      }
    }
  }
  out
}

///|
/// Whether one graph sits inside another: every node number it uses exists in the larger
/// graph, and every edge it has is an edge there too, in the same direction when the larger
/// graph is directed.
///
/// This is alga's `isSubgraphOf`. It compares numbers with numbers, so it answers for two
/// graphs over the same numbering; a pair of parallel edges counts as one, since the
/// question is about shape rather than about multiplicity.
///
/// ```mbt check
/// test {
///   let small : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   let big : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2), (2, 0)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   assert_eq(@op.is_subgraph_of(small, big), true)
///   assert_eq(@op.is_subgraph_of(big, small), false)
/// }
/// ```
pub fn[G : @moongraph.Topology, H : @moongraph.Topology] is_subgraph_of(
  small : G,
  big : H,
) -> Bool {
  let inside = @moongraph.Topology::node_count(big)
  for node in 0..<@moongraph.Topology::node_count(small) {
    if node >= inside {
      return false
    }
  }
  let directed = @moongraph.Topology::directed(big)
  for node in 0..<@moongraph.Topology::node_count(small) {
    for eid in @moongraph.Topology::incident(small, node) {
      let (from, to) = @moongraph.Topology::endpoints(small, eid)
      if from >= inside || to >= inside {
        return false
      }
      if !has_arc(big, from, to) && (directed || !has_arc(big, to, from)) {
        return false
      }
    }
  }
  true
}

///|
/// Whether an arc joins two nodes, read out of the adjacency list.
fn[G : @moongraph.Topology] has_arc(
  graph : G,
  from : Int32,
  to : Int32,
) -> Bool {
  for nbr in @moongraph.Topology::neighbors(graph, from) {
    if nbr == to {
      return true
    }
  }
  false
}

///|
/// Replaces every node of a shape with a graph: the answer holds each piece side by side,
/// and wherever the shape had an edge, the two pieces are joined completely — every node of
/// one to every node of the other.
///
/// This is alga's `bind`, the operation that makes a graph a monad: a node is a piece, an
/// edge is a way of wiring two pieces together. It is how a graph of machines becomes the
/// graph of their networks, and how a coarse map becomes a fine one without losing the
/// coarse structure.
///
/// A node with no piece — an index past the end of `pieces` — becomes a single node of its
/// own, so a partial binding still names every piece of the shape. A self-loop in the shape
/// adds nothing: the piece is already joined to itself.
///
/// ```mbt check
/// test {
///   let shape : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1)],
///     node=0,
///     edge=(),
///     directed=false,
///   )
///   let pair : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1)],
///     node=0,
///     edge=(),
///     directed=false,
///   )
///   let single : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
///     directed=false,
///   )
///   single.add_node(0) |> ignore
///   // Two nodes wired to one: three nodes and the pair's own edge plus two joins.
///   let wired = @op.bind(shape, [pair, single])
///   assert_eq(wired.node_count(), 3)
///   assert_eq(wired.edge_count(), 3)
/// }
/// ```
pub fn bind(
  shape : @moongraph.Graph[Int32, Unit],
  pieces : Array[@moongraph.Graph[Int32, Unit]],
) -> @moongraph.Graph[Int32, Unit] {
  let n = shape.node_count()
  let start : Array[Int32] = Array::make(n, 0)
  let size : Array[Int32] = Array::make(n, 1)
  let mut total = 0
  for node in 0..<n {
    if node < pieces.length() {
      size[node] = pieces[node].node_count()
    }
    start[node] = total
    total = total + size[node]
  }
  let out : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=shape.directed(),
  )
  for _ in 0..<total {
    out.add_node(0) |> ignore
  }
  // Each piece, moved to where its node landed.
  for node in 0..<n {
    if node >= pieces.length() {
      continue
    }
    let piece = pieces[node]
    for eid in piece.edges() {
      let (from, to) = piece.endpoints(eid)
      out.add_edge(start[node] + from, start[node] + to, ()) |> ignore
    }
  }
  // The shape's edges become complete joins between the pieces they touch.
  for eid in shape.edges() {
    let (from, to) = shape.endpoints(eid)
    if from == to {
      continue
    }
    for left in 0..<size[from] {
      for right in 0..<size[to] {
        out.add_edge(start[from] + left, start[to] + right, ()) |> ignore
      }
    }
  }
  out
}

///|
/// The graph that one side of a bipartite graph sees: hand it a set of nodes, and every two
/// of them that share a neighbour become adjacent. This is how a graph of people and events
/// becomes a graph of people — co-stars, co-authors, co-purchases — and the shape it asks
/// about is the one the events were hiding.
///
/// The node numbers are kept, so a projected node is the same number it was; nodes outside
/// the side stay in the graph with no edges, which is what makes the projection comparable
/// with the original answers. Parallel edges are folded, since a pair that shares two events
/// is still one pair.
pub fn[G : @moongraph.Topology] bipartite_projection(
  graph : G,
  side : Array[Int32],
) -> @moongraph.Graph[Int32, Unit] {
  let n = @moongraph.Topology::node_count(graph)
  let out : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=@moongraph.Topology::directed(graph),
  )
  for node in 0..<n {
    out.add_node(node) |> ignore
  }
  let kept : Array[Bool] = Array::make(n, false)
  for node in side {
    if node >= 0 && node < n {
      kept[node] = true
    }
  }
  // Every node is a hub for the side it joins: the neighbours it has among the kept nodes
  // are all connected to each other. A hub that is itself kept contributes its own side,
  // which is what makes the call work from either side of a bipartite graph.
  for hub in 0..<n {
    let around : Array[Int32] = []
    for nbr in @internal.distinct_neighbors(graph, hub) {
      if kept[nbr] {
        around.push(nbr)
      }
    }
    for i in 0..<around.length() {
      for j in (i + 1)..<around.length() {
        if around[i] == around[j] {
          continue
        }
        if out.find_edge(around[i], around[j]) is Some(_) {
          continue
        }
        out.add_edge(around[i], around[j], ()) |> ignore
      }
    }
  }
  out
}
