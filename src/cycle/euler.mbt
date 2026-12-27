///|
/// Whether every edge lies on one closed walk: every node is joined to the rest, and
/// every node either has even degree, or — in a directed graph — has as many edges
/// leaving it as entering it.
///
/// The two readings are the two ways an edge can be walked out and back. In an
/// undirected graph a walk through a node uses two of its edges, so all degrees are
/// even; in a directed one it uses one in and one out, so the two counts balance. A
/// directed graph read by degree parity answers yes for shapes that have no closed walk
/// at all, which is why the directed reading counts heads rather than ends.
///
/// A node no edge touches is a piece of its own, so a graph that has one is not
/// Eulerian: the walk would have to visit it, and it has nothing to walk.
pub fn[G : @moongraph.Topology] is_eulerian(graph : G) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  if @moongraph.Topology::directed(graph) {
    let (outs, ins) = directed_degrees(graph)
    for node in 0..<n {
      if outs[node] != ins[node] {
        return false
      }
    }
  } else {
    for node in 0..<n {
      if degree(graph, node) % 2 != 0 {
        return false
      }
    }
  }
  count_components(graph) <= 1
}

///|
/// How many edges leave and enter each node, from one pass over the edges. An arc that
/// is a self loop counts once on each side, which is what a walk through it uses.
fn[G : @moongraph.Topology] directed_degrees(
  graph : G,
) -> (Array[Int32], Array[Int32]) {
  let n = @moongraph.Topology::node_count(graph)
  let outs : Array[Int32] = Array::makei(n, fn(node) {
    @moongraph.Topology::incident(graph, node).length()
  })
  let ins : Array[Int32] = Array::make(n, 0)
  for edge in 0..<@moongraph.Topology::edge_count(graph) {
    let (_, head) = @moongraph.Topology::endpoints(graph, edge)
    if head >= 0 && head < n {
      ins[head] = ins[head] + 1
    }
  }
  (outs, ins)
}

///|
/// The degree of a node, counting an undirected self-loop twice.
fn[G : @moongraph.Topology] degree(graph : G, node : Int32) -> Int32 {
  let mut total = @moongraph.Topology::incident(graph, node).length()
  if !@moongraph.Topology::directed(graph) {
    for edge in @moongraph.Topology::incident(graph, node) {
      let (a, b) = @moongraph.Topology::endpoints(graph, edge)
      if a == b {
        total = total + 1
      }
    }
  }
  total
}

///|
/// Whether every edge can be walked in one trail that is not closed: in an undirected
/// graph exactly two nodes have odd degree and they are the ends, and in a directed one
/// exactly two nodes have their in and out counts one apart, the start leaving one more
/// than it takes and the end taking one more than it leaves.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] has_eulerian_path(
  graph : G,
) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  if @moongraph.Topology::edge_count(graph) == 0 {
    return n <= 1
  }
  if count_components(graph) > 1 {
    return false
  }
  if @moongraph.Topology::directed(graph) {
    let mut starts = 0
    let mut ends = 0
    for node in 0..<n {
      let out_degree = @moongraph.Topology::incident(graph, node).length()
      let in_degree = @moongraph.Inbound::in_incident(graph, node).length()
      if out_degree == in_degree + 1 {
        starts = starts + 1
      } else if in_degree == out_degree + 1 {
        ends = ends + 1
      } else if in_degree != out_degree {
        return false
      }
    }
    starts == 1 && ends == 1
  } else {
    let mut odd = 0
    for node in 0..<n {
      if degree(graph, node) % 2 != 0 {
        odd = odd + 1
      }
    }
    odd == 2
  }
}

///|
/// A closed walk that uses every edge exactly once, as edge numbers.
///
/// Refuses `NotA` when the graph is not Eulerian: the walk exists or it does not,
/// and half a walk is not a useful answer.
pub fn[G : @moongraph.Topology] eulerian_circuit(
  graph : G,
) -> Array[Int32] raise @moongraph.Refused {
  if !is_eulerian(graph) {
    raise @moongraph.Refused::NotA(
      kind="Eulerian",
      what="the degrees leave no way back",
    )
  }
  let n = @moongraph.Topology::node_count(graph)
  let mut start = 0
  for node in 0..<n {
    if @moongraph.Topology::incident(graph, node).length() > 0 {
      start = node
      break
    }
  }
  hierholzer(graph, start)
}

///|
/// The one trail that uses every edge exactly once, or `None` when there is none.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] eulerian_path(
  graph : G,
) -> Array[Int32]? {
  if !has_eulerian_path(graph) {
    return None
  }
  let n = @moongraph.Topology::node_count(graph)
  let mut start = 0
  let mut found_end = false
  if @moongraph.Topology::directed(graph) {
    // The trail has to start where one more edge leaves than enters; starting anywhere
    // else strands the edges behind it.
    for node in 0..<n {
      let out_degree = @moongraph.Topology::incident(graph, node).length()
      if out_degree == @moongraph.Inbound::in_incident(graph, node).length() + 1 {
        start = node
        found_end = true
        break
      }
    }
  } else {
    for node in 0..<n {
      if degree(graph, node) % 2 != 0 {
        start = node
        found_end = true
        break
      }
    }
  }
  if !found_end {
    for node in 0..<n {
      if @moongraph.Topology::incident(graph, node).length() > 0 {
        start = node
        break
      }
    }
  }
  match hierholzer(graph, start) {
    circuit =>
      if circuit.length() == @moongraph.Topology::edge_count(graph) {
        Some(circuit)
      } else {
        None
      }
  }
}

///|
/// Hierholzer's walk: follow unused edges until the walk is stuck, then step back
/// and take a detour from the last node that still has one. The edges come out in
/// post-order, so the trail is that sequence reversed.
fn[G : @moongraph.Topology] hierholzer(
  graph : G,
  start : Int32,
) -> Array[Int32] {
  let used : Array[Bool] = Array::make(
    @moongraph.Topology::edge_count(graph),
    false,
  )
  let nodes : Array[Int32] = [start]
  let edges : Array[Int32] = []
  let out : Array[Int32] = []
  while nodes.length() > 0 {
    let node = nodes[nodes.length() - 1]
    let nbrs = graph.neighbors(node)
    let eids = graph.incident(node)
    let mut next = -1
    let mut next_edge = -1
    for at in 0..<eids.length() {
      if !used[eids[at]] {
        next = nbrs[at]
        next_edge = eids[at]
        break
      }
    }
    if next < 0 {
      nodes.pop() |> ignore
      if edges.length() > 0 {
        out.push(edges[edges.length() - 1])
        edges.pop() |> ignore
      }
    } else {
      used[next_edge] = true
      edges.push(next_edge)
      nodes.push(next)
    }
  }
  out.rev_in_place()
  out
}
