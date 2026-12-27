///|
/// The core number of each node: the largest `k` such that the node lies in a subgraph
/// where every node has at least `k` neighbours inside it.
pub fn[G : @moongraph.Topology] core_numbers(graph : G) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let degree : Array[Int32] = Array::make(n, 0)
  for node in 0..<n {
    degree[node] = @internal.distinct_neighbors(graph, node).length()
  }
  let removed : Array[Bool] = Array::make(n, false)
  let core : Array[Int32] = Array::make(n, 0)
  for _ in 0..<n {
    let mut pick = -1
    for node in 0..<n {
      if !removed[node] && (pick < 0 || degree[node] < degree[pick]) {
        pick = node
      }
    }
    if pick < 0 {
      break
    }
    removed[pick] = true
    core[pick] = degree[pick]
    for nbr in @internal.distinct_neighbors(graph, pick) {
      if !removed[nbr] && degree[nbr] > degree[pick] {
        degree[nbr] = degree[nbr] - 1
      }
    }
  }
  core
}

///|
/// The nodes of the `k`-core: the largest subgraph where every node has at least `k`
/// neighbours inside it.
pub fn[G : @moongraph.Topology] k_core(graph : G, k : Int32) -> Array[Int32] {
  let core = core_numbers(graph)
  let out : Array[Int32] = []
  for node in 0..<core.length() {
    if core[node] >= k {
      out.push(node)
    }
  }
  out
}

///|
/// The nodes of the `k`-shell: in the `k`-core but not in the `k+1`-core.
pub fn[G : @moongraph.Topology] k_shell(graph : G, k : Int32) -> Array[Int32] {
  let core = core_numbers(graph)
  let out : Array[Int32] = []
  for node in 0..<core.length() {
    if core[node] == k {
      out.push(node)
    }
  }
  out
}

///|
/// The nodes of the `k`-truss: the largest subgraph in which every edge lies in at
/// least `k - 2` triangles inside it.
///
/// The peeling is iterative: take out an edge that is not in enough triangles, and
/// every triangle it closed takes one triangle away from the two edges it closed it
/// with, so support is kept up to date rather than counted once.
pub fn[G : @moongraph.Topology] k_truss(graph : G, k : Int32) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  if k < 3 {
    return Array::makei(n, fn(i) { i })
  }
  let total = @moongraph.Topology::edge_count(graph)
  let ends : Array[(Int32, Int32)] = Array::make(total, (-1, -1))
  let alive : Array[Bool] = Array::make(total, false)
  let adjacency : Array[Array[(Int32, Int32)]] = Array::makei(n, fn(_) {
    ([] : Array[(Int32, Int32)])
  })
  for edge in 0..<total {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a < 0 || b < 0 || a >= n || b >= n || a == b {
      continue
    }
    ends[edge] = (a, b)
    alive[edge] = true
    adjacency[a].push((b, edge))
    adjacency[b].push((a, edge))
  }
  for node in 0..<n {
    adjacency[node].sort_by(fn(x, y) { x.0 - y.0 })
  }
  // The support of an edge is how many nodes are adjacent to both of its ends.
  let support : Array[Int32] = Array::make(total, 0)
  for edge in 0..<total {
    if alive[edge] {
      let (a, b) = ends[edge]
      support[edge] = common_nodes(adjacency[a], adjacency[b]).length()
    }
  }
  let queue : Array[Int32] = []
  for edge in 0..<total {
    if alive[edge] && support[edge] < k - 2 {
      queue.push(edge)
    }
  }
  let mut head = 0
  while head < queue.length() {
    let edge = queue[head]
    head = head + 1
    if !alive[edge] || support[edge] >= k - 2 {
      continue
    }
    alive[edge] = false
    let (a, b) = ends[edge]
    let from_a = adjacency[a]
    let from_b = adjacency[b]
    // The edge closed one triangle with each pair of edges running from its ends to
    // a shared neighbour, but only while both of those edges are still there: a
    // triangle that lost a side was already paid for when that side came out.
    for other in common_nodes(from_a, from_b) {
      let first = edge_between(from_a, other)
      let second = edge_between(from_b, other)
      if first >= 0 && second >= 0 && alive[first] && alive[second] {
        support[first] = support[first] - 1
        if support[first] < k - 2 {
          queue.push(first)
        }
        support[second] = support[second] - 1
        if support[second] < k - 2 {
          queue.push(second)
        }
      }
    }
  }
  let out : Array[Int32] = []
  for node in 0..<n {
    for at in 0..<adjacency[node].length() {
      if alive[adjacency[node][at].1] {
        out.push(node)
        break
      }
    }
  }
  out
}

///|
/// The nodes adjacent to both ends, given two adjacency lists sorted by neighbour.
fn common_nodes(
  left : Array[(Int32, Int32)],
  right : Array[(Int32, Int32)],
) -> Array[Int32] {
  let out : Array[Int32] = []
  let mut i = 0
  let mut j = 0
  while i < left.length() && j < right.length() {
    if left[i].0 < right[j].0 {
      i = i + 1
    } else if left[i].0 > right[j].0 {
      j = j + 1
    } else {
      let node = left[i].0
      if out.length() == 0 || out[out.length() - 1] != node {
        out.push(node)
      }
      i = i + 1
      j = j + 1
    }
  }
  out
}

///|
/// The number of the edge joining a node to one of its neighbours, or `-1`.
fn edge_between(around : Array[(Int32, Int32)], other : Int32) -> Int32 {
  let mut at = 0
  while at < around.length() && around[at].0 != other {
    at = at + 1
  }
  if at < around.length() {
    around[at].1
  } else {
    -1
  }
}

///|
/// The onion layer of each node: how many rounds of peeling it takes to strip the
/// graph down to it.
pub fn[G : @moongraph.Topology] onion_layers(graph : G) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let core = core_numbers(graph)
  let layer : Array[Int32] = Array::make(n, 0)
  let mut best = 0
  for node in 0..<n {
    if core[node] > best {
      best = core[node]
    }
  }
  for node in 0..<n {
    layer[node] = best - core[node]
  }
  layer
}
