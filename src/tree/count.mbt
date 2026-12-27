///|
/// Every distinct spanning tree.
///
/// Enumerated by exchanging one edge at a time, and handed out as the walk finds them:
/// the count is exponential, so a caller that wants the first few pays only for those.
/// The order is the walk's, not by weight — for the cheapest tree call
/// `minimum_spanning_tree` instead.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2), (0, 2)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   // Three edges, any two of which span: three trees.
///   assert_eq(@tree.spanning_trees(g).count(), 3)
/// }
/// ```
pub fn[G : @moongraph.Topology] spanning_trees(
  graph : G,
  weight? : (Int32) -> Double,
) -> Iter[@moongraph.Spanning] {
  let w = @internal.take_weight(weight)
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    return Iter::empty()
  }
  let walk = SpanningWalk::{
    graph,
    n,
    edges: ordered_edges(graph, w, true),
    w,
    chosen: [],
    frames: [],
    done: false,
  }
  Iter::Iter(fn() { walk.next() })
}

///|
/// The state of the enumeration of spanning trees.
priv struct SpanningWalk[G] {
  graph : G
  n : Int32
  edges : Array[Int32]
  w : (Int32) -> Double
  chosen : Array[Int32]
  frames : Array[TreeFrame]
  mut done : Bool
}

///|
/// The next tree, or nothing once every exchange has been tried.
fn[G : @moongraph.Topology] SpanningWalk::next(
  self : SpanningWalk[G],
) -> @moongraph.Spanning? {
  let mut out : @moongraph.Spanning? = None
  while !self.done {
    if self.frames.length() == 0 {
      self.frames.push({
        parts: @internal.disjoint_new(self.n),
        at: 0,
        edge: -1,
      })
      continue
    }
    if self.chosen.length() == self.n - 1 {
      out = Some({
        edges: self.chosen.copy(),
        weight: weight_of(self.chosen, self.w),
      })
      self.climb()
      break
    }
    let top = self.frames.length() - 1
    let mut branched = false
    while self.frames[top].at < self.edges.length() {
      let edge = self.edges[self.frames[top].at]
      self.frames[top].at = self.frames[top].at + 1
      let (a, b) = @moongraph.Topology::endpoints(self.graph, edge)
      if a < 0 || b < 0 || a >= self.n || b >= self.n {
        continue
      }
      if self.frames[top].parts.find(a) != self.frames[top].parts.find(b) {
        // Merging is not undoable on a shared forest, so each level keeps its own.
        let branch = self.frames[top].parts.copy()
        branch.union(a, b) |> ignore
        self.chosen.push(edge)
        self.frames.push({ parts: branch, at: self.frames[top].at, edge, })
        branched = true
        break
      }
    }
    if !branched {
      self.climb()
    }
  }
  out
}

///|
/// Steps back one level, dropping the edge that level had added.
fn[G] SpanningWalk::climb(self : SpanningWalk[G]) -> Unit {
  let frame = self.frames.pop().unwrap()
  if frame.edge >= 0 {
    self.chosen.pop() |> ignore
  }
  if self.frames.length() == 0 {
    self.done = true
  }
}

///|
fn weight_of(edges : Array[Int32], w : (Int32) -> Double) -> Double {
  let mut total = 0.0
  for edge in edges {
    total = total + w(edge)
  }
  total
}

///|
/// A spanning tree picked at random, by a random permutation of the edges fed to
/// Kruskal. Every tree is equally likely when the edges are shuffled uniformly.
pub fn[G : @moongraph.Topology] random_spanning(
  graph : G,
  rng~ : &@contract.Rng,
) -> @moongraph.Spanning {
  let n = @moongraph.Topology::node_count(graph)
  let edges : Array[Int32] = []
  for node in 0..<n {
    for edge in @moongraph.Topology::incident(graph, node) {
      if !edges.contains(edge) {
        edges.push(edge)
      }
    }
  }
  @moonrand.shuffle(rng, edges)
  let parts = @internal.disjoint_new(n)
  let chosen : Array[Int32] = []
  for edge in edges {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a >= 0 && b >= 0 && a < n && b < n && parts.union(a, b) {
      chosen.push(edge)
    }
  }
  { edges: chosen, weight: chosen.length().to_double(), }
}

///|
/// How many spanning trees the graph has, by Kirchhoff's determinant.
///
/// For a graph that is not connected the answer is 0, and for one node it is 1.
pub fn[G : @moongraph.Topology] spanning_count(graph : G) -> Double {
  let n = @moongraph.Topology::node_count(graph)
  if n <= 1 {
    return 1.0
  }
  // The reduced Laplacian: degree on the diagonal, -1 per edge off it.
  let size = n - 1
  let matrix : Array[Array[Double]] = Array::makei(size, fn(_) {
    Array::make(size, 0.0)
  })
  for node in 0..<n {
    let mut degree = 0.0
    for edge in @moongraph.Topology::incident(graph, node) {
      let (a, b) = @moongraph.Topology::endpoints(graph, edge)
      let other = if a == node { b } else { a }
      degree = degree + 1.0
      if node < size && other < size {
        matrix[node][other] = matrix[node][other] - 1.0
      }
    }
    if node < size {
      matrix[node][node] = matrix[node][node] + degree
    }
  }
  determinant(matrix)
}

///|
fn determinant(matrix : Array[Array[Double]]) -> Double {
  let n = matrix.length()
  let work : Array[Array[Double]] = Array::makei(n, fn(i) { matrix[i].copy() })
  let mut det = 1.0
  for column in 0..<n {
    let mut pivot = column
    for row in (column + 1)..<n {
      if absolute(work[row][column]) > absolute(work[pivot][column]) {
        pivot = row
      }
    }
    if absolute(work[pivot][column]) < 1.0e-12 {
      return 0.0
    }
    if pivot != column {
      let swap = work[pivot]
      work[pivot] = work[column]
      work[column] = swap
      det = -det
    }
    det = det * work[column][column]
    for row in (column + 1)..<n {
      let factor = work[row][column] / work[column][column]
      for i in column..<n {
        work[row][i] = work[row][i] - factor * work[column][i]
      }
    }
  }
  det
}

///|
fn absolute(value : Double) -> Double {
  if value < 0.0 {
    -value
  } else {
    value
  }
}
