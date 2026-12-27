///|
/// Whether a node has no edges.
pub fn[G : @moongraph.Topology] is_isolate(graph : G, node : Int32) -> Bool {
  @moongraph.Topology::neighbors(graph, node).length() == 0
}

///|
/// The nodes with no edges, ascending.
pub fn[G : @moongraph.Topology] isolates(graph : G) -> Array[Int32] {
  let out : Array[Int32] = []
  for node in 0..<@moongraph.Topology::node_count(graph) {
    if is_isolate(graph, node) {
      out.push(node)
    }
  }
  out
}

///|
/// Whether every node has the same degree.
pub fn[G : @moongraph.Topology] is_regular(graph : G) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    return true
  }
  let first = @moongraph.Topology::neighbors(graph, 0).length()
  for node in 1..<n {
    if @moongraph.Topology::neighbors(graph, node).length() != first {
      return false
    }
  }
  true
}

///|
/// Whether every pair of nodes has exactly one edge, in one direction or the other.
pub fn[G : @moongraph.Topology] is_tournament(graph : G) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    return true
  }
  if @moongraph.Topology::edge_count(graph) != n * (n - 1) / 2 {
    return false
  }
  for a in 0..<n {
    for b in (a + 1)..<n {
      let joined = @internal.adjacent(graph, a, b) ||
        @internal.adjacent(graph, b, a)
      if !joined {
        return false
      }
    }
  }
  true
}

///|
/// The out-degree of each node, without the self-loops a tournament cannot have.
pub fn[G : @moongraph.Topology] score_sequence(graph : G) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Int32] = []
  for node in 0..<n {
    let mut score = 0
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if nbr != node {
        score = score + 1
      }
    }
    out.push(score)
  }
  out
}

///|
/// Whether the graph is a threshold graph: one that can be built by adding isolated
/// nodes and dominating nodes one at a time.
pub fn[G : @moongraph.Topology] is_threshold(graph : G) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  let degree : Array[Int32] = Array::make(n, 0)
  let alive : Array[Bool] = Array::make(n, true)
  for node in 0..<n {
    degree[node] = @moongraph.Topology::neighbors(graph, node).length()
  }
  let mut left = n
  while left > 0 {
    let mut lowest = -1
    let mut highest = -1
    for node in 0..<n {
      if !alive[node] {
        continue
      }
      if highest < 0 || degree[node] > degree[highest] {
        highest = node
      }
      if lowest < 0 || degree[node] < degree[lowest] {
        lowest = node
      }
    }
    if lowest < 0 || highest < 0 {
      break
    }
    if degree[lowest] == 0 {
      alive[lowest] = false
      left = left - 1
    } else if degree[highest] == left - 1 {
      alive[highest] = false
      left = left - 1
      for nbr in @moongraph.Topology::neighbors(graph, highest) {
        if alive[nbr] && nbr != highest {
          degree[nbr] = degree[nbr] - 1
        }
      }
    } else {
      return false
    }
  }
  true
}

///|
/// Whether any two non-adjacent nodes have the same number of common neighbours.
pub fn[G : @moongraph.Topology] is_distance_regular(graph : G) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  let distance = all_pair_hops(graph)
  // For every pair, the count of common neighbours must depend only on the distance.
  let seen : Array[Array[Int32]] = Array::makei(0, fn(_) { ([] : Array[Int32]) })
  ignore(seen)
  for a in 0..<n {
    for b in (a + 1)..<n {
      let step = distance[a][b]
      if step < 0 {
        continue
      }
      let common = common_neighbours(graph, a, b)
      let mut matches = 0
      for c in 0..<n {
        for d in (c + 1)..<n {
          if distance[c][d] == step && common_neighbours(graph, c, d) == common {
            matches = matches + 1
          }
        }
      }
      if matches == 0 {
        return false
      }
    }
  }
  true
}

///|
fn[G : @moongraph.Topology] common_neighbours(
  graph : G,
  a : Int32,
  b : Int32,
) -> Int32 {
  let left = @internal.distinct_neighbors(graph, a)
  let right = @internal.distinct_neighbors(graph, b)
  let mut count = 0
  for node in left {
    if right.contains(node) {
      count = count + 1
    }
  }
  count
}

///|
fn[G : @moongraph.Topology] all_pair_hops(graph : G) -> Array[Array[Int32]] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Array[Int32]] = Array::makei(n, fn(_) { Array::make(n, -1) })
  for start in 0..<n {
    out[start][start] = 0
    let queue : Array[Int32] = [start]
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      for nbr in @moongraph.Topology::neighbors(graph, node) {
        if out[start][nbr] < 0 {
          out[start][nbr] = out[start][node] + 1
          queue.push(nbr)
        }
      }
    }
  }
  out
}

///|
/// Whether the graph has no four nodes that induce exactly two edges with nothing else.
pub fn[G : @moongraph.Topology] is_at_free(graph : G) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  for a in 0..<n {
    for b in (a + 1)..<n {
      for c in (b + 1)..<n {
        for d in (c + 1)..<n {
          let nodes = [a, b, c, d]
          let mut edges = 0
          for i in 0..<4 {
            for j in (i + 1)..<4 {
              if @internal.adjacent(graph, nodes[i], nodes[j]) {
                edges = edges + 1
              }
            }
          }
          // Two edges on four nodes are disjoint exactly when they form a matching.
          if edges == 2 {
            let mut pairs = 0
            for i in 0..<4 {
              for j in (i + 1)..<4 {
                if @internal.adjacent(graph, nodes[i], nodes[j]) {
                  pairs = pairs + 1
                }
              }
            }
            if pairs == 2 {
              let a_joined = @internal.adjacent(graph, a, b) ||
                @internal.adjacent(graph, a, c) ||
                @internal.adjacent(graph, a, d)
              let b_joined = @internal.adjacent(graph, a, b) ||
                @internal.adjacent(graph, b, c) ||
                @internal.adjacent(graph, b, d)
              if !a_joined || !b_joined {
                return false
              }
            }
          }
        }
      }
    }
  }
  true
}
