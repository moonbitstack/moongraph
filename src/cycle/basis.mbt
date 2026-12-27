// Cycles and Euler walks.
//
// A cycle here is a node sequence whose first and last node are the same. Every
// function that reports one starts it at its smallest node number and walks it in
// ascending neighbour order, so the same graph always gives the same sequence.

///|
/// Whether the graph has a cycle. A self-loop counts.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   assert_false(@cycle.is_cyclic(g))
///   g.add_edge(2, 0, ()) |> ignore
///   assert_true(@cycle.is_cyclic(g))
/// }
/// ```
pub fn[G : @moongraph.Topology] is_cyclic(graph : G) -> Bool {
  match find_cycle(graph) {
    Some(_) => true
    None => false
  }
}

///|
/// One cycle, as node numbers, first and last equal; `None` when the graph is
/// acyclic.
///
/// For an undirected graph a single edge is not a cycle: two nodes joined by one
/// edge give `None`, while a self-loop does not.
pub fn[G : @moongraph.Topology] find_cycle(graph : G) -> Array[Int32]? {
  let n = @moongraph.Topology::node_count(graph)
  // Colours: 0 unseen, 1 on the walk, 2 finished.
  let state : Array[Int32] = Array::make(n, 0)
  let parent : Array[Int32] = Array::make(n, -1)
  let parent_edge : Array[Int32] = Array::make(n, -1)
  for start in 0..<n {
    if state[start] != 0 {
      continue
    }
    let frames : Array[(Int32, Int32)] = [(start, 0)]
    state[start] = 1
    while frames.length() > 0 {
      let top = frames.length() - 1
      let (node, at) = frames[top]
      let nbrs = @moongraph.Topology::neighbors(graph, node)
      let eids = @moongraph.Topology::incident(graph, node)
      if at < eids.length() {
        frames[top] = (node, at + 1)
        let edge = eids[at]
        let nbr = nbrs[at]
        if edge == parent_edge[node] {
          continue
        }
        if state[nbr] == 0 {
          state[nbr] = 1
          parent[nbr] = node
          parent_edge[nbr] = edge
          frames.push((nbr, 0))
        } else if state[nbr] == 1 {
          // A self-loop is a cycle of one node, written as n, n.
          if nbr == node {
            return Some([node, node])
          }
          // Walk the parent chain back from `node` to `nbr` and close it.
          let out : Array[Int32] = [node]
          let mut at_node = node
          while at_node != nbr && parent[at_node] >= 0 {
            at_node = parent[at_node]
            out.push(at_node)
          }
          out.push(node)
          return Some(out)
        }
      } else {
        state[node] = 2
        frames.pop() |> ignore
      }
    }
  }
  None
}

///|
/// A basis of the cycle space: one fundamental cycle per edge that is not a bridge,
/// enough of them to generate every cycle by symmetric difference.
///
/// The count is `E - V + C`, which is the cycle rank of the graph.
pub fn[G : @moongraph.Topology] cycle_basis(graph : G) -> Array[Array[Int32]] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Array[Int32]] = []
  let state : Array[Int32] = Array::make(n, 0)
  let parent : Array[Int32] = Array::make(n, -1)
  let parent_edge : Array[Int32] = Array::make(n, -1)
  let depth : Array[Int32] = Array::make(n, 0)
  for start in 0..<n {
    if state[start] != 0 {
      continue
    }
    let frames : Array[(Int32, Int32)] = [(start, 0)]
    state[start] = 1
    while frames.length() > 0 {
      let top = frames.length() - 1
      let (node, at) = frames[top]
      let nbrs = @moongraph.Topology::neighbors(graph, node)
      let eids = @moongraph.Topology::incident(graph, node)
      if at < eids.length() {
        frames[top] = (node, at + 1)
        let edge = eids[at]
        let nbr = nbrs[at]
        if edge == parent_edge[node] {
          continue
        }
        if state[nbr] == 0 {
          state[nbr] = 1
          parent[nbr] = node
          parent_edge[nbr] = edge
          depth[nbr] = depth[node] + 1
          frames.push((nbr, 0))
        } else if state[nbr] == 1 || (state[nbr] == 2 && nbr != node) {
          // A back edge, or an edge to a finished node met from the other side:
          // take the tree path between the two and close it.
          if depth[nbr] < depth[node] {
            let cycle : Array[Int32] = [node]
            let mut walker = node
            while walker != nbr {
              walker = parent[walker]
              if walker < 0 {
                break
              }
              cycle.push(walker)
            }
            cycle.push(node)
            if cycle.length() > 2 || nbr == node {
              out.push(cycle)
            }
          }
        }
      } else {
        state[node] = 2
        frames.pop() |> ignore
      }
    }
  }
  out
}

///|
/// A cycle basis of total length as small as possible.
///
/// Every cycle through a node comes from two shortest routes out of it, so the
/// candidates are generated per node and the shortest independent ones are taken.
pub fn[G : @moongraph.Topology] minimum_cycle_basis(
  graph : G,
  weight? : (Int32) -> Double,
) -> Array[Array[Int32]] {
  let w = @internal.take_weight(weight)
  let n = @moongraph.Topology::node_count(graph)
  let candidates : Array[Array[Int32]] = []
  let lengths : Array[Double] = []
  for root in 0..<n {
    // A shortest-path tree out of the root, then one cycle per non-tree edge.
    let distance : Array[Double?] = Array::make(n, (None : Double?))
    let parent : Array[Int32] = Array::make(n, -1)
    let parent_edge : Array[Int32] = Array::make(n, -1)
    distance[root] = Some(0.0)
    let queue : Array[Int32] = [root]
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      let nbrs = @moongraph.Topology::neighbors(graph, node)
      let eids = @moongraph.Topology::incident(graph, node)
      for at in 0..<eids.length() {
        let next = distance[node].unwrap() + w(eids[at])
        let better = match distance[nbrs[at]] {
          Some(old) => next < old
          None => true
        }
        if better {
          distance[nbrs[at]] = Some(next)
          parent[nbrs[at]] = node
          parent_edge[nbrs[at]] = eids[at]
          queue.push(nbrs[at])
        }
      }
    }
    for node in 0..<n {
      let nbrs = @moongraph.Topology::neighbors(graph, node)
      let eids = @moongraph.Topology::incident(graph, node)
      for at in 0..<eids.length() {
        let nbr = nbrs[at]
        if eids[at] == parent_edge[node] || eids[at] == parent_edge[nbr] {
          continue
        }
        if node > nbr || distance[node] is None || distance[nbr] is None {
          continue
        }
        // Close the two tree paths through the root.
        let left : Array[Int32] = [node]
        let mut walker = node
        while walker != root && parent[walker] >= 0 {
          walker = parent[walker]
          left.push(walker)
        }
        let right : Array[Int32] = []
        let mut other = nbr
        while other != root && parent[other] >= 0 {
          right.push(other)
          other = parent[other]
        }
        if walker != root || other != root {
          continue
        }
        for i in 0..<right.length() {
          left.push(right[right.length() - 1 - i])
        }
        if left.length() > 1 {
          left.push(node)
          candidates.push(left)
          lengths.push(
            distance[node].unwrap() + distance[nbr].unwrap() + w(eids[at]),
          )
        }
      }
    }
  }
  // Take candidates shortest first, keeping only those that add a new dimension.
  let order : Array[Int32] = Array::makei(candidates.length(), fn(i) { i })
  order.sort_by(fn(a, b) {
    if lengths[a] < lengths[b] {
      -1
    } else if lengths[a] > lengths[b] {
      1
    } else {
      a - b
    }
  })
  let rank = cycle_rank(graph)
  let chosen : Array[Array[Int32]] = []
  let basis : Array[Array[Bool]] = []
  for index in order {
    if chosen.length() >= rank {
      break
    }
    let vector = cycle_vector(graph, candidates[index])
    let reduced = reduce(vector, basis)
    if reduced.length() > 0 {
      basis.push(reduced)
      chosen.push(candidates[index])
    }
  }
  chosen
}

///|
/// How many independent cycles the graph has.
fn[G : @moongraph.Topology] cycle_rank(graph : G) -> Int32 {
  let components = count_components(graph)
  let rank = @moongraph.Topology::edge_count(graph) -
    @moongraph.Topology::node_count(graph) +
    components
  if rank > 0 {
    rank
  } else {
    0
  }
}

///|
/// How many pieces the graph has, counting a directed edge as a join in both
/// directions: the number of pieces is a property of the edge set, and a closed walk
/// that used every edge would have to cross each of them.
fn[G : @moongraph.Topology] count_components(graph : G) -> Int32 {
  let n = @moongraph.Topology::node_count(graph)
  // The joins are read from the edge ends rather than from `neighbors`, which follows
  // the arcs of a directed graph one way only and would count its reachability order.
  let links : Array[Array[Int32]] = Array::makei(n, fn(_) {
    ([] : Array[Int32])
  })
  for edge in 0..<@moongraph.Topology::edge_count(graph) {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a >= 0 && a < n && b >= 0 && b < n {
      links[a].push(b)
      if a != b {
        links[b].push(a)
      }
    }
  }
  let seen : Array[Bool] = Array::make(n, false)
  let mut count = 0
  for start in 0..<n {
    if !seen[start] {
      count = count + 1
      let queue : Array[Int32] = [start]
      seen[start] = true
      let mut head = 0
      while head < queue.length() {
        let node = queue[head]
        head = head + 1
        for nbr in links[node] {
          if !seen[nbr] {
            seen[nbr] = true
            queue.push(nbr)
          }
        }
      }
    }
  }
  count
}

///|
/// A cycle as a bit vector over edge numbers.
fn[G : @moongraph.Topology] cycle_vector(
  graph : G,
  cycle : Array[Int32],
) -> Array[Bool] {
  let vector : Array[Bool] = Array::make(
    @moongraph.Topology::edge_count(graph),
    false,
  )
  for i in 1..<cycle.length() {
    for at in 0..<@moongraph.Topology::incident(graph, cycle[i - 1]).length() {
      let edge = @moongraph.Topology::incident(graph, cycle[i - 1])[at]
      if @moongraph.Topology::neighbors(graph, cycle[i - 1])[at] == cycle[i] &&
        !vector[edge] {
        vector[edge] = true
        break
      }
    }
  }
  vector
}

///|
/// Reduces a vector against a basis in row echelon form, adding it to the basis
/// when it is independent.
fn reduce(vector : Array[Bool], basis : Array[Array[Bool]]) -> Array[Bool] {
  let out = vector.copy()
  for row in basis {
    let mut pivot = -1
    for i in 0..<row.length() {
      if row[i] {
        pivot = i
        break
      }
    }
    if pivot >= 0 && out[pivot] {
      for i in 0..<out.length() {
        if row[i] {
          out[i] = !out[i]
        }
      }
    }
  }
  out
}

///|
/// One node of the walk: which node it is, which neighbours it still has to try, and
/// whether anything was found below it.
priv struct CycleFrame {
  node : Int32
  around : Array[Int32]
  mut at : Int32
  mut found : Bool
}
