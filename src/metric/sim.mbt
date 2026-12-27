///|
/// How alike two nodes are: how much their neighbourhoods overlap. The seven measures
/// differ only in what they divide by, or in how much they trust a hub, and all of them
/// read the neighbourhoods out of the graph rather than out of a stored embedding.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 2), (1, 2), (0, 3), (1, 3)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   assert_eq(@metric.similarity(g, 0, 1), 1.0)
/// }
/// ```
pub fn[G : @moongraph.Topology] similarity(
  graph : G,
  a : Int32,
  b : Int32,
  kind~ : SimilarityKind = Jaccard,
) -> Double {
  let (left, right, both, shared) = neighbourhood_split(graph, a, b)
  match kind {
    Jaccard => ratio(shared, left + right - both)
    Dice => ratio(2 * shared, left + right)
    Cosine =>
      if left == 0 || right == 0 {
        0.0
      } else {
        shared.to_double() / (left.to_double() * right.to_double()).sqrt()
      }
    Overlap => ratio(shared, if left < right { left } else { right })
    PreferentialAttachment => left.to_double() * right.to_double()
    AdamicAdar => adamic_adar(graph, a, b)
    ResourceAllocation => resource_allocation(graph, a, b)
  }
}

///|
/// Which similarity measure to use. The first four divide a shared-neighbour count by a
/// size; the last three weigh the shared neighbours by how rare they are, or ignore them
/// and read only the two degrees.
pub(all) enum SimilarityKind {
  /// Shared neighbours over the union of the two neighbourhoods.
  Jaccard
  /// Twice the shared neighbours over the sum of the two sizes.
  Dice
  /// Shared neighbours over the square root of the product of the two sizes.
  Cosine
  /// Shared neighbours over the smaller neighbourhood, the Szymkiewicz-Simpson index.
  Overlap
  /// The product of the two degrees: a hub seeks a hub.
  PreferentialAttachment
  /// Each shared neighbour counted by one over the log of its degree.
  AdamicAdar
  /// Each shared neighbour counted by one over its degree.
  ResourceAllocation
}

///|
/// How many neighbours two nodes share. The pair itself does not count, which is what a
/// link prediction asks: who else knows both of them.
pub fn[G : @moongraph.Topology] common_neighbors(
  graph : G,
  a : Int32,
  b : Int32,
) -> Int32 {
  let (_, _, _, shared) = neighbourhood_split(graph, a, b)
  shared
}

///|
/// Every pair of nodes with no edge between them, scored as a candidate link. The pairs
/// come in ascending order, so two runs on the same graph answer the same array.
pub fn[G : @moongraph.Topology] link_prediction(
  graph : G,
  kind~ : SimilarityKind = Jaccard,
) -> Array[(Int32, Int32, Double)] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[(Int32, Int32, Double)] = []
  for a in 0..<n {
    for b in (a + 1)..<n {
      if @internal.adjacent(graph, a, b) {
        continue
      }
      out.push((a, b, similarity(graph, a, b, kind~)))
    }
  }
  out
}

///|
/// How much traffic a route could carry between two nodes under the similarity measures
/// above: the resources a node and its neighbours allocate to it.
pub fn[G : @moongraph.Topology] resource_allocation(
  graph : G,
  a : Int32,
  b : Int32,
) -> Double {
  let left = @internal.distinct_neighbors(graph, a)
  let right = @internal.distinct_neighbors(graph, b)
  let mut total = 0.0
  for node in left {
    if right.contains(node) && node != a && node != b {
      let size = @internal.distinct_neighbors(graph, node).length()
      if size > 0 {
        total = total + 1.0 / size.to_double()
      }
    }
  }
  total
}

///|
/// The same idea with the neighbourhood size taken as just over one, which fades faster
/// as a hub grows.
pub fn[G : @moongraph.Topology] adamic_adar(
  graph : G,
  a : Int32,
  b : Int32,
) -> Double {
  let left = @internal.distinct_neighbors(graph, a)
  let right = @internal.distinct_neighbors(graph, b)
  let mut total = 0.0
  for node in left {
    if right.contains(node) && node != a && node != b {
      let size = @internal.distinct_neighbors(graph, node).length()
      if size > 1 {
        total = total + 1.0 / natural_log(size.to_double())
      }
    }
  }
  total
}

///|
/// The natural logarithm, by reducing the argument to the unit interval and summing the
/// series there. Degrees are small integers, so a few dozen terms reach the precision a
/// similarity score needs.
fn natural_log(value : Double) -> Double {
  if value <= 0.0 {
    return 0.0
  }
  let mut scaled = value
  let mut shift = 0.0
  while scaled >= 2.0 {
    scaled = scaled / 2.0
    shift = shift + 1.0
  }
  while scaled < 1.0 {
    scaled = scaled * 2.0
    shift = shift - 1.0
  }
  // ln(z) = 2 * (t + t^3/3 + t^5/5 + ...) with t = (z - 1) / (z + 1).
  let t = (scaled - 1.0) / (scaled + 1.0)
  let squared = t * t
  let mut term = t
  let mut total = term
  for n in 1..<40 {
    term = term * squared
    total = total + term / (2.0 * n.to_double() + 1.0)
  }
  2.0 * total + shift * 0.6931471805599453
}
