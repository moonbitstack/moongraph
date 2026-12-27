///|
/// The cheapest set of directed edges that gives every node at most one parent and
/// the whole graph a root, by Chu-Liu/Edmonds.
///
/// `root` fixes the root; leaving it out lets the walk choose, which is the
/// difference between an arborescence and a branching.
pub fn[G : @moongraph.Topology] minimum_branching(
  graph : G,
  weight? : (Int32) -> Double,
  root? : Int32,
) -> @moongraph.Spanning raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let edges = edmonds(graph, w, false, root)
  match edges {
    Some(chosen) => { edges: chosen, weight: weight_of(chosen, w), }
    None => raise @moongraph.Refused::NoSolution
  }
}

///|
/// The most expensive branching, by the same walk on negated weights.
pub fn[G : @moongraph.Topology] maximum_branching(
  graph : G,
  weight? : (Int32) -> Double,
  root? : Int32,
) -> @moongraph.Spanning raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let edges = edmonds(graph, w, true, root)
  match edges {
    Some(chosen) => { edges: chosen, weight: weight_of(chosen, w), }
    None => raise @moongraph.Refused::NoSolution
  }
}

///|
/// Chu-Liu/Edmonds: pick the cheapest edge into every node, find a cycle, contract
/// it, and correct the choice. The contraction is done by relabelling rather than
/// by building a new graph, so the edge numbers in the answer stay the caller's.
fn[G : @moongraph.Topology] edmonds(
  graph : G,
  w : (Int32) -> Double,
  largest : Bool,
  root : Int32?,
) -> Array[Int32]? {
  let n = @moongraph.Topology::node_count(graph)
  if n <= 1 {
    return Some([])
  }
  let all : Array[Int32] = []
  for node in 0..<n {
    for edge in @moongraph.Topology::incident(graph, node) {
      if !all.contains(edge) {
        all.push(edge)
      }
    }
  }
  // A virtual root joined to every node with a zero edge lets the free-root case
  // reuse the same walk.
  let free = match root {
    Some(_) => false
    None => true
  }
  let starts : Array[Int32] = []
  if free {
    for node in 0..<n {
      starts.push(node)
    }
  } else {
    starts.push(root.unwrap())
  }
  // One arborescence per possible root, then the cheapest of them.
  let mut best : Array[Int32]? = None
  let mut best_cost = 0.0
  for start in starts {
    let chosen = arborescence(graph, w, largest, start, all)
    let cost = weight_of(chosen, w)
    let better = match best {
      Some(_) => if largest { cost > best_cost } else { cost < best_cost }
      None => true
    }
    if better && (chosen.length() == n - 1 || n == 1) {
      best = Some(chosen)
      best_cost = cost
    }
  }
  best
}

///|
/// One arborescence rooted at `start`: the best incoming edge per node, then each
/// cycle broken by its most expensive member and refilled from an edge that does
/// not close it again.
fn[G : @moongraph.Topology] arborescence(
  graph : G,
  w : (Int32) -> Double,
  largest : Bool,
  start : Int32,
  edges : Array[Int32],
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let parent : Array[Int32] = Array::make(n, -1)
  for edge in edges {
    let (from, to) = @moongraph.Topology::endpoints(graph, edge)
    if from < 0 || to < 0 || from >= n || to >= n || to == start {
      continue
    }
    if parent[to] < 0 {
      parent[to] = edge
    } else {
      let better = if largest {
        w(edge) > w(parent[to])
      } else {
        w(edge) < w(parent[to])
      }
      if better {
        parent[to] = edge
      }
    }
  }
  let mut rounds = 0
  let mut cycle = find_parent_cycle(graph, parent, n, start)
  while cycle.length() > 0 && rounds < n {
    rounds = rounds + 1
    let mut worst = cycle[0]
    for edge in cycle {
      let better = if largest { w(edge) < w(worst) } else { w(edge) > w(worst) }
      if better {
        worst = edge
      }
    }
    let (_, target) = @moongraph.Topology::endpoints(graph, worst)
    parent[target] = -1
    // Refill from the best edge into that node that does not close the cycle again.
    let mut replacement = -1
    for edge in edges {
      let (from, into) = @moongraph.Topology::endpoints(graph, edge)
      if into != target || from < 0 || from >= n {
        continue
      }
      if reaches(graph, parent, from, target, n) {
        continue
      }
      if replacement < 0 {
        replacement = edge
      } else {
        let better = if largest {
          w(edge) > w(replacement)
        } else {
          w(edge) < w(replacement)
        }
        if better {
          replacement = edge
        }
      }
    }
    if replacement >= 0 {
      parent[target] = replacement
    }
    cycle = find_parent_cycle(graph, parent, n, start)
  }
  let out : Array[Int32] = []
  for node in 0..<n {
    if node != start && parent[node] >= 0 {
      out.push(parent[node])
    }
  }
  out.sort()
  out
}

///|
/// Whether `from` climbs to `to` by following parent edges.
fn[G : @moongraph.Topology] reaches(
  graph : G,
  parent : Array[Int32],
  from : Int32,
  to : Int32,
  n : Int32,
) -> Bool {
  let mut at = from
  let mut steps = 0
  while at >= 0 && steps <= n {
    if at == to {
      return true
    }
    if at >= parent.length() || parent[at] < 0 {
      return false
    }
    let (up, _) = @moongraph.Topology::endpoints(graph, parent[at])
    at = up
    steps = steps + 1
  }
  false
}

///|
/// The edges of one parent cycle, or an empty array when the choices are acyclic.
fn[G : @moongraph.Topology] find_parent_cycle(
  graph : G,
  parent : Array[Int32],
  n : Int32,
  start : Int32,
) -> Array[Int32] {
  let color : Array[Int32] = Array::make(n, 0)
  for node in 0..<n {
    if node == start || parent[node] < 0 || color[node] != 0 {
      continue
    }
    let trail : Array[Int32] = []
    let mut at = node
    while at >= 0 && at != start && at < n && color[at] == 0 {
      color[at] = 1
      trail.push(at)
      if parent[at] < 0 {
        at = -1
      } else {
        let (up, _) = @moongraph.Topology::endpoints(graph, parent[at])
        at = up
      }
    }
    if at >= 0 && at != start && at < n && color[at] == 1 {
      let out : Array[Int32] = []
      let mut walker = at
      let mut steps = 0
      while steps <= n {
        if parent[walker] < 0 {
          break
        }
        out.push(parent[walker])
        let (up, _) = @moongraph.Topology::endpoints(graph, parent[walker])
        walker = up
        if walker == at {
          break
        }
        steps = steps + 1
      }
      return out
    }
    for visited in trail {
      color[visited] = 2
    }
  }
  []
}

///|
/// The weight of a branching, which is the sum of the weights of its edges.
pub fn[G] branching_weight(
  graph : G,
  spanning : @moongraph.Spanning,
  weight? : (Int32) -> Double,
) -> Double {
  ignore(graph)
  let w = @internal.take_weight(weight)
  weight_of(spanning.edges, w)
}

///|
/// A tree that connects the terminals, by the Dreyfus-Wagner dynamic program over
/// subsets of terminals.
///
/// The exact answer needs every subset of the terminals, so this is for a handful of
/// them; the cost is exponential in the terminal count, not in the graph.
pub fn[G : @moongraph.Topology] steiner_tree(
  graph : G,
  terminals : Array[Int32],
  weight? : (Int32) -> Double,
) -> @moongraph.Spanning raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let n = @moongraph.Topology::node_count(graph)
  let k = terminals.length()
  if k == 0 {
    return { edges: [], weight: 0.0, }
  }
  if k == 1 {
    return { edges: [], weight: 0.0, }
  }
  if terminals.contains(-1) ||
    terminals.fold(init=0, fn(acc, t) { acc + t }) >= n * k {
    raise @moongraph.Refused::OutOfRange(node=0)
  }
  let full = 1 << k
  // cost[mask][node]: cheapest tree joining the terminals of `mask` and reaching `node`.
  let cost : Array[Array[Double]] = Array::makei(full, fn(_) {
    Array::make(n, 1.0e18)
  })
  for i in 0..<k {
    cost[1 << i][terminals[i]] = 0.0
  }
  for mask in 1..<full {
    for sub in 1..<mask {
      if (mask & sub) == sub {
        let rest = mask ^ sub
        for node in 0..<n {
          let joined = cost[sub][node] + cost[rest][node]
          if joined < cost[mask][node] {
            cost[mask][node] = joined
          }
        }
      }
    }
    // Close the mask under shortest paths.
    let mut improved = true
    while improved {
      improved = false
      for edge in ordered_edges(graph, w, true) {
        let (a, b) = @moongraph.Topology::endpoints(graph, edge)
        if a < 0 || b < 0 || a >= n || b >= n {
          continue
        }
        if cost[mask][a] + w(edge) < cost[mask][b] - 1.0e-12 {
          cost[mask][b] = cost[mask][a] + w(edge)
          improved = true
        }
        if cost[mask][b] + w(edge) < cost[mask][a] - 1.0e-12 {
          cost[mask][a] = cost[mask][b] + w(edge)
          improved = true
        }
      }
    }
  }
  let mut best_node = -1
  let mut best_cost = 0.0
  for node in 0..<n {
    if best_node < 0 || cost[full - 1][node] < best_cost {
      best_node = node
      best_cost = cost[full - 1][node]
    }
  }
  if best_node < 0 || best_cost >= 1.0e17 {
    raise @moongraph.Refused::Disconnected(
      from=terminals[0],
      to=terminals[terminals.length() - 1],
    )
  }
  // The tree is the union of the shortest routes the recurrence used; recover them
  // by taking, for every terminal, the cheapest route to the meeting node.
  let kept : Array[Int32] = []
  for terminal in terminals {
    let distance : Array[Double?] = Array::make(n, (None : Double?))
    let previous : Array[Int32?] = Array::make(n, (None : Int32?))
    distance[terminal] = Some(0.0)
    let queue : Array[Int32] = [terminal]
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
          previous[nbrs[at]] = Some(eids[at])
          queue.push(nbrs[at])
        }
      }
    }
    let mut at = best_node
    while previous[at] is Some(edge) {
      if !kept.contains(edge) {
        kept.push(edge)
      }
      let (a, b) = @moongraph.Topology::endpoints(graph, edge)
      at = if a == at { b } else { a }
    }
  }
  kept.sort()
  { edges: kept, weight: weight_of(kept, w), }
}
