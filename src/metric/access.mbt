///|
fn mean(values : Array[Double]) -> Double {
  if values.length() == 0 {
    return 0.0
  }
  let mut total = 0.0
  for value in values {
    total = total + value
  }
  total / values.length().to_double()
}

///|
fn square_root(value : Double) -> Double {
  if value <= 0.0 {
    return 0.0
  }
  // Newton's step repeated until the square matches to the last bit the caller needs.
  let mut guess = if value > 1.0 { value } else { 1.0 }
  for _ in 0..<60 {
    guess = 0.5 * (guess + value / guess)
  }
  guess
}

///|
/// How many nodes each node can reach within `cutoff`, itself included: the count of nodes
/// whose cheapest route from it costs at most `cutoff`.
///
/// This is the question an accessibility study asks of a street network — how many jobs,
/// shops, or people lie within a ten-minute walk — with the opportunities counted as nodes;
/// sum a per-node weight over the answer to count opportunities instead. The cost is one
/// all-pairs search, `O(n · m log n)` on a sparse graph.
pub fn[G : @moongraph.Topology] accessibility(
  graph : G,
  cutoff : Double,
  weight? : (Int32) -> Double,
) -> Array[Int32] {
  let w = @internal.take_weight(weight)
  let n = graph.node_count()
  let out : Array[Int32] = Array::make(n, 0)
  let pairs = @path.dijkstra_all(graph, weight=w) catch { _ => return out }
  for from in 0..<n {
    for to in 0..<n {
      match pairs.distance[from][to] {
        Some(cost) => if cost <= cutoff { out[from] = out[from] + 1 }
        None => ()
      }
    }
  }
  out
}

///|
/// How much each node can reach within `cutoff`, with the near neighbourhood weighted more than
/// the far one: a node at cost `d` contributes `exp(-decay · d)`, so `decay` of zero counts
/// everything at one and a larger `decay` narrows the view to what is close.
///
/// This is Pandana's decayed accessibility, the exponential kernel an urban study uses when a
/// shop across the street is worth more than the same shop a mile away. `decay` is the
/// reciprocal of the distance at which a node's weight falls to `1/e`.
pub fn[G : @moongraph.Topology] accessibility_decay(
  graph : G,
  cutoff : Double,
  decay : Double,
  weight? : (Int32) -> Double,
) -> Array[Double] {
  let w = @internal.take_weight(weight)
  let n = graph.node_count()
  let out : Array[Double] = Array::make(n, 0.0)
  let pairs = @path.dijkstra_all(graph, weight=w) catch { _ => return out }
  for from in 0..<n {
    for to in 0..<n {
      match pairs.distance[from][to] {
        Some(cost) =>
          if cost <= cutoff {
            out[from] = out[from] + @math.exp(-decay * cost)
          }
        None => ()
      }
    }
  }
  out
}

///|
/// The distances from every node to its nearest points of interest, one entry per rank. This
/// is Pandana's `nearest_pois`: not "how many shops are within a mile" but "how far is the
/// nearest, the second nearest, the third", which is the question a site-selection study
/// actually asks.
///
/// The answer holds `count` slots per node in ascending order, with `None` where fewer than
/// that many points are within `cutoff`. A point is only counted once, so a node sitting on
/// a point of interest sees it at distance zero in the first slot and not again in the
/// second.
///
/// Points are searched one at a time and each node keeps only its best `count` distances, so
/// the memory is proportional to the nodes rather than to the nodes times the points.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2), (2, 3), (3, 4)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   let near = @metric.nearest_pois(g, [1, 3], count=2, cutoff=10.0)
///   assert_eq(near[0], [Some(1.0), Some(3.0)])
///   assert_eq(near[2], [Some(1.0), Some(1.0)])
/// }
/// ```
pub fn[G : @moongraph.Topology] nearest_pois(
  graph : G,
  pois : Array[Int32],
  count~ : Int32 = 1,
  cutoff~ : Double,
  weight? : (Int32) -> Double,
) -> Array[Array[Double?]] {
  let w = @internal.take_weight(weight)
  let n = @moongraph.Topology::node_count(graph)
  let keep = if count < 0 { 0 } else { count }
  let best : Array[Array[Double?]] = Array::makei(n, fn(_) { [] })
  if keep == 0 {
    return best
  }
  let mut seen : Array[Bool] = []
  for poi in pois {
    if poi < 0 || poi >= n {
      continue
    }
    // A point listed twice is still one point.
    if seen.length() == 0 {
      seen = Array::make(n, false)
    }
    if seen[poi] {
      continue
    }
    seen[poi] = true
    let paths = @path.dijkstra(graph, poi, weight=w) catch { _ => continue }
    for node in 0..<n {
      let distance = match paths.distance[node] {
        Some(value) => value
        None => continue
      }
      if distance > cutoff {
        continue
      }
      let slots = best[node]
      let mut at = slots.length()
      for i in 0..<slots.length() {
        match slots[i] {
          Some(value) =>
            if distance < value {
              at = i
              break
            }
          None => ()
        }
      }
      if at >= keep {
        continue
      }
      slots.insert(at, Some(distance))
      if slots.length() > keep {
        slots.pop() |> ignore
      }
    }
  }
  for node in 0..<n {
    while best[node].length() < keep {
      best[node].push((None : Double?))
    }
  }
  best
}

///|
/// The nodes that sit in a piece of the network too small to count: cut the graph down to the
/// edges a trip of `impedance` can use, and a node belongs to a piece of that graph. A piece
/// with fewer than `count` nodes is a pocket — a suburb with one road in, a station whose
/// platforms are joined to nothing else — and the nodes in it are the ones a
/// low-connectivity study is looking for.
///
/// This is Pandana's `low_connectivity_nodes`. The answer is ascending, and a node with no
/// usable edge at all is a piece of one and is included whenever `count` is above one.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2), (2, 0), (3, 4)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   // The pair 3-4 is a pocket of two; the triangle is a piece of three.
///   assert_eq(@metric.low_connectivity_nodes(g, impedance=1.0, count=3), [3, 4])
/// }
/// ```
pub fn[G : @moongraph.Topology] low_connectivity_nodes(
  graph : G,
  impedance~ : Double,
  count~ : Int32,
  weight? : (Int32) -> Double,
) -> Array[Int32] {
  let w = @internal.take_weight(weight)
  let n = @moongraph.Topology::node_count(graph)
  let piece : Array[Int32] = Array::make(n, -1)
  let pieces : Array[Array[Int32]] = []
  for start in 0..<n {
    if piece[start] >= 0 {
      continue
    }
    let label = pieces.length()
    let group : Array[Int32] = [start]
    piece[start] = label
    let mut head = 0
    while head < group.length() {
      let at = group[head]
      head = head + 1
      let nbrs = @moongraph.Topology::neighbors(graph, at)
      let eids = @moongraph.Topology::incident(graph, at)
      for i in 0..<eids.length() {
        if w(eids[i]) > impedance {
          continue
        }
        let other = nbrs[i]
        if piece[other] < 0 {
          piece[other] = label
          group.push(other)
        }
      }
    }
    pieces.push(group)
  }
  let out : Array[Int32] = []
  for group in pieces {
    if group.length() < count {
      for node in group {
        out.push(node)
      }
    }
  }
  out.sort()
  out
}
