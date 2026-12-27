// Generators: the named graphs and the random families.

///|
/// The complete graph on `nodes` nodes: every pair joined.
///
/// ```mbt check
/// test {
///   let g = @gen.complete(3, directed=false)
///   assert_eq(g.edge_count(), 3)
/// }
/// ```
pub fn complete(
  nodes : Int32,
  directed~ : Bool = false,
) -> @moongraph.Graph[Int32, Unit] {
  let graph : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(directed~)
  for node in 0..<nodes {
    graph.add_node(node) |> ignore
  }
  for a in 0..<nodes {
    for b in (a + 1)..<nodes {
      graph.add_edge(a, b, ()) |> ignore
    }
  }
  graph
}

///|
/// A path through every node, in number order.
pub fn path(
  nodes : Int32,
  directed~ : Bool = false,
) -> @moongraph.Graph[Int32, Unit] {
  let graph : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(directed~)
  for node in 0..<nodes {
    graph.add_node(node) |> ignore
  }
  for node in 1..<nodes {
    graph.add_edge(node - 1, node, ()) |> ignore
  }
  graph
}

///|
/// A single cycle through every node.
pub fn cycle(nodes : Int32) -> @moongraph.Graph[Int32, Unit] {
  let graph = path(nodes, directed=false)
  if nodes > 2 {
    graph.add_edge(nodes - 1, 0, ()) |> ignore
  }
  graph
}

///|
/// One node joined to all the others, which are joined to nothing else.
pub fn star(nodes : Int32) -> @moongraph.Graph[Int32, Unit] {
  let graph : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=false,
  )
  for node in 0..<nodes {
    graph.add_node(node) |> ignore
  }
  for node in 1..<nodes {
    graph.add_edge(0, node, ()) |> ignore
  }
  graph
}

///|
/// A grid of `rows` by `columns` nodes, each joined to the ones beside it.
pub fn grid(rows : Int32, columns : Int32) -> @moongraph.Graph[Int32, Unit] {
  let graph : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=false,
  )
  for node in 0..<(rows * columns) {
    graph.add_node(node) |> ignore
  }
  for row in 0..<rows {
    for column in 0..<columns {
      let node = row * columns + column
      if column + 1 < columns {
        graph.add_edge(node, node + 1, ()) |> ignore
      }
      if row + 1 < rows {
        graph.add_edge(node, node + columns, ()) |> ignore
      }
    }
  }
  graph
}

///|
/// A cycle with a hub in the middle joined to every node of it.
pub fn wheel(nodes : Int32) -> @moongraph.Graph[Int32, Unit] {
  let graph = cycle(nodes)
  graph.add_node(nodes) |> ignore
  for node in 0..<nodes {
    graph.add_edge(nodes, node, ()) |> ignore
  }
  graph
}

///|
/// Two paths with rungs between them: a ladder.
pub fn ladder(nodes : Int32) -> @moongraph.Graph[Int32, Unit] {
  let graph = path(nodes * 2, directed=false)
  for node in 0..<nodes {
    graph.add_edge(node, node + nodes, ()) |> ignore
  }
  graph
}

///|
/// Two complete graphs joined by one edge: the graph a minimum cut is worst on.
pub fn barbell(nodes : Int32) -> @moongraph.Graph[Int32, Unit] {
  let graph = complete(nodes, directed=false)
  for node in 0..<nodes {
    graph.add_node(node + nodes) |> ignore
  }
  for a in nodes..<(nodes * 2) {
    for b in (a + 1)..<(nodes * 2) {
      graph.add_edge(a, b, ()) |> ignore
    }
  }
  graph.add_edge(0, nodes, ()) |> ignore
  graph
}

///|
/// The Petersen graph: three nodes joined to three, with the matching inside each.
pub fn petersen() -> @moongraph.Graph[Int32, Unit] {
  let graph : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=false,
  )
  for node in 0..<10 {
    graph.add_node(node) |> ignore
  }
  for node in 0..<5 {
    graph.add_edge(node, (node + 1) % 5, ()) |> ignore
    graph.add_edge(node, node + 5, ()) |> ignore
    graph.add_edge(node + 5, (node + 2) % 5 + 5, ()) |> ignore
  }
  graph
}
