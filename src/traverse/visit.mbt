// Early-exit visitor control for breadth-first and depth-first traversals.

///|
/// Control signal returned by a traversal visitor callback.
#derive(Eq, Debug)
pub(all) enum Control {
  Continue
  Skip
  Stop
}

///|
pub extend Control with Eq::{equal, not_equal}

///|
pub extend Control with @debug.Debug::{to_repr}

///|
/// Breadth-first traversal from `source` driven by a visitor returning `Control`.
/// `Skip` skips expanding the current node's outgoing edges; `Stop` halts immediately.
pub fn[G : @moongraph.Topology] bfs_visit(
  graph : G,
  source : Int32,
  visit : (Int32, Int32) -> Control,
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let order : Array[Int32] = []
  if source < 0 || source >= n {
    return order
  }
  let seen = Array::make(n.to_int(), false)
  seen[source.to_int()] = true
  let queue : Array[(Int32, Int32)] = [(source, 0)]
  let mut head = 0
  while head < queue.length() {
    let (node, depth) = queue[head]
    head = head + 1
    order.push(node)
    match visit(node, depth) {
      Stop => break
      Skip => continue
      Continue => ()
    }
    for nbr in @internal.distinct_neighbors(graph, node) {
      let ni = nbr.to_int()
      if !seen[ni] {
        seen[ni] = true
        queue.push((nbr, depth + 1))
      }
    }
  }
  order
}

///|
/// Depth-first traversal from `source` driven by a visitor returning `Control`.
/// `Skip` skips descending into the current node's children; `Stop` halts immediately.
pub fn[G : @moongraph.Topology] dfs_visit(
  graph : G,
  source : Int32,
  visit : (Int32, Int32) -> Control,
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let order : Array[Int32] = []
  if source < 0 || source >= n {
    return order
  }
  let seen = Array::make(n.to_int(), false)
  let stack : Array[(Int32, Int32)] = [(source, 0)]
  while stack.length() > 0 {
    let (node, depth) = stack.pop().unwrap()
    let ni = node.to_int()
    if seen[ni] {
      continue
    }
    seen[ni] = true
    order.push(node)
    match visit(node, depth) {
      Stop => break
      Skip => continue
      Continue => ()
    }
    let nbrs = @internal.distinct_neighbors(graph, node)
    let mut k = nbrs.length() - 1
    while k >= 0 {
      let nbr = nbrs[k]
      k = k - 1
      if !seen[nbr.to_int()] {
        stack.push((nbr, depth + 1))
      }
    }
  }
  order
}
