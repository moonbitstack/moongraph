///|
/// Groups grown by local search on modularity: every node starts alone, moves to the group
/// that raises modularity most, and the groups are then treated as nodes and the walk
/// repeats.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2), (2, 0), (3, 4), (4, 5), (5, 3)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   let parts = @community.louvain(g)
///   assert_eq(parts.count, 2)
/// }
/// ```
pub fn[G : @moongraph.Topology] louvain(
  graph : G,
  resolution~ : Double = 1.0,
  rounds~ : Int32 = 8,
) -> @moongraph.Partition {
  let n = @moongraph.Topology::node_count(graph)
  let label : Array[Int32] = Array::makei(n, fn(i) { i })
  let mut count = n
  for _ in 0..<rounds {
    let moved = louvain_pass(graph, label, count, resolution)
    count = moved
    if count == 0 {
      break
    }
  }
  relabel(label, count)
}

///|
/// One pass: for each node, the group that raises modularity most, in place.
///
/// The gain is computed from the edges to each neighbouring group against the group's own
/// weight, which is what makes the pass linear in the edges per round.
fn[G : @moongraph.Topology] louvain_pass(
  graph : G,
  label : Array[Int32],
  count : Int32,
  resolution : Double,
) -> Int32 {
  let n = @moongraph.Topology::node_count(graph)
  let m = @moongraph.Topology::edge_count(graph)
  if m == 0 {
    return 0
  }
  let degrees = Array::make(n, 0)
  for edge in 0..<m {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a >= 0 && a < n {
      degrees[a] = degrees[a] + 1
    }
    if b >= 0 && b < n {
      degrees[b] = degrees[b] + 1
    }
  }
  let totals : Array[Int32] = Array::make(count, 0)
  for node in 0..<n {
    totals[label[node]] = totals[label[node]] + degrees[node]
  }
  let edges = m.to_double()
  let square = 2.0 * edges * edges
  for node in 0..<n {
    let current = label[node]
    // The node is taken out of its group before the gains are compared, so that staying
    // put is scored the same way as moving.
    totals[current] = totals[current] - degrees[node]
    let weights : Array[Int32] = Array::make(count, 0)
    for nbr in @internal.distinct_neighbors(graph, node) {
      if nbr != node {
        weights[label[nbr]] = weights[label[nbr]] + 1
      }
    }
    let mut best = current
    let mut best_gain = -1.0e18
    for group in 0..<count {
      let gain = weights[group].to_double() / edges -
        resolution *
        totals[group].to_double() *
        degrees[node].to_double() /
        square
      if gain > best_gain {
        best_gain = gain
        best = group
      }
    }
    totals[best] = totals[best] + degrees[node]
    label[node] = best
  }
  // A group that lost all its members is folded away by the relabelling at the end.
  compact(label, count)
}

///|
/// Renumbers the labels to a dense range and answers how many groups are left.
fn compact(label : Array[Int32], count : Int32) -> Int32 {
  let remap : Array[Int32] = Array::make(count, -1)
  let mut next = 0
  for node in 0..<label.length() {
    let group = label[node]
    if group >= 0 && group < count {
      if remap[group] < 0 {
        remap[group] = next
        next = next + 1
      }
      label[node] = remap[group]
    }
  }
  next
}

///|
/// The labels as they stand, with the count of distinct ones.
fn relabel(label : Array[Int32], count : Int32) -> @moongraph.Partition {
  let remap : Array[Int32] = Array::make(count, -1)
  let out : Array[Int32] = Array::make(label.length(), 0)
  let mut next = 0
  for node in 0..<label.length() {
    let group = label[node]
    if remap[group] < 0 {
      remap[group] = next
      next = next + 1
    }
    out[node] = remap[group]
  }
  { label: out, count: next, }
}

///|
/// Groups grown by the Leiden walk: local moving, then a refinement that cuts every
/// group into connected pieces, then a fold that treats those pieces as nodes.
///
/// The difference from `louvain` is the refinement. Louvain moves one node at a time
/// and can leave a group split in two, and a group held together only through another
/// group falls apart when that group moves away. Here a node only joins a piece that
/// one of its own neighbours is already in, and the graph is folded along those pieces
/// rather than along the coarse groups, so what comes back is always a set of connected
/// groups — a property the last pass checks on the graph the caller passed in.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2), (2, 0), (2, 3), (3, 4), (4, 5), (5, 3)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   let parts = @community.leiden(g)
///   assert_eq(parts.count, 2)
/// }
/// ```
pub fn[G : @moongraph.Topology] leiden(
  graph : G,
  resolution~ : Double = 1.0,
  rounds~ : Int32 = 8,
) -> @moongraph.Partition {
  leiden_walk(graph, resolution, rounds)
}

///|
/// The components of the graph, as a partition.
fn[G : @moongraph.Topology] pieces(graph : G) -> @moongraph.Partition {
  let n = @moongraph.Topology::node_count(graph)
  let label : Array[Int32] = Array::make(n, -1)
  let mut count = 0
  for start in 0..<n {
    if label[start] >= 0 {
      continue
    }
    label[start] = count
    let queue : Array[Int32] = [start]
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      for nbr in @moongraph.Topology::neighbors(graph, node) {
        if label[nbr] < 0 {
          label[nbr] = count
          queue.push(nbr)
        }
      }
    }
    count = count + 1
  }
  { label, count, }
}
