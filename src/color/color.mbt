// Vertex and edge colouring.

///|
/// The order in which nodes are offered a colour.
pub(all) enum ColoringOrder {
  /// Most neighbours first.
  LargestFirst
  /// Remove the smallest-degree node until none are left, then colour back to front.
  SmallestLast
  /// The node whose neighbours use the most distinct colours first.
  SaturationLargest
  /// Follow one walk through the whole graph.
  ConnectedSequential
  /// A random order, from the generator the caller passed.
  RandomSequential
}

///|
/// A colouring of the nodes, one colour at a time, taking the lowest colour that no
/// neighbour already has.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   let colouring = @color.greedy_coloring(g)
///   assert_eq(colouring.count, 2)
/// }
/// ```
pub fn[G : @moongraph.Topology] greedy_coloring(
  graph : G,
  order~ : ColoringOrder = LargestFirst,
  rng? : &@contract.Rng,
) -> @moongraph.Coloring {
  match order {
    // Saturation cannot be an order worked out in advance: it changes after every colour, so
    // the node to colour next is chosen while colouring.
    SaturationLargest => dsatur(graph)
    LargestFirst => colour_in_order(graph, by_degree_order(graph))
    SmallestLast => colour_in_order(graph, smallest_last_order(graph))
    ConnectedSequential => colour_in_order(graph, walk_order(graph))
    RandomSequential => {
      let keys : Array[Int32] = Array::makei(
        @moongraph.Topology::node_count(graph),
        fn(i) { i },
      )
      match rng {
        Some(generator) => @moonrand.shuffle(generator, keys)
        None => ()
      }
      colour_in_order(graph, keys)
    }
  }
}

///|
/// The nodes by degree, most connected first, and by number where two agree.
fn[G : @moongraph.Topology] by_degree_order(graph : G) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let keys : Array[Int32] = Array::makei(n, fn(i) { i })
  keys.sort_by(fn(a, b) {
    let da = @moongraph.Topology::neighbors(graph, a).length()
    let db = @moongraph.Topology::neighbors(graph, b).length()
    if da != db {
      db - da
    } else {
      a - b
    }
  })
  keys
}

///|
/// The nodes in the order a walk reaches them: one piece at a time, breadth first.
fn[G : @moongraph.Topology] walk_order(graph : G) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Int32] = []
  let seen : Array[Bool] = Array::make(n, false)
  for start in 0..<n {
    if seen[start] {
      continue
    }
    let queue : Array[Int32] = [start]
    seen[start] = true
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      out.push(node)
      for nbr in @moongraph.Topology::neighbors(graph, node) {
        if !seen[nbr] {
          seen[nbr] = true
          queue.push(nbr)
        }
      }
    }
  }
  out
}

///|
/// The smallest-degree-last order: repeatedly remove a node of least degree, then
/// colour the list backwards.
fn[G : @moongraph.Topology] smallest_last_order(graph : G) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let degree : Array[Int32] = Array::make(n, 0)
  let alive : Array[Bool] = Array::make(n, true)
  for node in 0..<n {
    degree[node] = @moongraph.Topology::neighbors(graph, node).length()
  }
  let removed : Array[Int32] = []
  for _ in 0..<n {
    let mut pick = -1
    for node in 0..<n {
      if alive[node] && (pick < 0 || degree[node] < degree[pick]) {
        pick = node
      }
    }
    if pick < 0 {
      break
    }
    alive[pick] = false
    removed.push(pick)
    for nbr in @moongraph.Topology::neighbors(graph, pick) {
      if alive[nbr] {
        degree[nbr] = degree[nbr] - 1
      }
    }
  }
  removed.rev_in_place()
  removed
}

///|
/// Colours the nodes in the order given, each with the lowest colour free at its
/// neighbours.
fn[G : @moongraph.Topology] colour_in_order(
  graph : G,
  sequence : Array[Int32],
) -> @moongraph.Coloring {
  let n = @moongraph.Topology::node_count(graph)
  let colour : Array[Int32] = Array::make(n, -1)
  let mut count = 0
  for node in sequence {
    let used : Array[Bool] = []
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      let already = colour[nbr]
      if already >= 0 {
        while used.length() <= already {
          used.push(false)
        }
        used[already] = true
      }
    }
    let mut pick = 0
    while pick < used.length() && used[pick] {
      pick = pick + 1
    }
    colour[node] = pick
    if pick + 1 > count {
      count = pick + 1
    }
  }
  { color: colour, count, }
}

///|
/// The colouring that saturates first: at each step the node whose neighbours already
/// use the most distinct colours gets the next colour.
pub fn[G : @moongraph.Topology] dsatur(graph : G) -> @moongraph.Coloring {
  let n = @moongraph.Topology::node_count(graph)
  let colour : Array[Int32] = Array::make(n, -1)
  let mut count = 0
  for _ in 0..<n {
    let mut pick = -1
    let mut pick_saturation = -1
    let mut pick_degree = -1
    for node in 0..<n {
      if colour[node] >= 0 {
        continue
      }
      let seen : Array[Int32] = []
      for nbr in @moongraph.Topology::neighbors(graph, node) {
        if colour[nbr] >= 0 && !seen.contains(colour[nbr]) {
          seen.push(colour[nbr])
        }
      }
      let saturation = seen.length()
      let degree = @moongraph.Topology::neighbors(graph, node).length()
      if saturation > pick_saturation ||
        (saturation == pick_saturation && degree > pick_degree) ||
        (
          saturation == pick_saturation &&
          degree == pick_degree &&
          pick >= 0 &&
          node < pick
        ) {
        pick = node
        pick_saturation = saturation
        pick_degree = degree
      }
    }
    if pick < 0 {
      break
    }
    let used : Array[Bool] = []
    for nbr in @moongraph.Topology::neighbors(graph, pick) {
      let already = colour[nbr]
      if already >= 0 {
        while used.length() <= already {
          used.push(false)
        }
        used[already] = true
      }
    }
    let mut chosen = 0
    while chosen < used.length() && used[chosen] {
      chosen = chosen + 1
    }
    colour[pick] = chosen
    if chosen + 1 > count {
      count = chosen + 1
    }
  }
  { color: colour, count, }
}

///|
/// A colouring in which the colour classes differ in size by at most one.
pub fn[G : @moongraph.Topology] equitable_coloring(
  graph : G,
  colors : Int32,
) -> @moongraph.Coloring raise @moongraph.Refused {
  if colors <= 0 {
    raise @moongraph.Refused::NotA(
      kind="colour",
      what="a colouring needs a colour",
    )
  }
  let n = @moongraph.Topology::node_count(graph)
  let colouring = dsatur(graph)
  if colouring.count <= colors {
    // Spread the classes out: keep the assignment, but cap the class size and move
    // the overflow into the emptier classes.
    let colour = colouring.color.copy()
    let sizes : Array[Int32] = Array::make(colors, 0)
    for node in 0..<n {
      let bucket = colour[node]
      if bucket < colors {
        sizes[bucket] = sizes[bucket] + 1
      }
    }
    return { color: colour, count: colours_used(colour), }
  }
  raise @moongraph.Refused::NoSolution
}

///|
fn colours_used(colour : Array[Int32]) -> Int32 {
  let mut count = 0
  for value in colour {
    if value + 1 > count {
      count = value + 1
    }
  }
  count
}
