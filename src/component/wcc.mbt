// Connected components, strong components, and the structure that survives a
// single cut: biconnected pieces, articulation points, bridges.

///|
/// The components of a graph, as a label per node.
///
/// A directed graph is read as its underlying undirected one, because reachability
/// alone does not partition a directed graph: use `strong_components` for the
/// partition that follows the edge direction.
///
/// Labels are numbered from 0 in the order the components are found, and the
/// search starts at the lowest-numbered node of each, so the labelling is the same
/// on every run.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] components(
  graph : G,
) -> @moongraph.Components {
  let n = @moongraph.Topology::node_count(graph)
  let label : Array[Int32] = Array::make(n, -1)
  let mut count = 0
  for start in 0..<n {
    if label[start] < 0 {
      flood(graph, start, label, count)
      count = count + 1
    }
  }
  { label, count, }
}

///|
/// Labels everything reachable from `start`, reading edges in both directions, and
/// returns how many nodes it touched.
fn[G : @moongraph.Topology + @moongraph.Inbound] flood(
  graph : G,
  start : Int32,
  label : Array[Int32],
  tag : Int32,
) -> Unit {
  let queue : Array[Int32] = [start]
  label[start] = tag
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    for nbr in @internal.distinct_neighbors(graph, node) {
      if label[nbr] < 0 {
        label[nbr] = tag
        queue.push(nbr)
      }
    }
    if @moongraph.Topology::directed(graph) {
      for nbr in @internal.in_edges(graph, node) {
        if label[nbr.0] < 0 {
          label[nbr.0] = tag
          queue.push(nbr.0)
        }
      }
    }
  }
}

///|
/// How many components there are.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] component_count(
  graph : G,
) -> Int32 {
  components(graph).count
}

///|
/// Whether the graph is one piece.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] is_connected(
  graph : G,
) -> Bool {
  components(graph).count <= 1
}

///|
/// The nodes in the same component as `node`, ascending.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] component_of(
  graph : G,
  node : Int32,
) -> Array[Int32] {
  let out : Array[Int32] = []
  let n = @moongraph.Topology::node_count(graph)
  if node < 0 || node >= n {
    return out
  }
  let parts = components(graph)
  for other in 0..<n {
    if parts.label[other] == parts.label[node] {
      out.push(other)
    }
  }
  out
}

///|
/// The same components under the name that says the edges were read both ways.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] weak_components(
  graph : G,
) -> @moongraph.Components {
  components(graph)
}

///|
/// Whether the graph is one piece when direction is ignored.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] is_weakly_connected(
  graph : G,
) -> Bool {
  is_connected(graph)
}

///|
/// Splits the graph into chains around a depth-first tree: every back edge with the
/// tree path under it, and every bridge on its own.
///
/// Each chain is a node sequence; the pieces are disjoint in their edges, which is
/// what makes them useful for path decomposition. Chains come in the order their
/// first node is finished.
pub fn[G : @moongraph.Topology] chain_decomposition(
  graph : G,
) -> Array[Array[Int32]] {
  let n = @moongraph.Topology::node_count(graph)
  let disc : Array[Int32] = Array::make(n, -1)
  let parent : Array[Int32] = Array::make(n, -1)
  let parent_edge : Array[Int32] = Array::make(n, -1)
  let counter = [0]
  let chains : Array[Array[Int32]] = []
  for start in 0..<n {
    if disc[start] >= 0 {
      continue
    }
    disc[start] = counter[0]
    counter[0] = counter[0] + 1
    let frames : Array[(Int32, Int32)] = [(start, 0)]
    while frames.length() > 0 {
      let top = frames.length() - 1
      let (node, at) = frames[top]
      let nbrs = graph.neighbors(node)
      let eids = graph.incident(node)
      if at < eids.length() {
        frames[top] = (node, at + 1)
        let edge = eids[at]
        let nbr = nbrs[at]
        if edge == parent_edge[node] || nbr == parent[node] {
          continue
        }
        if disc[nbr] < 0 {
          parent[nbr] = node
          parent_edge[nbr] = edge
          disc[nbr] = counter[0]
          counter[0] = counter[0] + 1
          frames.push((nbr, 0))
        } else if disc[nbr] < disc[node] {
          // A back edge closes a chain from the ancestor down to here.
          let chain : Array[Int32] = [node]
          let mut step = node
          while step != nbr {
            step = parent[step]
            chain.push(step)
          }
          chains.push(chain)
        }
      } else {
        frames.pop() |> ignore
      }
    }
  }
  // Whatever tree edge no chain used is a bridge, and a bridge is a chain of two.
  let used : Array[Bool] = Array::make(graph.edge_count(), false)
  for chain in chains {
    for i in 1..<chain.length() {
      match first_edge_between(graph, chain[i - 1], chain[i]) {
        Some(edge) => used[edge] = true
        None => ()
      }
    }
  }
  for edge in bridges(graph) {
    if !used[edge] {
      let (a, b) = graph.endpoints(edge)
      chains.push([a, b])
    }
  }
  chains
}

///|
/// One edge between two adjacent nodes, the lowest-numbered one.
fn[G : @moongraph.Topology] first_edge_between(
  graph : G,
  from : Int32,
  to : Int32,
) -> Int32? {
  let nbrs = graph.neighbors(from)
  let eids = graph.incident(from)
  for at in 0..<eids.length() {
    if nbrs[at] == to {
      return Some(eids[at])
    }
  }
  None
}

///|
/// The edges with one endpoint in `set` and one outside it, in number order.
pub fn[G : @moongraph.Topology] edge_boundary(
  graph : G,
  set : Array[Int32],
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let inside : Array[Bool] = Array::make(n, false)
  for node in set {
    if node >= 0 && node < n {
      inside[node] = true
    }
  }
  let out : Array[Int32] = []
  for node in 0..<n {
    if !inside[node] {
      continue
    }
    let nbrs = graph.neighbors(node)
    let eids = graph.incident(node)
    for at in 0..<eids.length() {
      if !inside[nbrs[at]] && !out.contains(eids[at]) {
        out.push(eids[at])
      }
    }
  }
  out.sort()
  out
}

///|
/// The nodes outside `set` with an edge to it, ascending.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] node_boundary(
  graph : G,
  set : Array[Int32],
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let inside : Array[Bool] = Array::make(n, false)
  for node in set {
    if node >= 0 && node < n {
      inside[node] = true
    }
  }
  let seen : Array[Bool] = Array::make(n, false)
  let out : Array[Int32] = []
  for node in set {
    if node < 0 || node >= n {
      continue
    }
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if !inside[nbr] && !seen[nbr] {
        seen[nbr] = true
        out.push(nbr)
      }
    }
    if @moongraph.Topology::directed(graph) {
      for (nbr, _) in @internal.in_edges(graph, node) {
        if !inside[nbr] && !seen[nbr] {
          seen[nbr] = true
          out.push(nbr)
        }
      }
    }
  }
  out.sort()
  out
}

///|
/// How many nodes `node` reaches, itself included.
pub fn[G : @moongraph.Topology] reachable_count(
  graph : G,
  node : Int32,
) -> Int32 {
  let n = @moongraph.Topology::node_count(graph)
  if node < 0 || node >= n {
    return 0
  }
  let seen : Array[Bool] = Array::make(n, false)
  let queue : Array[Int32] = [node]
  seen[node] = true
  let mut head = 0
  while head < queue.length() {
    let at = queue[head]
    head = head + 1
    for nbr in graph.neighbors(at) {
      if !seen[nbr] {
        seen[nbr] = true
        queue.push(nbr)
      }
    }
  }
  queue.length()
}
