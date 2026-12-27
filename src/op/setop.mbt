// Graphs combined, restricted and transformed.

///|
/// The graph that keeps every node and edge present in either input.
///
/// The node numbers are kept as they are, which is only meaningful for two graphs over the
/// same numbering; `disjoint_union` is the one to reach for otherwise.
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
///     [(1, 2)],
///     node=0,
///     edge=(),
///     directed=false,
///   )
///   let joined = @op.union(a, b)
///   assert_eq(joined.node_count(), 3)
///   assert_eq(joined.edge_count(), 2)
/// }
/// ```
pub fn union(
  a : @moongraph.Graph[Int32, Unit],
  b : @moongraph.Graph[Int32, Unit],
) -> @moongraph.Graph[Int32, Unit] {
  let out = copy_into(a, @moongraph.Graph::new(directed=a.directed()))
  for node in 0..<b.node_count() {
    if out.node_count() <= node {
      out.add_node(node) |> ignore
    }
  }
  add_edges_from(out, b)
  out
}

///|
/// The graph that keeps the edges both inputs have.
pub fn intersection(
  a : @moongraph.Graph[Int32, Unit],
  b : @moongraph.Graph[Int32, Unit],
) -> @moongraph.Graph[Int32, Unit] {
  let out : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=a.directed(),
  )
  let nodes = if a.node_count() < b.node_count() {
    a.node_count()
  } else {
    b.node_count()
  }
  for node in 0..<nodes {
    out.add_node(node) |> ignore
  }
  for edge in 0..<a.edge_count() {
    let (from, to) = a.endpoints(edge)
    if from < nodes &&
      to < nodes &&
      b.find_edge(from, to) is Some(_) &&
      out.find_edge(from, to) is None {
      out.add_edge(from, to, ()) |> ignore
    }
  }
  out
}

///|
/// The edges of the first graph that the second does not have.
pub fn difference(
  a : @moongraph.Graph[Int32, Unit],
  b : @moongraph.Graph[Int32, Unit],
) -> @moongraph.Graph[Int32, Unit] {
  let out : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=a.directed(),
  )
  for node in 0..<a.node_count() {
    out.add_node(node) |> ignore
  }
  for edge in 0..<a.edge_count() {
    let (from, to) = a.endpoints(edge)
    if b.find_edge(from, to) is None {
      out.add_edge(from, to, ()) |> ignore
    }
  }
  out
}

///|
/// The edges exactly one of the two graphs has.
pub fn symmetric_difference(
  a : @moongraph.Graph[Int32, Unit],
  b : @moongraph.Graph[Int32, Unit],
) -> @moongraph.Graph[Int32, Unit] {
  let out = difference(a, b)
  for node in 0..<b.node_count() {
    if out.node_count() <= node {
      out.add_node(node) |> ignore
    }
  }
  for edge in 0..<b.edge_count() {
    let (from, to) = b.endpoints(edge)
    if a.find_edge(from, to) is None && out.find_edge(from, to) is None {
      out.add_edge(from, to, ()) |> ignore
    }
  }
  out
}

///|
/// The two graphs side by side with the second one's numbers shifted up, so nothing
/// collides.
pub fn disjoint_union(
  a : @moongraph.Graph[Int32, Unit],
  b : @moongraph.Graph[Int32, Unit],
) -> @moongraph.Graph[Int32, Unit] {
  let out = copy_into(a, @moongraph.Graph::new(directed=a.directed()))
  let shift = a.node_count()
  for node in 0..<b.node_count() {
    out.add_node(node) |> ignore
  }
  for edge in 0..<b.edge_count() {
    let (from, to) = b.endpoints(edge)
    out.add_edge(from + shift, to + shift, ()) |> ignore
  }
  out
}

///|
/// The graph with the same nodes and the edges it does not have.
pub fn[G : @moongraph.Topology] complement(
  graph : G,
) -> @moongraph.Graph[Int32, Unit] {
  let n = @moongraph.Topology::node_count(graph)
  let out : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=@moongraph.Topology::directed(graph),
  )
  for node in 0..<n {
    out.add_node(node) |> ignore
  }
  for a in 0..<n {
    let start = if @moongraph.Topology::directed(graph) { 0 } else { a + 1 }
    for b in start..<n {
      if a != b && !@internal.adjacent(graph, a, b) {
        out.add_edge(a, b, ()) |> ignore
      }
    }
  }
  out
}

///|
/// The same edges with every direction turned around.
pub fn reverse(
  graph : @moongraph.Graph[Int32, Unit],
) -> @moongraph.Graph[Int32, Unit] {
  let out : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=graph.directed(),
  )
  for node in 0..<graph.node_count() {
    out.add_node(node) |> ignore
  }
  for edge in 0..<graph.edge_count() {
    let (from, to) = graph.endpoints(edge)
    out.add_edge(to, from, ()) |> ignore
  }
  out
}

///|
/// The part of the graph on the given nodes, with the numbers renumbered from 0 in the order
/// the nodes are listed.
pub fn subgraph(
  graph : @moongraph.Graph[Int32, Unit],
  nodes : Array[Int32],
) -> @moongraph.Graph[Int32, Unit] {
  let out : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=graph.directed(),
  )
  let location : Array[Int32] = Array::make(graph.node_count(), -1)
  for node in nodes {
    if node >= 0 && node < graph.node_count() && location[node] < 0 {
      location[node] = out.node_count()
      out.add_node(node) |> ignore
    }
  }
  for edge in 0..<graph.edge_count() {
    let (from, to) = graph.endpoints(edge)
    if from >= 0 &&
      to >= 0 &&
      from < graph.node_count() &&
      to < graph.node_count() &&
      location[from] >= 0 &&
      location[to] >= 0 {
      out.add_edge(location[from], location[to], ()) |> ignore
    }
  }
  out
}

///|
/// The part of the graph on the given edges, keeping the node numbers.
pub fn edge_subgraph(
  graph : @moongraph.Graph[Int32, Unit],
  edges : Array[Int32],
) -> @moongraph.Graph[Int32, Unit] {
  let out : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=graph.directed(),
  )
  for node in 0..<graph.node_count() {
    out.add_node(node) |> ignore
  }
  for edge in edges {
    if edge >= 0 && edge < graph.edge_count() {
      let (from, to) = graph.endpoints(edge)
      if out.find_edge(from, to) is None {
        out.add_edge(from, to, ()) |> ignore
      }
    }
  }
  out
}

///|
fn copy_into(
  source : @moongraph.Graph[Int32, Unit],
  target : @moongraph.Graph[Int32, Unit],
) -> @moongraph.Graph[Int32, Unit] {
  for node in 0..<source.node_count() {
    target.add_node(node) |> ignore
  }
  for edge in 0..<source.edge_count() {
    let (from, to) = source.endpoints(edge)
    target.add_edge(from, to, ()) |> ignore
  }
  target
}

///|
fn add_edges_from(
  target : @moongraph.Graph[Int32, Unit],
  source : @moongraph.Graph[Int32, Unit],
) -> Unit {
  for edge in 0..<source.edge_count() {
    let (from, to) = source.endpoints(edge)
    if target.find_edge(from, to) is None {
      target.add_edge(from, to, ()) |> ignore
    }
  }
}

///|
/// A copy of the graph: the same payloads, the same directions, the same edges.
fn[N, E] clone(graph : @moongraph.Graph[N, E]) -> @moongraph.Graph[N, E] {
  let out : @moongraph.Graph[N, E] = @moongraph.Graph::new(
    directed=graph.directed(),
  )
  for node in 0..<graph.node_count() {
    out.add_node(graph.node_data(node)) |> ignore
  }
  for edge in graph.edges() {
    let (from, to) = graph.endpoints(edge)
    out.add_edge(from, to, graph.edge_data(edge)) |> ignore
  }
  out
}
