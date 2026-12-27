///|
/// The order a breadth-first walk discovers nodes, ordered by distance from the
/// source and then by node number.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2), (0, 2)],
///     node=(),
///     edge=(),
///   )
///   assert_eq(@traverse.bfs(g, 0), [0, 1, 2])
/// }
/// ```
pub fn[G : @moongraph.Topology] bfs(graph : G, source : Int32) -> Array[Int32] {
  let paths = bfs_tree(graph, source)
  let out : Array[Int32] = []
  let n = graph.node_count()
  let mut deepest = 0
  let mut seen = false
  for node in 0..<n {
    match paths.distance[node] {
      Some(d) => {
        seen = true
        let step = d.to_int()
        if step > deepest {
          deepest = step
        }
      }
      None => ()
    }
  }
  if !seen {
    return out
  }
  let counts = Array::make(deepest + 1, 0)
  for node in 0..<n {
    if paths.distance[node] is Some(d) {
      let step = d.to_int()
      counts[step] = counts[step] + 1
    }
  }
  let offset = Array::make(deepest + 2, 0)
  for step in 0..<(deepest + 1) {
    offset[step + 1] = offset[step] + counts[step]
  }
  let placed : Array[Int32] = Array::make(n, 0)
  for node in 0..<n {
    if paths.distance[node] is Some(d) {
      let step = d.to_int()
      placed[offset[step]] = node
      offset[step] = offset[step] + 1
    }
  }
  let total = counts.fold(init=0, fn(acc, c) { acc + c })
  for at in 0..<total {
    out.push(placed[at])
  }
  out
}

///|
/// Distances and parents from a breadth-first walk.
///
/// The parent of a node is the smallest-numbered node one step closer to the
/// source, not whichever edge happened to be scanned first, so two runs over the
/// same edges produce the same forest.
pub fn[G : @moongraph.Topology] bfs_tree(
  graph : G,
  source : Int32,
) -> @moongraph.Paths {
  let n = graph.node_count()
  let distance : Array[Double?] = Array::make(n, (None : Double?))
  let previous : Array[Int32?] = Array::make(n, (None : Int32?))
  if source < 0 || source >= n {
    return @moongraph.Paths::{ distance, previous, }
  }
  let depth : Array[Int32] = Array::make(n, -1)
  let queue : Array[Int32] = [source]
  depth[source] = 0
  distance[source] = Some(0.0)
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    for nbr in graph.neighbors(node) {
      if depth[nbr] < 0 {
        depth[nbr] = depth[node] + 1
        distance[nbr] = Some(depth[nbr].to_double())
        previous[nbr] = Some(node)
        queue.push(nbr)
      }
    }
  }
  // The smallest parent, not the first one seen.
  for node in 0..<n {
    if depth[node] > 0 {
      for nbr in graph.neighbors(node) {
        if depth[nbr] == depth[node] - 1 {
          match previous[node] {
            Some(best) => if nbr < best { previous[node] = Some(nbr) }
            None => previous[node] = Some(nbr)
          }
        }
      }
    }
  }
  @moongraph.Paths::{ distance, previous, }
}

///|
/// The tree edges of a breadth-first walk, as `(parent, child)`, in discovery
/// order.
pub fn[G : @moongraph.Topology] bfs_edges(
  graph : G,
  source : Int32,
) -> Iter[(Int32, Int32)] {
  let paths = bfs_tree(graph, source)
  let out : Array[(Int32, Int32)] = []
  for node in bfs(graph, source) {
    match paths.previous[node] {
      Some(parent) => out.push((parent, node))
      None => ()
    }
  }
  out.iter()
}

///|
/// The nodes at each distance from a set of sources, layer by layer, each layer
/// ascending.
pub fn[G : @moongraph.Topology] bfs_layers(
  graph : G,
  sources : Array[Int32],
) -> Array[Array[Int32]] {
  let n = graph.node_count()
  let depth : Array[Int32] = Array::make(n, -1)
  let mut layer : Array[Int32] = []
  for source in sources {
    if source >= 0 && source < n && depth[source] < 0 {
      depth[source] = 0
      layer.push(source)
    }
  }
  layer.sort()
  let out : Array[Array[Int32]] = []
  while layer.length() > 0 {
    out.push(layer.copy())
    let next : Array[Int32] = []
    for node in layer {
      for nbr in graph.neighbors(node) {
        if depth[nbr] < 0 {
          depth[nbr] = depth[node] + 1
          next.push(nbr)
        }
      }
    }
    next.sort()
    layer = next
  }
  out
}

///|
/// A beam walk: the same layer expansion as `bfs_layers`, but each layer keeps
/// only its `width` lowest-numbered nodes, which is how a search stays inside a
/// budget when the frontier explodes.
pub fn[G : @moongraph.Topology] bfs_beam(
  graph : G,
  source : Int32,
  width~ : Int32 = 8,
) -> Array[Int32] {
  let n = graph.node_count()
  let out : Array[Int32] = []
  if source < 0 || source >= n {
    return out
  }
  let seen : Array[Bool] = Array::make(n, false)
  let limit = if width > 0 { width } else { 1 }
  let mut layer : Array[Int32] = [source]
  seen[source] = true
  while layer.length() > 0 {
    layer.sort()
    let kept = if layer.length() > limit {
      layer.exact_view(start=0, end=limit)
    } else {
      layer[:]
    }
    for node in kept {
      out.push(node)
    }
    let next : Array[Int32] = []
    for node in kept {
      for nbr in graph.neighbors(node) {
        if !seen[nbr] {
          seen[nbr] = true
          next.push(nbr)
        }
      }
    }
    layer = next
  }
  out
}

///|
/// The nodes exactly `distance` edges from `source`, ascending. A distance of 0
/// is the source itself, and a negative distance is nothing.
pub fn[G : @moongraph.Topology] descendants_at(
  graph : G,
  source : Int32,
  distance : Int32,
) -> Array[Int32] {
  let out : Array[Int32] = []
  if distance < 0 {
    return out
  }
  let paths = bfs_tree(graph, source)
  for node in 0..<graph.node_count() {
    if paths.distance[node] is Some(d) {
      if d.to_int() == distance {
        out.push(node)
      }
    }
  }
  out
}
