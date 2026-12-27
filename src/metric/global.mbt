// Size, distance, clustering and similarity.

///|
/// How many of the possible edges are present: 0 for an empty graph, 1 for a complete
/// one.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2), (2, 0)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   assert_eq(@metric.density(g), 1.0)
/// }
/// ```
pub fn[G : @moongraph.Topology] density(graph : G) -> Double {
  let n = @moongraph.Topology::node_count(graph)
  if n < 2 {
    return 0.0
  }
  let m = distinct_edge_count(graph)
  let possible = if @moongraph.Topology::directed(graph) {
    n * (n - 1)
  } else {
    n * (n - 1) / 2
  }
  m.to_double() / possible.to_double()
}

///|
/// How many edges there are, counting a pair once however many parallel edges join it.
pub fn[G : @moongraph.Topology] distinct_edge_count(graph : G) -> Int32 {
  let n = @moongraph.Topology::node_count(graph)
  let mut total = 0
  for node in 0..<n {
    for nbr in @internal.distinct_neighbors(graph, node) {
      if @moongraph.Topology::directed(graph) || node < nbr {
        total = total + 1
      }
      if @moongraph.Topology::directed(graph) && node == nbr {
        // A self-loop is one edge, not two.
        ()
      }
    }
  }
  total
}

///|
/// The number of edges out of each node.
pub fn[G : @moongraph.Topology] degree(graph : G) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Int32] = []
  for node in 0..<n {
    out.push(@moongraph.Topology::incident(graph, node).length())
  }
  out
}

///|
/// The number of edges into each node.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] in_degree(
  graph : G,
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Int32] = []
  for node in 0..<n {
    out.push(@moongraph.Inbound::in_incident(graph, node).length())
  }
  out
}

///|
/// The number of edges on each node, both directions together.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] total_degree(
  graph : G,
) -> Array[Int32] {
  let outs = degree(graph)
  let ins = in_degree(graph)
  for node in 0..<outs.length() {
    outs[node] = outs[node] + ins[node]
  }
  outs
}

///|
/// How many nodes have each degree, from 0 up to the largest.
pub fn[G : @moongraph.Topology] degree_histogram(graph : G) -> Array[Int32] {
  let degrees = degree(graph)
  let mut highest = 0
  for value in degrees {
    if value > highest {
      highest = value
    }
  }
  let out : Array[Int32] = Array::make(highest + 1, 0)
  for value in degrees {
    out[value] = out[value] + 1
  }
  out
}

///|
/// The number of hops from `node` to its furthest node.
pub fn[G : @moongraph.Topology] eccentricity(graph : G, node : Int32) -> Int32 {
  let n = @moongraph.Topology::node_count(graph)
  if node < 0 || node >= n {
    return 0
  }
  let depth : Array[Int32] = Array::make(n, -1)
  depth[node] = 0
  let queue : Array[Int32] = [node]
  let mut head = 0
  while head < queue.length() {
    let at = queue[head]
    head = head + 1
    for nbr in @moongraph.Topology::neighbors(graph, at) {
      if depth[nbr] < 0 {
        depth[nbr] = depth[at] + 1
        queue.push(nbr)
      }
    }
  }
  let mut worst = 0
  for at in 0..<n {
    if depth[at] > worst {
      worst = depth[at]
    }
  }
  worst
}

///|
/// The largest eccentricity: the longest shortest route.
pub fn[G : @moongraph.Topology] diameter(graph : G) -> Int32 {
  if !connected_ignoring_direction(graph) {
    return 0
  }
  let mut best = 0
  for node in 0..<@moongraph.Topology::node_count(graph) {
    let reach = eccentricity(graph, node)
    if reach > best {
      best = reach
    }
  }
  best
}

///|
/// The smallest eccentricity: the best node to stand at.
pub fn[G : @moongraph.Topology] radius(graph : G) -> Int32 {
  if !connected_ignoring_direction(graph) {
    return 0
  }
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    return 0
  }
  let mut best = eccentricity(graph, 0)
  for node in 1..<n {
    let reach = eccentricity(graph, node)
    if reach < best {
      best = reach
    }
  }
  best
}

///|
/// Whether every node can be reached from every other when direction is ignored.
fn[G : @moongraph.Topology] connected_ignoring_direction(graph : G) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  if n <= 1 {
    return true
  }
  let seen : Array[Bool] = Array::make(n, false)
  let queue : Array[Int32] = [0]
  seen[0] = true
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if !seen[nbr] {
        seen[nbr] = true
        queue.push(nbr)
      }
    }
  }
  queue.length() == n
}

///|
/// The nodes at the diameter: the ends of the longest shortest route.
pub fn[G : @moongraph.Topology] periphery(graph : G) -> Array[Int32] {
  let far = diameter(graph)
  let out : Array[Int32] = []
  for node in 0..<@moongraph.Topology::node_count(graph) {
    if eccentricity(graph, node) == far {
      out.push(node)
    }
  }
  out
}

///|
/// The nodes at the radius: the middle of the graph.
pub fn[G : @moongraph.Topology] center(graph : G) -> Array[Int32] {
  let near = radius(graph)
  let out : Array[Int32] = []
  for node in 0..<@moongraph.Topology::node_count(graph) {
    if eccentricity(graph, node) == near {
      out.push(node)
    }
  }
  out
}

///|
/// The fraction of edges that point both ways, over the edges a directed graph has.
pub fn[G : @moongraph.Topology] reciprocity(graph : G) -> Double {
  let n = @moongraph.Topology::node_count(graph)
  let mut forward = 0
  let mut mutual = 0
  for node in 0..<n {
    for nbr in @internal.distinct_neighbors(graph, node) {
      if node < nbr || node == nbr {
        forward = forward + 1
        if @internal.adjacent(graph, nbr, node) {
          mutual = mutual + 1
        }
      }
    }
  }
  if forward == 0 {
    return 0.0
  }
  mutual.to_double() / forward.to_double()
}

///|
/// How well the edges between two groups explain themselves: the edge weight inside each
/// group compared with what a random rewiring would give.
pub fn[G : @moongraph.Topology] modularity(
  graph : G,
  partition : @moongraph.Partition,
) -> Double {
  let n = @moongraph.Topology::node_count(graph)
  let m = @moongraph.Topology::edge_count(graph)
  if m == 0 {
    return 0.0
  }
  let degrees = total_degree_undirected(graph)
  let inside : Array[Double] = Array::make(partition.count, 0.0)
  let totals : Array[Double] = Array::make(partition.count, 0.0)
  for node in 0..<n {
    let group = partition.label[node]
    if group < 0 || group >= partition.count {
      continue
    }
    totals[group] = totals[group] + degrees[node].to_double()
  }
  for edge in 0..<@moongraph.Topology::edge_count(graph) {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a >= 0 &&
      b >= 0 &&
      a < n &&
      b < n &&
      partition.label[a] == partition.label[b] {
      inside[partition.label[a]] = inside[partition.label[a]] + 1.0
    }
  }
  let scale = 2.0 * m.to_double()
  let mut total = 0.0
  for group in 0..<partition.count {
    total = total +
      inside[group] / m.to_double() -
      totals[group] / scale * (totals[group] / scale)
  }
  total
}

///|
/// The degree of each node when every edge is read as undirected, a self-loop counting
/// twice.
fn[G : @moongraph.Topology] total_degree_undirected(graph : G) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Int32] = Array::make(n, 0)
  for edge in 0..<@moongraph.Topology::edge_count(graph) {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a >= 0 && a < n {
      out[a] = out[a] + 1
    }
    if b >= 0 && b < n {
      out[b] = out[b] + 1
    }
  }
  out
}

///|
/// How well the graph moves information: the mean of one over the shortest route between
/// every pair.
pub fn[G : @moongraph.Topology] efficiency(graph : G) -> Double {
  let n = @moongraph.Topology::node_count(graph)
  if n < 2 {
    return 0.0
  }
  let mut total = 0.0
  for start in 0..<n {
    let depth : Array[Int32] = Array::make(n, -1)
    depth[start] = 0
    let queue : Array[Int32] = [start]
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      for nbr in @moongraph.Topology::neighbors(graph, node) {
        if depth[nbr] < 0 {
          depth[nbr] = depth[node] + 1
          queue.push(nbr)
        }
      }
    }
    for other in 0..<n {
      if other != start && depth[other] > 0 {
        total = total + 1.0 / depth[other].to_double()
      }
    }
  }
  total / (n * (n - 1)).to_double()
}

///|
/// The degree correlation: whether nodes of like degree prefer each other.
///
/// 1 means high-degree nodes join high-degree ones, -1 the opposite, 0 no preference.
pub fn[G : @moongraph.Topology] assortativity(graph : G) -> Double {
  let n = @moongraph.Topology::node_count(graph)
  let degrees = total_degree_undirected(graph)
  let left : Array[Double] = []
  let right : Array[Double] = []
  for edge in 0..<@moongraph.Topology::edge_count(graph) {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a >= 0 && b >= 0 && a < n && b < n && a != b {
      left.push(degrees[a].to_double())
      right.push(degrees[b].to_double())
    }
  }
  if left.length() == 0 {
    return 0.0
  }
  let mean_left = mean(left)
  let mean_right = mean(right)
  let mut covariance = 0.0
  let mut variance_left = 0.0
  let mut variance_right = 0.0
  for i in 0..<left.length() {
    covariance = covariance + (left[i] - mean_left) * (right[i] - mean_right)
    variance_left = variance_left +
      (left[i] - mean_left) * (left[i] - mean_left)
    variance_right = variance_right +
      (right[i] - mean_right) * (right[i] - mean_right)
  }
  let denominator = square_root(variance_left * variance_right)
  if denominator == 0.0 {
    0.0
  } else {
    covariance / denominator
  }
}
