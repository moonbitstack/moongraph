///|
/// How many of a node's neighbours are themselves neighbours, as a fraction of the pairs that
/// could be.
///
/// `neighborhood` decides which nodes count as neighbours and when two of them are joined: see
/// `Neighborhood`. The default reads the nodes the arcs leave, which needs nothing but the
/// successor list and is therefore the cheapest of the three.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] clustering(
  graph : G,
  node : Int32,
  neighborhood~ : Neighborhood = Outward,
) -> Double {
  let (joined, pairs) = corners(graph, node, neighborhood)
  if pairs == 0 {
    0.0
  } else {
    joined.to_double() / pairs.to_double()
  }
}

///|
/// The mean of the local clustering over every node, under the same reading.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] average_clustering(
  graph : G,
  neighborhood~ : Neighborhood = Outward,
) -> Double {
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    return 0.0
  }
  let mut total = 0.0
  for node in 0..<n {
    total = total + clustering(graph, node, neighborhood~)
  }
  total / n.to_double()
}

///|
/// The corners the nodes close over the corners they could close, summed over the graph: the
/// chance that two neighbours of a node are neighbours of each other, weighted by node.
///
/// The three readings answer the numbers three implementations answer. `Undirected` is the
/// graph with its arcs dropped; `Transitive` counts a corner only when the arc runs from the
/// first successor to the second, over the ordered pairs, which is the reading a directed graph
/// gets from the libraries that define one. `Outward` counts either direction over the pairs of
/// successors.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] transitivity(
  graph : G,
  neighborhood~ : Neighborhood = Outward,
) -> Double {
  let n = @moongraph.Topology::node_count(graph)
  let mut joined = 0
  let mut pairs = 0
  for node in 0..<n {
    let (closed, possible) = corners(graph, node, neighborhood)
    joined = joined + closed
    pairs = pairs + possible
  }
  if pairs == 0 {
    return 0.0
  }
  joined.to_double() / pairs.to_double()
}

///|
/// The triangles each node takes part in, and how many the graph has.
///
/// A triangle is a node with two neighbours that are joined, so the first half of the answer
/// counts the corners every node closes. The second half counts each triangle once: at its
/// highest-numbered node when the reading drops the directions, and at the node that closes it
/// when the arcs are read. Under `Transitive` the second number counts transitive triples
/// rather than distinct triangles, which is the object that reading has.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] triangles(
  graph : G,
  neighborhood~ : Neighborhood = Outward,
) -> (Array[Int32], Int32) {
  let n = @moongraph.Topology::node_count(graph)
  let directed = @moongraph.Topology::directed(graph)
  let without = reads_without_direction(directed, neighborhood)
  let ordered = neighborhood is Transitive && directed
  let per_node : Array[Int32] = Array::make(n, 0)
  let mut total = 0
  for node in 0..<n {
    let nbrs = read_neighbors(graph, node, neighborhood)
    let count = nbrs.length()
    let mut joined = 0
    if ordered {
      // Every ordered pair an arc joins is its own corner, closed here at this node.
      for i in 0..<count {
        for j in 0..<count {
          if i != j && @internal.adjacent(graph, nbrs[i], nbrs[j]) {
            joined = joined + 1
          }
        }
      }
      total = total + joined
    } else {
      for i in 0..<count {
        for j in (i + 1)..<count {
          if @internal.adjacent(graph, nbrs[i], nbrs[j]) ||
            @internal.adjacent(graph, nbrs[j], nbrs[i]) {
            joined = joined + 1
            // The node the arcs leave is the one place a directed triangle is counted; a
            // triangle read without directions is counted at its highest-numbered node,
            // which is where both neighbours are lower than the node itself.
            if !without || (nbrs[i] < node && nbrs[j] < node) {
              total = total + 1
            }
          }
        }
      }
    }
    per_node[node] = joined
  }
  (per_node, total)
}

///|
/// The square clustering of a node: how many of the pairs of its neighbours that share a
/// non-neighbour are joined by a four-node square.
pub fn[G : @moongraph.Topology] square_clustering(
  graph : G,
  node : Int32,
) -> Double {
  let nbrs = @internal.distinct_neighbors(graph, node)
  let count = nbrs.length()
  if count < 2 {
    return 0.0
  }
  let n = @moongraph.Topology::node_count(graph)
  let mut squares = 0
  let mut possible = 0
  for i in 0..<count {
    for j in (i + 1)..<count {
      if @internal.adjacent(graph, nbrs[i], nbrs[j]) {
        continue
      }
      possible = possible + 1
      for other in 0..<n {
        if other == node || other == nbrs[i] || other == nbrs[j] {
          continue
        }
        let left = @internal.adjacent(graph, nbrs[i], other)
        let right = @internal.adjacent(graph, nbrs[j], other)
        if left && right {
          squares = squares + 1
          break
        }
      }
    }
  }
  if possible == 0 {
    return 0.0
  }
  squares.to_double() / possible.to_double()
}

///|
/// The two neighbourhoods a pair of nodes brings to a score: how many neighbours each
/// has, how many they share counting the pair itself, and how many they share beside the
/// pair. Keeping the pair in the first two counts is what makes the union of the two
/// neighbourhoods their sum minus the overlap.
fn[G : @moongraph.Topology] neighbourhood_split(
  graph : G,
  a : Int32,
  b : Int32,
) -> (Int32, Int32, Int32, Int32) {
  let left = @internal.distinct_neighbors(graph, a)
  let right = @internal.distinct_neighbors(graph, b)
  let mut both = 0
  let mut shared = 0
  for node in left {
    if right.contains(node) {
      both = both + 1
      if node != a && node != b {
        shared = shared + 1
      }
    }
  }
  (left.length(), right.length(), both, shared)
}

///|
/// One count over another, with an empty denominator answering zero rather than a
/// division by nothing.
fn ratio(part : Int32, whole : Int32) -> Double {
  if whole == 0 {
    0.0
  } else {
    part.to_double() / whole.to_double()
  }
}
