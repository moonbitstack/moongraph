// Matchings, assignments and edge covers.

///|
/// A maximal matching: no two pairs share a node and no further pair can be added.
///
/// Built by taking the edges in number order and keeping the ones whose endpoints are
/// both free, which is O(E) and gives the same answer every run.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   let m = @matching.matching_maximal(g)
///   assert_eq(m.pairs, [(0, 1)])
/// }
/// ```
pub fn[G : @moongraph.Topology] matching_maximal(
  graph : G,
) -> @moongraph.Matching {
  let n = @moongraph.Topology::node_count(graph)
  let taken : Array[Bool] = Array::make(n, false)
  let pairs : Array[(Int32, Int32)] = []
  for node in 0..<n {
    if taken[node] {
      continue
    }
    let nbrs = @moongraph.Topology::neighbors(graph, node)
    let eids = @moongraph.Topology::incident(graph, node)
    for at in 0..<eids.length() {
      let other = nbrs[at]
      if other != node && !taken[other] {
        taken[node] = true
        taken[other] = true
        pairs.push(
          (
            if node < other {
              node
            } else {
              other
            },
            if node < other {
              other
            } else {
              node
            },
          ),
        )
        break
      }
    }
  }
  { pairs, weight: pairs.length().to_double(), }
}

///|
/// A matching of the largest number of pairs, by Edmonds' blossom walk.
///
/// The walk is the general one: it handles an odd cycle by contracting it, which is
/// what separates a matching on a general graph from one on a bipartite graph.
pub fn[G : @moongraph.Topology] matching_maximum(
  graph : G,
  weight? : (Int32) -> Double,
) -> @moongraph.Matching {
  let n = @moongraph.Topology::node_count(graph)
  let mate : Array[Int32] = Array::make(n, -1)
  let adjacency : Array[Array[Int32]] = Array::makei(n, fn(_) {
    ([] : Array[Int32])
  })
  for node in 0..<n {
    for nbr in @internal.distinct_neighbors(graph, node) {
      if nbr != node {
        adjacency[node].push(nbr)
      }
    }
  }
  for node in 0..<n {
    if mate[node] < 0 {
      augment(node, mate, adjacency) |> ignore
    }
  }
  let pairs : Array[(Int32, Int32)] = []
  let mut total = 0.0
  for node in 0..<n {
    let other = mate[node]
    if other > node {
      pairs.push((node, other))
      total = total + pair_weight(graph, node, other, weight)
    }
  }
  { pairs, weight: total, }
}

///|
/// The weight of the cheapest edge between a matched pair.
fn[G : @moongraph.Topology] pair_weight(
  graph : G,
  a : Int32,
  b : Int32,
  weight : ((Int32) -> Double)?,
) -> Double {
  match weight {
    None => 1.0
    Some(w) =>
      match @internal.cheapest(graph, a, b, w) {
        Some(edge) => w(edge)
        None => 0.0
      }
  }
}

///|
/// One augmenting walk from a free node, contracting odd cycles as they appear.
fn augment(
  root : Int32,
  mate : Array[Int32],
  adjacency : Array[Array[Int32]],
) -> Bool {
  let n = mate.length()
  let parent : Array[Int32] = Array::make(n, -1)
  let base : Array[Int32] = Array::makei(n, fn(i) { i })
  let used : Array[Bool] = Array::make(n, false)
  let blossom : Array[Bool] = Array::make(n, false)
  let queue : Array[Int32] = [root]
  used[root] = true
  let mut head = 0
  let mut endpoint = -1
  while head < queue.length() && endpoint < 0 {
    let node = queue[head]
    head = head + 1
    for nbr in adjacency[node] {
      if base[node] == base[nbr] || mate[node] == nbr {
        continue
      }
      if nbr == root || (mate[nbr] >= 0 && parent[mate[nbr]] >= 0) {
        // An odd cycle: contract it and carry on from the contracted node.
        let current = lca(node, nbr, parent, base, mate)
        blossom.fill(false)
        mark_blossom(current, node, parent, base, mate, blossom)
        mark_blossom(current, nbr, parent, base, mate, blossom)
        for at in 0..<n {
          if blossom[base[at]] {
            base[at] = current
            if !used[at] {
              used[at] = true
              queue.push(at)
            }
          }
        }
      } else if parent[nbr] < 0 {
        parent[nbr] = node
        if mate[nbr] < 0 {
          endpoint = nbr
          break
        }
        used[mate[nbr]] = true
        queue.push(mate[nbr])
      }
    }
  }
  if endpoint < 0 {
    return false
  }
  // Flip the matching along the route we found.
  let mut at = endpoint
  while at >= 0 {
    let back = parent[at]
    if back < 0 {
      break
    }
    let next = mate[back]
    mate[at] = back
    mate[back] = at
    at = next
  }
  true
}

///|
/// The lowest common ancestor of two nodes in the alternate tree, following the base
/// of each node so a contracted blossom counts as one.
fn lca(
  a : Int32,
  b : Int32,
  parent : Array[Int32],
  base : Array[Int32],
  mate : Array[Int32],
) -> Int32 {
  let seen : Array[Bool] = Array::make(parent.length(), false)
  let mut left = a
  let mut steps = 0
  while steps <= parent.length() {
    left = base[left]
    seen[left] = true
    if mate[left] < 0 {
      break
    }
    left = parent[mate[left]]
    if left < 0 {
      break
    }
    steps = steps + 1
  }
  let mut right = b
  let mut steps2 = 0
  while steps2 <= parent.length() {
    right = base[right]
    if seen[right] {
      return right
    }
    if mate[right] < 0 || parent[mate[right]] < 0 {
      break
    }
    right = parent[mate[right]]
    steps2 = steps2 + 1
  }
  right
}

///|
/// Marks the nodes of the blossom from a node up to its base.
fn mark_blossom(
  current : Int32,
  node : Int32,
  parent : Array[Int32],
  base : Array[Int32],
  mate : Array[Int32],
  blossom : Array[Bool],
) -> Unit {
  let mut at = node
  let mut steps = 0
  while base[at] != current && steps <= parent.length() {
    blossom[base[at]] = true
    blossom[base[mate[at]]] = true
    if parent[mate[at]] < 0 {
      break
    }
    at = parent[mate[at]]
    steps = steps + 1
  }
}

///|
/// The matching of a bipartite graph, by the augmenting walk of König's theorem.
///
/// Refuses `NotA` when the graph does not have two colours, because the walk assumes
/// it does and would otherwise return a smaller matching without saying so.
pub fn[G : @moongraph.Topology] matching_bipartite(
  graph : G,
  weight? : (Int32) -> Double,
) -> @moongraph.Matching raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  let side = bipartition(graph)
  match side {
    None =>
      raise @moongraph.Refused::NotA(
        kind="bipartite",
        what="the graph has an odd cycle",
      )
    Some(colour) =>
      match weight {
        None => {
          let mate : Array[Int32] = Array::make(n, -1)
          let adjacency : Array[Array[Int32]] = Array::makei(n, fn(_) {
            ([] : Array[Int32])
          })
          for node in 0..<n {
            for nbr in @internal.distinct_neighbors(graph, node) {
              if colour[node] == 0 && colour[nbr] == 1 {
                adjacency[node].push(nbr)
              }
            }
          }
          for node in 0..<n {
            if colour[node] == 0 && mate[node] < 0 {
              augment_bipartite(node, adjacency, mate, Array::make(n, false))
              |> ignore
            }
          }
          collect(n, mate, graph, None)
        }
        Some(w) => assignment_on(graph, colour, w)
      }
  }
}

///|
/// One augmenting walk that only moves from the left side to the right.
fn augment_bipartite(
  node : Int32,
  adjacency : Array[Array[Int32]],
  mate : Array[Int32],
  seen : Array[Bool],
) -> Bool {
  for nbr in adjacency[node] {
    if seen[nbr] {
      continue
    }
    seen[nbr] = true
    if mate[nbr] < 0 || augment_bipartite(mate[nbr], adjacency, mate, seen) {
      mate[nbr] = node
      mate[node] = nbr
      return true
    }
  }
  false
}

///|
/// A two-colouring of the graph, or `None` when an odd cycle makes one impossible.
pub fn[G : @moongraph.Topology] bipartition(graph : G) -> Array[Int32]? {
  let n = @moongraph.Topology::node_count(graph)
  let colour : Array[Int32] = Array::make(n, -1)
  for start in 0..<n {
    if colour[start] >= 0 {
      continue
    }
    colour[start] = 0
    let queue : Array[Int32] = [start]
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      for nbr in @moongraph.Topology::neighbors(graph, node) {
        if nbr == node {
          return None
        }
        if colour[nbr] < 0 {
          colour[nbr] = 1 - colour[node]
          queue.push(nbr)
        } else if colour[nbr] == colour[node] {
          return None
        }
      }
    }
  }
  Some(colour)
}
