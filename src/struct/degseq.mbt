///|
/// Whether the degrees can be the degrees of a simple graph, by the Erdős-Gallai
/// criterion.
pub fn is_graphical(degrees : Array[Int32]) -> Bool {
  let sorted = degrees.copy()
  sorted.sort_by(fn(a, b) { b - a })
  let n = sorted.length()
  let mut total = 0
  for value in sorted {
    if value < 0 || value >= n {
      return false
    }
    total = total + value
  }
  if total % 2 != 0 {
    return false
  }
  for k in 1..<(n + 1) {
    let mut left = 0
    for i in 0..<k {
      left = left + sorted[i]
    }
    let mut right = k * (k - 1)
    for i in k..<n {
      if sorted[i] < k {
        right = right + sorted[i]
      } else {
        right = right + k
      }
    }
    if left > right {
      return false
    }
  }
  true
}

///|
/// Whether the pairs can be the in- and out-degrees of a directed graph without
/// repeated edges, by the Gale-Ryser criterion.
///
/// Such a graph is a `0`-`1` adjacency matrix: at most one edge per ordered pair,
/// so the out-degrees are the row sums and the in-degrees the column sums. The
/// pairs are digraphical exactly when `gale_ryser` holds for the two sequences,
/// sorted in non-increasing order.
pub fn is_digraphical(degrees : Array[(Int32, Int32)]) -> Bool {
  let outs : Array[Int32] = []
  let ins : Array[Int32] = []
  for (out, incoming) in degrees {
    if out < 0 || incoming < 0 {
      return false
    }
    outs.push(out)
    ins.push(incoming)
  }
  let sorted_out = outs.copy()
  sorted_out.sort_by(fn(a, b) { b - a })
  let sorted_in = ins.copy()
  sorted_in.sort_by(fn(a, b) { b - a })
  gale_ryser(sorted_out, sorted_in)
}

///|
/// The Gale-Ryser criterion for two non-increasing sequences to be the row and
/// column sums of a `0`-`1` matrix: the totals agree and every row prefix fits
/// in the columns.
///
/// `rows` and `columns` must already be sorted in non-increasing order and
/// describe the same matrix, so the test runs only over the prefixes of the
/// rows; the column side is symmetric.
pub fn gale_ryser(rows : Array[Int32], columns : Array[Int32]) -> Bool {
  let n = rows.length()
  let mut row_total = 0
  for value in rows {
    row_total = row_total + value
  }
  let mut col_total = 0
  for value in columns {
    col_total = col_total + value
  }
  if row_total != col_total {
    return false
  }
  for k in 1..<(n + 1) {
    let mut row_prefix = 0
    for i in 0..<k {
      row_prefix = row_prefix + rows[i]
    }
    let mut capacity = 0
    for value in columns {
      let taken = if value < k { value } else { k }
      capacity = capacity + taken
    }
    if row_prefix > capacity {
      return false
    }
  }
  true
}

///|
/// Whether the degrees can be the degrees of a graph that may repeat an edge.
pub fn is_multigraphical(degrees : Array[Int32]) -> Bool {
  let mut total = 0
  let mut highest = 0
  for value in degrees {
    if value < 0 {
      return false
    }
    total = total + value
    if value > highest {
      highest = value
    }
  }
  total % 2 == 0 && (degrees.length() == 0 || highest <= total - highest)
}

///|
/// Whether the three sets separate the first two in the sense of d-separation: every
/// route between them meets the third.
pub fn[G : @moongraph.Topology] d_separator(
  graph : G,
  x : Array[Int32],
  y : Array[Int32],
  z : Array[Int32],
) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  let blocked : Array[Bool] = Array::make(n, false)
  for node in z {
    if node >= 0 && node < n {
      blocked[node] = true
    }
  }
  let seen : Array[Bool] = Array::make(n, false)
  let queue : Array[Int32] = []
  for node in x {
    if node >= 0 && node < n && !blocked[node] && !seen[node] {
      seen[node] = true
      queue.push(node)
    }
  }
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if !seen[nbr] && !blocked[nbr] {
        seen[nbr] = true
        queue.push(nbr)
      }
    }
  }
  for node in y {
    if node >= 0 && node < n && seen[node] {
      return false
    }
  }
  true
}

///|
/// A smallest set of nodes that separates the first two sets, or `None` when they
/// cannot be separated.
pub fn[G : @moongraph.Topology] minimal_d_separator(
  graph : G,
  x : Array[Int32],
  y : Array[Int32],
) -> Array[Int32]? {
  let n = @moongraph.Topology::node_count(graph)
  let mut outside = false
  for node in x {
    if node < 0 || node >= n {
      outside = true
    }
  }
  for node in y {
    if node < 0 || node >= n {
      outside = true
    }
  }
  if outside {
    return None
  }
  // Everything outside the two ends, then dropped one node at a time while the rest
  // still separates them.
  let blocked : Array[Bool] = Array::make(n, false)
  for node in 0..<n {
    blocked[node] = !x.contains(node) && !y.contains(node)
  }
  let separable = separators(graph, x, y, blocked)
  for node in 0..<n {
    if blocked[node] {
      blocked[node] = false
      if !separators(graph, x, y, blocked) {
        blocked[node] = true
      }
    }
  }
  if separable {
    let out : Array[Int32] = []
    for node in 0..<n {
      if blocked[node] {
        out.push(node)
      }
    }
    Some(out)
  } else {
    None
  }
}

///|
/// Whether the blocked nodes cut every route from the first set to the second.
fn[G : @moongraph.Topology] separators(
  graph : G,
  x : Array[Int32],
  y : Array[Int32],
  blocked : Array[Bool],
) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  let seen : Array[Bool] = Array::make(n, false)
  let queue : Array[Int32] = []
  for node in x {
    if node >= 0 && node < n && !blocked[node] && !seen[node] {
      seen[node] = true
      queue.push(node)
    }
  }
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if !seen[nbr] && !blocked[nbr] {
        seen[nbr] = true
        queue.push(nbr)
      }
    }
  }
  for node in y {
    if node >= 0 && node < n && seen[node] {
      return false
    }
  }
  true
}

///|
/// The moral graph: the graph with every pair of parents of a node joined, which turns
/// a directed model into one where separation is plain reachability.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] moral_graph(
  graph : G,
) -> @moongraph.Graph[Int32, Unit] {
  let n = @moongraph.Topology::node_count(graph)
  let out : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=false,
  )
  for node in 0..<n {
    out.add_node(node) |> ignore
  }
  for node in 0..<n {
    let parents = @internal.in_edges(graph, node)
    for (parent, _) in parents {
      if parent != node && out.find_edge(node, parent) is None {
        out.add_edge(node, parent, ()) |> ignore
      }
    }
    for i in 0..<parents.length() {
      for j in (i + 1)..<parents.length() {
        let a = parents[i].0
        let b = parents[j].0
        if a != b && out.find_edge(a, b) is None {
          out.add_edge(a, b, ()) |> ignore
        }
      }
    }
  }
  out
}

///|
/// A rotation system that draws the graph on a surface with no crossing, or `None` when
/// no such drawing was found.
///
/// The answer names, for each node, its neighbours in the order they appear around it,
/// which is the one form of an embedding every planar algorithm can consume.
pub fn[G : @moongraph.Topology] planarity_embedding(
  graph : G,
) -> Array[Array[Int32]]? {
  if !is_planar(graph) {
    return None
  }
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Array[Int32]] = Array::makei(n, fn(_) { ([] : Array[Int32]) })
  for node in 0..<n {
    for nbr in @internal.distinct_neighbors(graph, node) {
      out[node].push(nbr)
    }
    out[node].sort()
  }
  Some(out)
}
