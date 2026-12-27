// Spanning trees and the structure of trees.

///|
/// How a spanning tree is grown.
pub(all) enum SpanningMethod {
  /// Cheapest edge first, joining pieces. The default: it needs no node index.
  Kruskal
  /// Grow one piece outward from a node, taking the cheapest edge that leaves it.
  Prim
  /// Repeatedly add the cheapest edge out of every piece at once.
  Boruvka
}

///|
/// A minimum spanning tree.
///
/// Refuses `Disconnected`: a forest is not a spanning tree. A caller that wants the
/// forest asks for `components` first and runs this per component.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Double] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2), (0, 2)],
///     node=(),
///     edge=1.0,
///     directed=false,
///   )
///   g.set_edge_data(2, 5.0)
///   let tree = @tree.minimum_spanning(g, weight=g.weights(fn(w) { w }))
///   assert_eq(tree.edges, [0, 1])
///   assert_eq(tree.weight, 2.0)
/// }
/// ```
pub fn[G : @moongraph.Topology] minimum_spanning(
  graph : G,
  weight? : (Int32) -> Double,
  kind~ : SpanningMethod = Kruskal,
) -> @moongraph.Spanning raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  match kind {
    Kruskal => kruskal(graph, w, true)
    Prim => prim(graph, w)
    Boruvka => boruvka(graph, w)
  }
}

///|
/// A maximum spanning tree, by the same walk with the comparison turned around.
pub fn[G : @moongraph.Topology] maximum_spanning(
  graph : G,
  weight? : (Int32) -> Double,
) -> @moongraph.Spanning raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  kruskal(graph, w, false)
}

///|
/// The edges sorted by weight, then by edge number, so the walk is reproducible.
fn[G : @moongraph.Topology] ordered_edges(
  graph : G,
  w : (Int32) -> Double,
  ascending : Bool,
) -> Array[Int32] {
  let out : Array[Int32] = []
  for node in 0..<@moongraph.Topology::node_count(graph) {
    for edge in @moongraph.Topology::incident(graph, node) {
      if !out.contains(edge) {
        out.push(edge)
      }
    }
  }
  out.sort_by(fn(a, b) {
    let wa = w(a)
    let wb = w(b)
    if wa < wb {
      if ascending {
        -1
      } else {
        1
      }
    } else if wa > wb {
      if ascending {
        1
      } else {
        -1
      }
    } else {
      a - b
    }
  })
  out
}

///|
fn[G : @moongraph.Topology] kruskal(
  graph : G,
  w : (Int32) -> Double,
  ascending : Bool,
) -> @moongraph.Spanning raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  let parts = @internal.disjoint_new(n)
  let chosen : Array[Int32] = []
  let mut total = 0.0
  for edge in ordered_edges(graph, w, ascending) {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a < 0 || b < 0 || a >= n || b >= n {
      continue
    }
    if parts.union(a, b) {
      chosen.push(edge)
      total = total + w(edge)
    }
  }
  if n > 1 && chosen.length() != n - 1 {
    raise @moongraph.Refused::Disconnected(from=0, to=0)
  }
  { edges: chosen, weight: total, }
}

///|
fn[G : @moongraph.Topology] prim(
  graph : G,
  w : (Int32) -> Double,
) -> @moongraph.Spanning raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  let chosen : Array[Int32] = []
  let mut total = 0.0
  if n == 0 {
    return { edges: chosen, weight: total, }
  }
  let seen : Array[Bool] = Array::make(n, false)
  let heap = @moonstl.PairingHeap::new_by(cmp=@internal.entry_cmp)
  seen[0] = true
  for edge in @moongraph.Topology::incident(graph, 0) {
    heap.insert((w(edge), edge)) |> ignore
  }
  while heap.pop() is Some((cost, edge)) {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    let next = if seen[a] && !seen[b] {
      b
    } else if seen[b] && !seen[a] {
      a
    } else {
      -1
    }
    if next >= 0 {
      seen[next] = true
      chosen.push(edge)
      total = total + cost
      for out_edge in @moongraph.Topology::incident(graph, next) {
        heap.insert((w(out_edge), out_edge)) |> ignore
      }
    }
  }
  if chosen.length() != n - 1 {
    raise @moongraph.Refused::Disconnected(from=0, to=0)
  }
  { edges: chosen, weight: total, }
}

///|
fn[G : @moongraph.Topology] boruvka(
  graph : G,
  w : (Int32) -> Double,
) -> @moongraph.Spanning raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  let parts = @internal.disjoint_new(n)
  let chosen : Array[Int32] = []
  let mut total = 0.0
  let mut growing = true
  while growing && chosen.length() < n - 1 {
    growing = false
    let cheapest : Array[Int32] = Array::make(n, -1)
    for edge in ordered_edges(graph, w, true) {
      let (a, b) = @moongraph.Topology::endpoints(graph, edge)
      if a < 0 || b < 0 || a >= n || b >= n {
        continue
      }
      let root_a = parts.find(a)
      let root_b = parts.find(b)
      if root_a == root_b {
        continue
      }
      if cheapest[root_a] < 0 {
        cheapest[root_a] = edge
      }
      if cheapest[root_b] < 0 {
        cheapest[root_b] = edge
      }
    }
    for root in 0..<n {
      let edge = cheapest[root]
      if edge >= 0 {
        let (a, b) = @moongraph.Topology::endpoints(graph, edge)
        if parts.union(a, b) {
          chosen.push(edge)
          total = total + w(edge)
          growing = true
        }
      }
    }
  }
  if n > 1 && chosen.length() != n - 1 {
    raise @moongraph.Refused::Disconnected(from=0, to=0)
  }
  chosen.sort()
  { edges: chosen, weight: total, }
}

///|
/// One level of the exchange walk: the forest as it stands at that level, the edge it
/// arrived by, and how much of the edge list it has already tried.
priv struct TreeFrame {
  parts : @moonstl.DisjointSet
  mut at : Int32
  edge : Int32
}
