///|
/// Every edge that lies on a cycle, grouped by biconnected piece, with an isolated
/// edge forming a piece of its own.
///
/// The result is edge numbers, one array per piece, pieces ordered by their
/// lowest edge number. A bridge therefore appears as a single-edge piece.
pub fn[G : @moongraph.Topology] biconnected_components(
  graph : G,
) -> Array[Array[Int32]] {
  let n = @moongraph.Topology::node_count(graph)
  let disc : Array[Int32] = Array::make(n, -1)
  let low : Array[Int32] = Array::make(n, 0)
  let counter = [0]
  let edge_stack : Array[Int32] = []
  let out : Array[Array[Int32]] = []
  for start in 0..<n {
    if disc[start] >= 0 {
      continue
    }
    disc[start] = counter[0]
    low[start] = counter[0]
    counter[0] = counter[0] + 1
    let frames : Array[(Int32, Int32, Int32)] = [(start, 0, -1)]
    while frames.length() > 0 {
      let top = frames.length() - 1
      let (node, at, parent) = frames[top]
      let nbrs = graph.neighbors(node)
      let eids = graph.incident(node)
      if at < eids.length() {
        frames[top] = (node, at + 1, parent)
        let edge = eids[at]
        let nbr = nbrs[at]
        if edge == parent {
          continue
        }
        if disc[nbr] < 0 {
          edge_stack.push(edge)
          disc[nbr] = counter[0]
          low[nbr] = counter[0]
          counter[0] = counter[0] + 1
          frames.push((nbr, 0, edge))
        } else if disc[nbr] < disc[node] {
          // A back edge to an ancestor: the piece closes here or above.
          edge_stack.push(edge)
          if disc[nbr] < low[node] {
            low[node] = disc[nbr]
          }
        }
      } else {
        frames.pop() |> ignore
        if frames.length() > 0 {
          let above = frames[frames.length() - 1].0
          if low[node] < low[above] {
            low[above] = low[node]
          }
          if low[node] >= disc[above] {
            // `above` is an articulation point: pop one piece.
            let piece : Array[Int32] = []
            while edge_stack.length() > 0 {
              let edge = edge_stack[edge_stack.length() - 1]
              edge_stack.pop() |> ignore
              piece.push(edge)
              if edge == parent {
                break
              }
            }
            if piece.length() > 0 {
              out.push(piece)
            }
          }
        } else {
          // The root of a search tree closes whatever is left.
          while edge_stack.length() > 0 {
            let edge = edge_stack[edge_stack.length() - 1]
            edge_stack.pop() |> ignore
            out.push([edge])
          }
        }
      }
    }
  }
  out
}

///|
/// The nodes of each biconnected piece, ascending inside each piece, pieces in the
/// order `biconnected_components` returns them.
pub fn[G : @moongraph.Topology] biconnected_component_nodes(
  graph : G,
) -> Array[Array[Int32]] {
  let out : Array[Array[Int32]] = []
  for piece in biconnected_components(graph) {
    let nodes : Array[Int32] = []
    for edge in piece {
      let (a, b) = graph.endpoints(edge)
      if !nodes.contains(a) {
        nodes.push(a)
      }
      if !nodes.contains(b) {
        nodes.push(b)
      }
    }
    nodes.sort()
    out.push(nodes)
  }
  out
}

///|
/// Whether removing any single node leaves the graph connected.
pub fn[G : @moongraph.Topology] is_biconnected(graph : G) -> Bool {
  if articulation_points(graph).length() > 0 {
    return false
  }
  // A graph with fewer than three nodes is connected but not biconnected in the
  // usual sense: a piece needs at least a cycle.
  @moongraph.Topology::node_count(graph) >= 3
}

///|
/// The nodes whose removal disconnects the graph, ascending.
pub fn[G : @moongraph.Topology] articulation_points(graph : G) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let disc : Array[Int32] = Array::make(n, -1)
  let low : Array[Int32] = Array::make(n, 0)
  let counter = [0]
  let found : Array[Bool] = Array::make(n, false)
  for start in 0..<n {
    if disc[start] >= 0 {
      continue
    }
    disc[start] = counter[0]
    low[start] = counter[0]
    counter[0] = counter[0] + 1
    let frames : Array[(Int32, Int32, Int32)] = [(start, 0, -1)]
    let mut root_children = 0
    while frames.length() > 0 {
      let top = frames.length() - 1
      let (node, at, parent) = frames[top]
      let nbrs = graph.neighbors(node)
      let eids = graph.incident(node)
      if at < eids.length() {
        frames[top] = (node, at + 1, parent)
        let edge = eids[at]
        let nbr = nbrs[at]
        if nbr == parent && !is_self_loop(graph, edge, node, nbr) {
          continue
        }
        if disc[nbr] < 0 {
          disc[nbr] = counter[0]
          low[nbr] = counter[0]
          counter[0] = counter[0] + 1
          if parent < 0 {
            root_children = root_children + 1
          }
          frames.push((nbr, 0, node))
        } else if disc[nbr] < low[node] {
          low[node] = disc[nbr]
        }
      } else {
        frames.pop() |> ignore
        if frames.length() > 0 {
          let above = frames[frames.length() - 1].0
          if low[node] < low[above] {
            low[above] = low[node]
          }
          if low[node] >= disc[above] && frames[frames.length() - 1].2 >= 0 {
            found[above] = true
          }
        }
      }
    }
    if root_children > 1 {
      found[start] = true
    }
  }
  let out : Array[Int32] = []
  for node in 0..<n {
    if found[node] {
      out.push(node)
    }
  }
  out
}

///|
/// Whether an edge joins a node to itself, which a parallel edge makes possible
/// even when the two endpoints also have a second edge between them.
fn[G : @moongraph.Topology] is_self_loop(
  graph : G,
  edge : Int32,
  a : Int32,
  b : Int32,
) -> Bool {
  let (from, to) = graph.endpoints(edge)
  a == b || from == to
}

///|
/// The edges whose removal disconnects the graph, in number order.
pub fn[G : @moongraph.Topology] bridges(graph : G) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let disc : Array[Int32] = Array::make(n, -1)
  let low : Array[Int32] = Array::make(n, 0)
  let counter = [0]
  let found : Array[Int32] = []
  for start in 0..<n {
    if disc[start] >= 0 {
      continue
    }
    disc[start] = counter[0]
    low[start] = counter[0]
    counter[0] = counter[0] + 1
    let frames : Array[(Int32, Int32, Int32)] = [(start, 0, -1)]
    while frames.length() > 0 {
      let top = frames.length() - 1
      let (node, at, parent) = frames[top]
      let nbrs = graph.neighbors(node)
      let eids = graph.incident(node)
      if at < eids.length() {
        frames[top] = (node, at + 1, parent)
        let edge = eids[at]
        let nbr = nbrs[at]
        if edge == parent {
          continue
        }
        if disc[nbr] < 0 {
          disc[nbr] = counter[0]
          low[nbr] = counter[0]
          counter[0] = counter[0] + 1
          frames.push((nbr, 0, edge))
        } else if disc[nbr] < low[node] {
          low[node] = disc[nbr]
        }
      } else {
        frames.pop() |> ignore
        if frames.length() > 0 {
          let above = frames[frames.length() - 1].0
          if low[node] < low[above] {
            low[above] = low[node]
          }
          if low[node] > disc[above] && parent >= 0 {
            found.push(parent)
          }
        }
      }
    }
  }
  found.sort()
  found
}

///|
/// Whether any edge is a bridge.
pub fn[G : @moongraph.Topology] has_bridges(graph : G) -> Bool {
  bridges(graph).length() > 0
}

///|
/// The edges whose endpoints have no route between them short enough to make the
/// edge part of a small cycle.
///
/// `span` is how many edges either side of the edge count as short: with the
/// default of 1 an edge is local when its endpoints share no neighbour, which is
/// the usual definition.
pub fn[G : @moongraph.Topology] local_bridges(
  graph : G,
  span~ : Int32 = 1,
) -> Array[Int32] {
  let out : Array[Int32] = []
  let limit = 2 * span + 1
  let n = @moongraph.Topology::node_count(graph)
  for node in 0..<n {
    let nbrs = graph.neighbors(node)
    let eids = graph.incident(node)
    for at in 0..<eids.length() {
      let edge = eids[at]
      let other = nbrs[at]
      if node > other {
        continue
      }
      if node == other {
        continue
      }
      if !has_short_alternative(graph, node, other, edge, limit) {
        out.push(edge)
      }
    }
  }
  out.sort()
  out
}

///|
/// Whether a route of at most `limit` edges joins the pair without using `edge`.
fn[G : @moongraph.Topology] has_short_alternative(
  graph : G,
  from : Int32,
  to : Int32,
  edge : Int32,
  limit : Int32,
) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  let depth : Array[Int32] = Array::make(n, -1)
  depth[from] = 0
  let queue : Array[Int32] = [from]
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    if depth[node] >= limit {
      continue
    }
    let nbrs = graph.neighbors(node)
    let eids = graph.incident(node)
    for at in 0..<eids.length() {
      if eids[at] == edge {
        continue
      }
      let nbr = nbrs[at]
      if nbr == to {
        return true
      }
      if depth[nbr] < 0 {
        depth[nbr] = depth[node] + 1
        queue.push(nbr)
      }
    }
  }
  false
}
