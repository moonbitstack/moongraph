///|
/// Which solver a caller wants. The answer is the same for all of them; the work and
/// the constant factor are not.
pub(all) enum FlowMethod {
  /// Blocking flows on a level graph. The default, and the fastest general choice.
  Dinitz
  /// Push excess towards the sink and send what is left back.
  PushRelabel
  /// Breadth-first augmenting paths: the simplest correct walk.
  EdmondsKarp
  /// Shortest augmenting paths by weight rather than by hops.
  ShortestAugmenting
  /// Two search trees grown from the two ends, reused across augmentations: the growth and
  /// adoption walk of Boykov and Kolmogorov. It is the method to reach for on a sparse,
  /// low-degree graph where many routes are short, which is what a board or an image is.
  BoykovKolmogorov
  /// Depth-first augmenting paths (Ford-Fulkerson).
  FordFulkerson
  /// Improved Shortest Augmenting Path (ISAP) with current-arc and gap heuristic.
  Isap
  /// Highest-Label Preflow-Push (HLPP) with gap heuristic.
  Hlpp
}

///|
/// The maximum flow from `source` to `sink`.
///
/// `capacity` is read off the edge number, defaulting to 1 per edge, so the same
/// graph answers both a capacity question and a connectivity one. The flow is
/// reported per edge, indexed by edge number.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Double] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2), (0, 2)],
///     node=(),
///     edge=1.0,
///   )
///   let flow = @flow.max_flow(g, 0, 2, capacity=g.weights(fn(c) { c }))
///   assert_eq(flow.value, 2.0)
/// }
/// ```
pub fn[G : @moongraph.Topology] max_flow(
  graph : G,
  source : Int32,
  sink : Int32,
  capacity? : (Int32) -> Double,
  kind~ : FlowMethod = Dinitz,
) -> @moongraph.Flow raise @moongraph.Refused {
  let cap = @internal.take_weight(capacity)
  let net = Network::build(graph, cap)
  net.solve(source, sink, kind)
  net.report(graph)
}

///|
/// The value alone, which costs the same as the flow itself.
pub fn[G : @moongraph.Topology] max_flow_value(
  graph : G,
  source : Int32,
  sink : Int32,
  capacity? : (Int32) -> Double,
) -> Double raise @moongraph.Refused {
  let cap = @internal.take_weight(capacity)
  let net = Network::build(graph, cap)
  net.solve(source, sink, Dinitz)
  net.value
}

///|
/// The cut of least capacity that separates the two nodes.
///
/// A cut and a flow say the same thing from two sides, so this is one maximum-flow
/// run plus a walk of the residual graph.
pub fn[G : @moongraph.Topology] min_cut(
  graph : G,
  source : Int32,
  sink : Int32,
  capacity? : (Int32) -> Double,
) -> @moongraph.Cut raise @moongraph.Refused {
  let cap = @internal.take_weight(capacity)
  let net = Network::build(graph, cap)
  net.solve(source, sink, Dinitz)
  { value: net.value, source_side: net.source_side(source), }
}

///|
/// The cut of least capacity anywhere in the graph, by Stoer-Wagner.
///
/// The graph is read as undirected: a cut that has to separate one region from
/// another does not care which way each edge points.
pub fn[G : @moongraph.Topology] min_cut_global(
  graph : G,
  capacity? : (Int32) -> Double,
) -> @moongraph.Cut {
  let cap = @internal.take_weight(capacity)
  let n = @moongraph.Topology::node_count(graph)
  let side : Array[Bool] = Array::make(n, true)
  if n <= 1 {
    return { value: 0.0, source_side: side, }
  }
  // Each edge counts once, in both directions, whatever its own direction was.
  let weight : Array[Array[Double]] = Array::makei(n, fn(_) {
    Array::make(n, 0.0)
  })
  let counted : Array[Bool] = Array::make(
    @moongraph.Topology::edge_count(graph),
    false,
  )
  for node in 0..<n {
    let nbrs = @moongraph.Topology::neighbors(graph, node)
    let eids = @moongraph.Topology::incident(graph, node)
    for at in 0..<eids.length() {
      let edge = eids[at]
      if !counted[edge] {
        counted[edge] = true
        weight[node][nbrs[at]] = weight[node][nbrs[at]] + cap(edge)
        weight[nbrs[at]][node] = weight[nbrs[at]][node] + cap(edge)
      }
    }
  }
  let group : Array[Array[Int32]] = Array::makei(n, fn(i) { [i] })
  let alive : Array[Bool] = Array::make(n, true)
  let mut best = @double.infinity
  let mut best_group : Array[Int32] = [0]
  for phase in 0..<(n - 1) {
    let costs : Array[Double] = Array::make(n, 0.0)
    let added : Array[Bool] = Array::make(n, false)
    let mut previous = -1
    let mut last = -1
    for _ in 0..<(n - phase) {
      let mut pick = -1
      for node in 0..<n {
        if alive[node] &&
          !added[node] &&
          (pick < 0 || costs[node] > costs[pick]) {
          pick = node
        }
      }
      if pick < 0 {
        break
      }
      added[pick] = true
      previous = last
      last = pick
      for node in 0..<n {
        if alive[node] && !added[node] {
          costs[node] = costs[node] + weight[pick][node]
        }
      }
    }
    if last < 0 || previous < 0 {
      break
    }
    if costs[last] < best {
      best = costs[last]
      best_group = group[last].copy()
    }
    // Merge `last` into `previous`, keeping the self-entry at zero so it never
    // counts towards a later cut.
    alive[last] = false
    for node in 0..<n {
      if alive[node] && node != previous {
        weight[previous][node] = weight[previous][node] + weight[last][node]
        weight[node][previous] = weight[previous][node]
      }
    }
    weight[previous][previous] = 0.0
    for picked in group[last] {
      group[previous].push(picked)
    }
  }
  let source_side : Array[Bool] = Array::make(n, false)
  for picked in best_group {
    source_side[picked] = true
  }
  { value: best, source_side, }
}

///|
/// Every cut of least capacity between the two nodes.
///
/// A cut is a set of nodes the source sits in with no residual arc leaving it, so this
/// walks the masks of the node set and answers one cut per call: a caller that wants
/// the first two never pays for the rest. The number of such sets is exponential, so a
/// graph above twenty nodes is refused rather than pretended away — the walk answers
/// nothing for it.
pub fn[G : @moongraph.Topology] all_min_cuts(
  graph : G,
  source : Int32,
  sink : Int32,
  capacity? : (Int32) -> Double,
) -> Iter[@moongraph.Cut] {
  let cap = @internal.take_weight(capacity)
  let n = @moongraph.Topology::node_count(graph)
  if n > 20 || source < 0 || source >= n || sink < 0 || sink >= n {
    return Iter::empty()
  }
  let net = Network::build(graph, cap)
  let value = try {
    net.solve(source, sink, Dinitz)
    net.value
  } catch {
    _ => return Iter::empty()
  }
  let walk = CutWalk::{ net, value, source, sink, n, limit: 1 << n, mask: 0, }
  Iter::Iter(fn() { walk.next() })
}

///|
/// The state of the walk over the node sets: the mask it has reached, and the residual
/// graph the tightness test reads.
priv struct CutWalk {
  net : Network
  value : Double
  source : Int32
  sink : Int32
  n : Int32
  limit : Int32
  mut mask : Int32
}

///|
/// The next cut, or nothing once every node set has been tried.
fn CutWalk::next(self : CutWalk) -> @moongraph.Cut? {
  let mut out : @moongraph.Cut? = None
  while self.mask < self.limit {
    let mask = self.mask
    self.mask = mask + 1
    if (mask & (1 << self.source)) == 0 || (mask & (1 << self.sink)) != 0 {
      continue
    }
    // A cut is of least capacity exactly when no residual arc leaves its source side.
    let side : Array[Bool] = Array::make(self.n, false)
    for node in 0..<self.n {
      side[node] = (mask & (1 << node)) != 0
    }
    if self.net.leaks(side) {
      continue
    }
    let side : Array[Bool] = Array::make(self.n, false)
    for node in 0..<self.n {
      side[node] = (mask & (1 << node)) != 0
    }
    out = Some({ value: self.value, source_side: side, })
    break
  }
  out
}

///|
/// A cut tree: `V - 1` pairs with the capacity that separates them.
///
/// The tree answers every pairwise minimum cut with one pass over its edges, which is
/// the point of paying for `V - 1` flow runs rather than `V squared`.
pub fn[G : @moongraph.Topology] gomory_hu(
  graph : G,
  capacity? : (Int32) -> Double,
) -> Array[(Int32, Int32, Double)] {
  let cap = @internal.take_weight(capacity)
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[(Int32, Int32, Double)] = []
  if n <= 1 {
    return out
  }
  let parent : Array[Int32] = Array::make(n, 0)
  for node in 1..<n {
    let net = Network::build(graph, cap)
    let _ = net.solve(node, parent[node], Dinitz) catch { _ => () }
    let side = net.source_side(node)
    for other in (node + 1)..<n {
      if parent[other] == parent[node] && side[other] {
        parent[other] = node
      }
    }
    if side[parent[node]] {
      parent[node] = parent[parent[node]]
    }
  }
  for node in 1..<n {
    let net = Network::build(graph, cap)
    let value = try {
      net.solve(node, parent[node], Dinitz)
      net.value
    } catch {
      _ => 0.0
    }
    out.push((node, parent[node], value))
  }
  out
}
