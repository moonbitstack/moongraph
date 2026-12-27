///|
/// The immediate dominator of each node from `entry`: the last node every route
/// from the entry must pass through.
///
/// The entry dominates itself, and a node the entry cannot reach has no dominator.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] dominators(
  graph : G,
  entry : Int32,
) -> Array[Int32?] {
  let n = @moongraph.Topology::node_count(graph)
  let idom : Array[Int32?] = Array::make(n, (None : Int32?))
  if entry < 0 || entry >= n {
    return idom
  }
  let order = topological_order(graph) catch {
    _ => {
      // A cycle does not stop dominance: fall back to the reverse post-order of a
      // plain depth-first walk from the entry.
      let walk = post_order(graph, entry)
      return iterate_dominators(graph, entry, walk, idom)
    }
  }
  iterate_dominators(graph, entry, order, idom)
}

///|
fn[G : @moongraph.Inbound] iterate_dominators(
  graph : G,
  entry : Int32,
  order : Array[Int32],
  idom : Array[Int32?],
) -> Array[Int32?] {
  idom[entry] = Some(entry)
  let mut changed = true
  while changed {
    changed = false
    for node in order {
      if node == entry {
        continue
      }
      let mut candidate = -1
      for (parent, _) in @internal.in_edges(graph, node) {
        if idom[parent] is Some(_) {
          candidate = if candidate < 0 {
            parent
          } else {
            intersect(idom, parent, candidate, entry)
          }
        }
      }
      if candidate >= 0 {
        if idom[node] != Some(candidate) {
          idom[node] = Some(candidate)
          changed = true
        }
      }
    }
  }
  idom
}

///|
fn intersect(
  idom : Array[Int32?],
  a : Int32,
  b : Int32,
  entry : Int32,
) -> Int32 {
  let mut left = a
  let mut right = b
  while left != right {
    while left != entry && left > right {
      match idom[left] {
        Some(up) => left = up
        None => return right
      }
    }
    while right != entry && right > left {
      match idom[right] {
        Some(up) => right = up
        None => return left
      }
    }
    if left == entry || right == entry {
      return entry
    }
  }
  left
}

///|
fn[G : @moongraph.Topology] post_order(
  graph : G,
  entry : Int32,
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let seen : Array[Bool] = Array::make(n, false)
  let out : Array[Int32] = []
  let frames : Array[(Int32, Int32)] = [(entry, 0)]
  seen[entry] = true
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
      out.push(node)
      frames.pop() |> ignore
    }
  }
  out
}

///|
/// The dominance frontier of each node: the nodes where its dominance stops.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] dominance_frontiers(
  graph : G,
  entry : Int32,
) -> Array[Array[Int32]] {
  let n = @moongraph.Topology::node_count(graph)
  let idom = dominators(graph, entry)
  let frontier : Array[Array[Int32]] = Array::makei(n, fn(_) {
    ([] : Array[Int32])
  })
  for node in 0..<n {
    let parents = @internal.in_edges(graph, node)
    if parents.length() < 2 {
      continue
    }
    for (parent, _) in parents {
      let mut runner = parent
      while runner != entry && runner >= 0 {
        match idom[runner] {
          Some(_) =>
            if runner != idom[node].unwrap_or(-1) {
              if !frontier[runner].contains(node) {
                frontier[runner].push(node)
              }
            }
          None => break
        }
        if idom[runner] == Some(runner) {
          break
        }
        runner = idom[runner].unwrap_or(-1)
        if runner == parent {
          break
        }
      }
    }
  }
  for node in 0..<n {
    frontier[node].sort()
  }
  frontier
}
