///|
/// Strongly connected components by Tarjan's method: one depth-first pass, one
/// stack.
///
/// Components are numbered in reverse topological order of the condensation —
/// sinks first — so `condensation` can lay them out without a second sort. That
/// order is part of the answer, not an accident: a caller that wants a
/// topological order of the components already has one.
pub fn[G : @moongraph.Topology] strong_components(
  graph : G,
) -> @moongraph.Components {
  let n = @moongraph.Topology::node_count(graph)
  let label : Array[Int32] = Array::make(n, -1)
  let index : Array[Int32] = Array::make(n, -1)
  let low : Array[Int32] = Array::make(n, 0)
  let on_stack : Array[Bool] = Array::make(n, false)
  let stack : Array[Int32] = []
  let counter = [0]
  let mut count = 0
  // An explicit stack keeps a deep graph from exhausting the native stack: the
  // frames are (node, edge position).
  for start in 0..<n {
    if index[start] >= 0 {
      continue
    }
    let frames : Array[(Int32, Int32)] = [(start, 0)]
    index[start] = counter[0]
    low[start] = counter[0]
    counter[0] = counter[0] + 1
    stack.push(start)
    on_stack[start] = true
    while frames.length() > 0 {
      let top = frames.length() - 1
      let (node, at) = frames[top]
      let edges = @internal.out_edges(graph, node)
      if at < edges.length() {
        frames[top] = (node, at + 1)
        let nbr = edges[at].0
        if index[nbr] < 0 {
          index[nbr] = counter[0]
          low[nbr] = counter[0]
          counter[0] = counter[0] + 1
          stack.push(nbr)
          on_stack[nbr] = true
          frames.push((nbr, 0))
        } else if on_stack[nbr] && index[nbr] < low[node] {
          low[node] = index[nbr]
        }
      } else {
        frames.pop() |> ignore
        if low[node] == index[node] {
          let mut picked = -1
          while picked != node {
            picked = stack[stack.length() - 1]
            stack.pop() |> ignore
            on_stack[picked] = false
            label[picked] = count
          }
          count = count + 1
        }
        if frames.length() > 0 {
          let parent = frames[frames.length() - 1].0
          if low[node] < low[parent] {
            low[parent] = low[node]
          }
        }
      }
    }
  }
  { label, count, }
}

///|
/// Strong components by two passes: one forward, one over the reversed edges.
///
/// The same answer as `strong_components`, by a method that is easier to check by
/// hand and needs the graph to report incoming edges.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] strong_components_kosaraju(
  graph : G,
) -> @moongraph.Components {
  let n = @moongraph.Topology::node_count(graph)
  let order : Array[Int32] = []
  let seen : Array[Bool] = Array::make(n, false)
  for start in 0..<n {
    if seen[start] {
      continue
    }
    let frames : Array[(Int32, Int32)] = [(start, 0)]
    seen[start] = true
    while frames.length() > 0 {
      let top = frames.length() - 1
      let (node, at) = frames[top]
      let edges = @internal.out_edges(graph, node)
      if at < edges.length() {
        frames[top] = (node, at + 1)
        let nbr = edges[at].0
        if !seen[nbr] {
          seen[nbr] = true
          frames.push((nbr, 0))
        }
      } else {
        order.push(node)
        frames.pop() |> ignore
      }
    }
  }
  // Second pass over the reversed graph in reverse finishing order. Labels come
  // out in topological order of the condensation, matching Tarjan's numbering.
  let label : Array[Int32] = Array::make(n, -1)
  let mut count = 0
  for i in 0..<order.length() {
    let start = order[order.length() - 1 - i]
    if label[start] < 0 {
      let queue : Array[Int32] = [start]
      label[start] = count
      let mut head = 0
      while head < queue.length() {
        let node = queue[head]
        head = head + 1
        for (nbr, _) in @internal.in_edges(graph, node) {
          if label[nbr] < 0 {
            label[nbr] = count
            queue.push(nbr)
          }
        }
      }
      count = count + 1
    }
  }
  { label, count, }
}

///|
/// Whether every node reaches every other.
pub fn[G : @moongraph.Topology] is_strongly_connected(graph : G) -> Bool {
  strong_components(graph).count <= 1
}

///|
/// Whether the nodes can be laid on a line so that every pair has an edge in at
/// least one direction: the condensation has to be a single chain.
pub fn[G : @moongraph.Topology] is_semiconnected(graph : G) -> Bool {
  let parts = strong_components(graph)
  if parts.count <= 1 {
    return true
  }
  let cond = condensation(graph)
  let mut sources = 0
  let mut sinks = 0
  for comp in 0..<parts.count {
    let out_degree = cond.graph.neighbors(comp).length()
    let in_degree = cond.graph.in_neighbors(comp).length()
    if out_degree == 0 {
      sinks = sinks + 1
    }
    if in_degree == 0 {
      sources = sources + 1
    }
  }
  if sources != 1 || sinks != 1 {
    return false
  }
  // A unique source and a unique sink are not enough: an edge between two
  // middling components can still leave a gap, so the chain is walked.
  let mut node = 0
  for comp in 0..<parts.count {
    if cond.graph.in_neighbors(comp).length() == 0 {
      node = comp
    }
  }
  let mut visited = 1
  while cond.graph.neighbors(node).length() == 1 {
    node = cond.graph.neighbors(node)[0]
    visited = visited + 1
  }
  visited == parts.count
}

///|
/// The condensation: one node per strong component, one edge per component pair
/// that has an edge between them.
///
/// Components are numbered as `strong_components` numbers them, which is reverse
/// topological order, so every edge here goes from a higher number to a lower one.
pub fn[G : @moongraph.Topology] condensation(
  graph : G,
) -> @moongraph.Condensation {
  let parts = strong_components(graph)
  let n = @moongraph.Topology::node_count(graph)
  let members : Array[Array[Int32]] = Array::makei(parts.count, fn(_) {
    ([] : Array[Int32])
  })
  for node in 0..<n {
    members[parts.label[node]].push(node)
  }
  let out : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new()
  for comp in 0..<parts.count {
    out.add_node(comp) |> ignore
  }
  let joined : Array[Bool] = Array::make(parts.count * parts.count, false)
  for node in 0..<n {
    let from = parts.label[node]
    for nbr in graph.neighbors(node) {
      let to = parts.label[nbr]
      if from != to && !joined[from * parts.count + to] {
        joined[from * parts.count + to] = true
        out.add_edge(from, to, ()) |> ignore
      }
    }
  }
  { graph: out, of_node: parts.label, members, }
}

///|
/// The nodes from which a random walk never leaves its component: those with no
/// edge to another strong component.
pub fn[G : @moongraph.Topology] attracting_components(
  graph : G,
) -> Array[Array[Int32]] {
  let parts = strong_components(graph)
  let cond = condensation(graph)
  let out : Array[Array[Int32]] = []
  for comp in 0..<parts.count {
    if cond.graph.neighbors(comp).length() == 0 {
      out.push(cond.members[comp].copy())
    }
  }
  out
}

///|
/// The strongly connected pieces in topological order: every edge runs from a piece at a
/// lower index to one at a higher index, or stays inside a single piece. Each piece lists its
/// node numbers in ascending order.
///
/// This is the shape AtCoder's `SccGraph::scc` returns, and the order is what a caller
/// reading a condensation forward wants; `strong_components` answers the other question, the
/// piece of each node.
pub fn[G : @moongraph.Topology] scc(graph : G) -> Array[Array[Int32]] {
  let pieces = strong_components(graph)
  let groups : Array[Array[Int32]] = []
  for _ in 0..<pieces.count {
    groups.push([])
  }
  for node in 0..<pieces.label.length() {
    groups[pieces.label[node]].push(node)
  }
  // The search closes sinks first, so a piece's label counts down from the sources; read the
  // labels backwards for a source-first order.
  let out : Array[Array[Int32]] = []
  for step in 0..<pieces.count {
    out.push(groups[pieces.count - 1 - step])
  }
  out
}
