///|
/// An assignment of the left side to the right side with the least total cost, by the
/// Hungarian method.
///
/// The graph is read as bipartite and each pair costs the weight of the edge between
/// them; a pair with no edge costs more than any real route, so it is chosen only when
/// nothing else is left.
pub fn[G : @moongraph.Topology] assignment(
  graph : G,
  weight~ : (Int32) -> Double,
) -> @moongraph.Matching raise @moongraph.Refused {
  let side = bipartition(graph)
  match side {
    None =>
      raise @moongraph.Refused::NotA(
        kind="bipartite",
        what="an assignment needs two sides",
      )
    Some(colour) => assignment_on(graph, colour, weight)
  }
}

///|
/// The Hungarian method over the two sides of a colouring.
fn[G : @moongraph.Topology] assignment_on(
  graph : G,
  colour : Array[Int32],
  weight : (Int32) -> Double,
) -> @moongraph.Matching {
  let n = @moongraph.Topology::node_count(graph)
  let left : Array[Int32] = []
  for node in 0..<n {
    if colour[node] == 0 {
      left.push(node)
    }
  }
  let size = left.length()
  if size == 0 {
    return { pairs: [], weight: 0.0, }
  }
  let huge = 1.0e12
  let cost : Array[Array[Double]] = Array::makei(size, fn(i) {
    let row : Array[Double] = []
    for node in 0..<n {
      if colour[node] == 1 {
        row.push(
          match @internal.cheapest(graph, left[i], node, weight) {
            Some(edge) => weight(edge)
            None => huge
          },
        )
      }
    }
    row
  })
  let nodes : Array[Int32] = []
  for node in 0..<n {
    if colour[node] == 1 {
      nodes.push(node)
    }
  }
  let columns = nodes.length()
  if columns == 0 {
    return { pairs: [], weight: 0.0, }
  }
  // The pairing of rows to columns, grown one row at a time along the cheapest
  // augmenting chain, which is the Hungarian method written out.
  let match_of : Array[Int32] = Array::make(columns, -1)
  let row_of : Array[Int32] = Array::make(size, -1)
  for agent in 0..<size {
    let value : Array[Double] = Array::make(columns, @double.infinity)
    let via : Array[Int32] = Array::make(columns, -1)
    let used_col : Array[Bool] = Array::make(columns, false)
    for column_index in 0..<columns {
      value[column_index] = if column_index < cost[agent].length() {
        cost[agent][column_index]
      } else {
        huge
      }
      via[column_index] = agent
    }
    let mut column = -1
    let mut rounds = 0
    while column < 0 && rounds <= columns {
      rounds = rounds + 1
      let mut pick = -1
      for column_index in 0..<columns {
        if !used_col[column_index] &&
          (pick < 0 || value[column_index] < value[pick]) {
          pick = column_index
        }
      }
      if pick < 0 {
        break
      }
      used_col[pick] = true
      if match_of[pick] < 0 {
        column = pick
        break
      }
      let next_row = match_of[pick]
      for column_index in 0..<columns {
        if !used_col[column_index] && column_index < cost[next_row].length() {
          let candidate = cost[next_row][column_index]
          if candidate < value[column_index] {
            value[column_index] = candidate
            via[column_index] = next_row
          }
        }
      }
    }
    if column < 0 {
      continue
    }
    // Reassign along the chain that ends at the free column.
    let mut at = column
    let mut steps = 0
    while at >= 0 && steps <= columns {
      let from = via[at]
      if from < 0 {
        break
      }
      let previous = row_of[from]
      match_of[at] = from
      row_of[from] = at
      at = previous
      steps = steps + 1
    }
  }
  let pairs : Array[(Int32, Int32)] = []
  let mut total = 0.0
  for row in 0..<size {
    let column = row_of[row]
    if column >= 0 {
      if column < nodes.length() {
        let other = nodes[column]
        pairs.push(
          (
            if left[row] < other {
              left[row]
            } else {
              other
            },
            if left[row] < other {
              other
            } else {
              left[row]
            },
          ),
        )
        total = total + cost[row][column]
      }
    }
  }
  { pairs, weight: total, }
}

///|
/// A minimum-weight matching of the largest size. Uses the Hungarian assignment
/// algorithm on bipartite graphs and routes non-bipartite graphs to Edmonds'
/// weighted blossom matching.
pub fn[G : @moongraph.Topology] matching_min_weight(
  graph : G,
  weight~ : (Int32) -> Double,
) -> @moongraph.Matching raise @moongraph.Refused {
  match bipartition(graph) {
    Some(_) => assignment(graph, weight~)
    None => {
      let res = min_weight_matching(graph, weight~)
      { pairs: res.pairs, weight: res.weight, }
    }
  }
}

///|
/// Whether the pairs form a matching: no node appears twice and every pair is an edge.
pub fn[G : @moongraph.Topology] is_matching(
  graph : G,
  pairs : Array[(Int32, Int32)],
) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  let taken : Array[Bool] = Array::make(n, false)
  for (a, b) in pairs {
    if a < 0 || a >= n || b < 0 || b >= n || a == b {
      return false
    }
    if taken[a] || taken[b] {
      return false
    }
    if !@internal.adjacent(graph, a, b) {
      return false
    }
    taken[a] = true
    taken[b] = true
  }
  true
}

///|
/// Whether no further pair could be added to the matching.
pub fn[G : @moongraph.Topology] is_maximal_matching(
  graph : G,
  pairs : Array[(Int32, Int32)],
) -> Bool {
  if !is_matching(graph, pairs) {
    return false
  }
  let n = @moongraph.Topology::node_count(graph)
  let taken : Array[Bool] = Array::make(n, false)
  for (a, b) in pairs {
    taken[a] = true
    taken[b] = true
  }
  for node in 0..<n {
    if taken[node] {
      continue
    }
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if nbr != node && !taken[nbr] {
        return false
      }
    }
  }
  true
}

///|
/// Whether every node is paired.
pub fn[G : @moongraph.Topology] is_perfect_matching(
  graph : G,
  pairs : Array[(Int32, Int32)],
) -> Bool {
  if !is_matching(graph, pairs) {
    return false
  }
  pairs.length() * 2 == @moongraph.Topology::node_count(graph)
}

///|
/// A smallest set of edges that touches every node.
///
/// A maximum matching covers every node but a few; each node left out then needs one
/// edge of its own, which is the smallest addition that finishes the cover.
pub fn[G : @moongraph.Topology] edge_cover(graph : G) -> @moongraph.Cover {
  let n = @moongraph.Topology::node_count(graph)
  let matching = matching_maximum(graph)
  let edges : Array[Int32] = []
  let touched : Array[Bool] = Array::make(n, false)
  for (a, b) in matching.pairs {
    match @internal.first_edge(graph, a, b) {
      Some(edge) => {
        edges.push(edge)
        touched[a] = true
        touched[b] = true
      }
      None => ()
    }
  }
  for node in 0..<n {
    if !touched[node] {
      let eids = @moongraph.Topology::incident(graph, node)
      if eids.length() > 0 {
        let edge = eids[0]
        if !edges.contains(edge) {
          edges.push(edge)
        }
      }
    }
  }
  edges.sort()
  { edges, }
}

///|
/// Whether the cover leaves no node untouched.
pub fn[G : @moongraph.Topology] is_edge_cover(
  graph : G,
  cover : @moongraph.Cover,
) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  let touched : Array[Bool] = Array::make(n, false)
  for edge in cover.edges {
    if edge < 0 || edge >= @moongraph.Topology::edge_count(graph) {
      return false
    }
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a >= 0 && a < n {
      touched[a] = true
    }
    if b >= 0 && b < n {
      touched[b] = true
    }
  }
  for node in 0..<n {
    if !touched[node] {
      return false
    }
  }
  true
}

///|
/// A smallest set of nodes that touches every edge of a bipartite graph, read off a
/// maximum matching: the nodes on one side of a König cover.
pub fn[G : @moongraph.Topology] vertex_cover_bipartite(
  graph : G,
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let matching = matching_bipartite(graph) catch { _ => return [] }
  let mate : Array[Int32] = Array::make(n, -1)
  for (a, b) in matching.pairs {
    mate[a] = b
    mate[b] = a
  }
  let colour = match bipartition(graph) {
    Some(colour) => colour
    None => return []
  }
  // Alternating walk from the unmatched left nodes: what it cannot reach on the left,
  // together with what it can reach on the right, is a cover of the same size.
  let reached : Array[Bool] = Array::make(n, false)
  let queue : Array[Int32] = []
  for node in 0..<n {
    if colour[node] == 0 && mate[node] < 0 {
      reached[node] = true
      queue.push(node)
    }
  }
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if !reached[nbr] {
        reached[nbr] = true
        queue.push(nbr)
        if mate[nbr] >= 0 && !reached[mate[nbr]] {
          reached[mate[nbr]] = true
          queue.push(mate[nbr])
        }
      }
    }
  }
  let out : Array[Int32] = []
  for node in 0..<n {
    if (colour[node] == 0 && !reached[node]) ||
      (colour[node] == 1 && reached[node]) {
      out.push(node)
    }
  }
  out
}

///|
/// Turns a mate array into the pair list, cheapest edge first inside each pair.
fn[G : @moongraph.Topology] collect(
  n : Int32,
  mate : Array[Int32],
  graph : G,
  weight : ((Int32) -> Double)?,
) -> @moongraph.Matching {
  let pairs : Array[(Int32, Int32)] = []
  let mut total = 0.0
  for node in 0..<n {
    let other = mate[node]
    if other > node {
      pairs.push((node, other))
      total = total + pair_weight(graph, node, other, weight)
    }
  }
  { pairs, weight: total, }
}
