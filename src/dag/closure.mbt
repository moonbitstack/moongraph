///|
/// The nodes that reach `node`, ascending, itself excluded.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] ancestors(
  graph : G,
  node : Int32,
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Int32] = []
  if node < 0 || node >= n {
    return out
  }
  let seen : Array[Bool] = Array::make(n, false)
  seen[node] = true
  let queue : Array[Int32] = [node]
  let mut head = 0
  while head < queue.length() {
    let at = queue[head]
    head = head + 1
    for (nbr, _) in @internal.in_edges(graph, at) {
      if !seen[nbr] {
        seen[nbr] = true
        queue.push(nbr)
      }
    }
  }
  for other in 0..<n {
    if other != node && seen[other] {
      out.push(other)
    }
  }
  out
}

///|
/// The nodes `node` reaches, ascending, itself excluded.
pub fn[G : @moongraph.Topology] descendants(
  graph : G,
  node : Int32,
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Int32] = []
  if node < 0 || node >= n {
    return out
  }
  let seen : Array[Bool] = Array::make(n, false)
  seen[node] = true
  let queue : Array[Int32] = [node]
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
  for other in 0..<n {
    if other != node && seen[other] {
      out.push(other)
    }
  }
  out
}

///|
/// The reachability matrix: `closure[from][to]` is true when an edge or a chain of
/// them joins the two. A node reaches itself. Uses 64-bit word-packed bitset DP in
/// reverse topological order on DAGs, falling back to BFS when a cycle exists.
pub fn[G : @moongraph.Topology] transitive_closure(
  graph : G,
) -> Array[Array[Bool]] {
  let n = @moongraph.Topology::node_count(graph)
  let ni = n.to_int()
  let words = (ni + 63) / 64
  if ni > 0 &&
    (Some(topological_order(graph)) catch { _ => None }) is Some(order) {
    let bits : Array[UInt64] = Array::make(ni * words, 0UL)
    let mut k = order.length() - 1
    while k >= 0 {
      let u = order[k].to_int()
      k = k - 1
      let u_off = u * words
      bits[u_off + u / 64] = bits[u_off + u / 64] | (1UL << (u % 64))
      for nbr in graph.neighbors(u) {
        let v_off = nbr.to_int() * words
        for w = 0; w < words; w = w + 1 {
          bits[u_off + w] = bits[u_off + w] | bits[v_off + w]
        }
      }
    }
    return Array::makei(ni, fn(i) {
      let off = i * words
      Array::makei(ni, fn(j) { (bits[off + j / 64] & (1UL << (j % 64))) != 0UL })
    })
  }
  let closure : Array[Array[Bool]] = Array::makei(n, fn(_) {
    Array::make(n, false)
  })
  for node in 0..<n {
    closure[node][node] = true
    let queue : Array[Int32] = [node]
    let mut head = 0
    while head < queue.length() {
      let at = queue[head]
      head = head + 1
      for nbr in graph.neighbors(at) {
        if !closure[node][nbr] {
          closure[node][nbr] = true
          queue.push(nbr)
        }
      }
    }
  }
  closure
}

///|
/// The edges that no other route makes redundant, as `(from, to)` pairs.
///
/// Every edge that skips over a longer route is dropped, so the result has the same
/// reachability as the input with as few edges as possible.
pub fn[G : @moongraph.Topology] transitive_reduction(
  graph : G,
) -> Array[(Int32, Int32)] {
  let n = @moongraph.Topology::node_count(graph)
  let keep : Array[(Int32, Int32)] = []
  for node in 0..<n {
    let direct = @internal.distinct_neighbors(graph, node)
    for target in direct {
      // Reachable from `node` without using the direct edge?
      let seen : Array[Bool] = Array::make(n, false)
      seen[node] = true
      let queue : Array[Int32] = [node]
      let mut head = 0
      let mut bypass = false
      while head < queue.length() && !bypass {
        let at = queue[head]
        head = head + 1
        for nbr in graph.neighbors(at) {
          if at == node && nbr == target {
            continue
          }
          if nbr == target {
            bypass = true
            break
          }
          if !seen[nbr] {
            seen[nbr] = true
            queue.push(nbr)
          }
        }
      }
      if !bypass {
        keep.push((node, target))
      }
    }
  }
  keep
}

///|
/// A longest route in the graph, as node numbers, by relaxing in topological order.
///
/// Refuses `Cycle`, because a cycle has no longest route: it can be walked again
/// and again. The route reported is the cheapest in the sense that among equally
/// long routes the one through the smaller node numbers wins.
pub fn[G : @moongraph.Topology] longest_path(
  graph : G,
  weight? : (Int32) -> Double,
) -> Array[Int32] raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let order = topological_order(graph)
  let n = @moongraph.Topology::node_count(graph)
  let best : Array[Double?] = Array::make(n, (None : Double?))
  let from : Array[Int32?] = Array::make(n, (None : Int32?))
  for node in order {
    if best[node] is None {
      best[node] = Some(0.0)
    }
    let base = best[node].unwrap()
    let nbrs = graph.neighbors(node)
    let eids = graph.incident(node)
    for at in 0..<eids.length() {
      let next = base + w(eids[at])
      let better = match best[nbrs[at]] {
        Some(old) => next > old
        None => true
      }
      if better {
        best[nbrs[at]] = Some(next)
        from[nbrs[at]] = Some(node)
      }
    }
  }
  let mut end = -1
  let mut longest = 0.0
  for node in 0..<n {
    match best[node] {
      Some(score) =>
        if end < 0 || score > longest {
          longest = score
          end = node
        }
      None => ()
    }
  }
  if end < 0 {
    return []
  }
  let route : Array[Int32] = [end]
  let mut at = end
  while from[at] is Some(back) {
    route.push(back)
    at = back
  }
  route.rev_in_place()
  route
}

///|
/// The weight of the longest route.
pub fn[G : @moongraph.Topology] longest_path_length(
  graph : G,
  weight? : (Int32) -> Double,
) -> Double raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let route = longest_path(graph, weight=w)
  let mut total = 0.0
  for i in 1..<route.length() {
    let mut best = 0.0
    let mut found = false
    let nbrs = graph.neighbors(route[i - 1])
    let eids = graph.incident(route[i - 1])
    for at in 0..<eids.length() {
      if nbrs[at] == route[i] && (!found || w(eids[at]) > best) {
        best = w(eids[at])
        found = true
      }
    }
    total = total + best
  }
  total
}

///|
/// The maximal antichains of the reachability order: sets of nodes no two of which
/// are comparable.
///
/// A generation of `topological_generations` is one of these, and every maximal
/// antichain falls out of one cut of the order.
pub fn[G : @moongraph.Topology] antichains(graph : G) -> Array[Array[Int32]] {
  let n = @moongraph.Topology::node_count(graph)
  let closure = transitive_closure(graph)
  // A maximal antichain is the set of nodes at one frontier: take each node, and
  // keep every node that is not comparable with it.
  let out : Array[Array[Int32]] = []
  for seed in 0..<n {
    let group : Array[Int32] = [seed]
    for other in 0..<n {
      if other == seed {
        continue
      }
      let mut comparable = false
      for picked in group {
        if closure[picked][other] || closure[other][picked] {
          comparable = true
          break
        }
      }
      if !comparable {
        group.push(other)
      }
    }
    group.sort()
    let mut maximal = true
    for other in 0..<n {
      if !group.contains(other) {
        let mut fits = true
        for picked in group {
          if closure[picked][other] || closure[other][picked] {
            fits = false
            break
          }
        }
        if fits {
          maximal = false
          break
        }
      }
    }
    if maximal && !out.contains(group) {
      out.push(group)
    }
  }
  out
}

///|
/// Whether the lengths of the cycles in the graph have no common divisor above one.
///
/// A walk that can return at any of several lengths in step can reach every
/// sufficiently long position; when every cycle length shares a factor, it can only
/// reach one residue class.
pub fn[G : @moongraph.Topology] is_aperiodic(graph : G) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    return true
  }
  let level : Array[Int32] = Array::make(n, -1)
  level[0] = 0
  let queue : Array[Int32] = [0]
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    for nbr in graph.neighbors(node) {
      if level[nbr] < 0 {
        level[nbr] = level[node] + 1
        queue.push(nbr)
      }
    }
  }
  let mut divisor = 0
  for node in 0..<n {
    if level[node] < 0 {
      continue
    }
    let nbrs = graph.neighbors(node)
    for at in 0..<nbrs.length() {
      if level[nbrs[at]] >= 0 {
        let step = level[node] + 1 - level[nbrs[at]]
        divisor = gcd(divisor, if step < 0 { -step } else { step })
      }
    }
  }
  divisor == 1
}

///|
fn gcd(a : Int32, b : Int32) -> Int32 {
  if b == 0 {
    a
  } else {
    gcd(b, a % b)
  }
}

///|
/// The nodes that sit at the head of a fork: two incoming edges from nodes that are
/// not themselves joined.
///
/// These are the collision points a causal graph shows, and the reason a
/// correlation appears where the graph has none.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] colliders(
  graph : G,
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Int32] = []
  for node in 0..<n {
    let parents = @internal.in_edges(graph, node)
    if parents.length() < 2 {
      continue
    }
    let mut fork = false
    for i in 0..<parents.length() {
      for j in (i + 1)..<parents.length() {
        let a = parents[i].0
        let b = parents[j].0
        let mut joined = false
        for nbr in @moongraph.Topology::neighbors(graph, a) {
          if nbr == b {
            joined = true
            break
          }
        }
        if !joined {
          fork = true
          break
        }
      }
      if fork {
        break
      }
    }
    if fork {
      out.push(node)
    }
  }
  out
}
