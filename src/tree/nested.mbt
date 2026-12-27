///|
/// A rooted tree without node numbers: the shape a caller wants when comparing two
/// trees.
pub(all) enum Nested {
  /// A node with no children.
  Leaf(node~ : Int32)
  /// A node and its children, in ascending node order.
  Branch(children~ : Array[Nested])
}

///|
/// The nested form of the tree rooted at `root`.
pub fn[G : @moongraph.Topology] to_nested(
  graph : G,
  root : Int32,
) -> Nested raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if root < 0 || root >= n {
    raise @moongraph.Refused::OutOfRange(node=root)
  }
  nested_from(graph, root, -1)
}

///|
fn[G : @moongraph.Topology] nested_from(
  graph : G,
  node : Int32,
  parent : Int32,
) -> Nested {
  let children : Array[Nested] = []
  for nbr in @internal.distinct_neighbors(graph, node) {
    if nbr != parent {
      children.push(nested_from(graph, nbr, node))
    }
  }
  if children.length() == 0 {
    Leaf(node~)
  } else {
    Branch(children~)
  }
}

///|
/// The tree a nested shape describes, and the number it gives its root.
pub fn from_nested(nested : Nested) -> (@moongraph.Graph[Int32, Unit], Int32) {
  let graph : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=false,
  )
  let counter = [0]
  let root = plant(graph, nested, counter)
  (graph, root)
}

///|
fn plant(
  graph : @moongraph.Graph[Int32, Unit],
  nested : Nested,
  counter : Array[Int32],
) -> Int32 {
  let node = counter[0]
  counter[0] = node + 1
  graph.add_node(node) |> ignore
  match nested {
    Leaf(_) => ()
    Branch(children~) =>
      for child in children {
        let below = plant(graph, child, counter)
        graph.add_edge(node, below, ()) |> ignore
      }
  }
  node
}
