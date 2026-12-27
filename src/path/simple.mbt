///|
/// Every simple route between two nodes, as node sequences, source first.
///
/// Exponential by nature and lazy by construction: a caller takes the first few,
/// or stops, without paying for the rest. The walk visits edges in ascending
/// neighbour number, so the sequence of routes is the same on every run.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2), (0, 2)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   let routes = @path.all_simple(g, 0, 2).collect()
///   assert_eq(routes, [[0, 1, 2], [0, 2]])
/// }
/// ```
pub fn[G : @moongraph.Topology] all_simple(
  graph : G,
  from : Int32,
  to : Int32,
) -> Iter[Array[Int32]] {
  let n = graph.node_count()
  if from < 0 || from >= n || to < 0 || to >= n {
    return ([] : Array[Array[Int32]]).iter()
  }
  let walk = SimpleWalk::{
    graph,
    source: from,
    target: to,
    on_path: Array::make(n, false),
    path: [],
    edges_path: [],
    stack: [],
    started: false,
    done: false,
  }
  Iter::Iter(fn() { walk.next_nodes() })
}

///|
/// The same routes, named by edge number instead of by node.
pub fn[G : @moongraph.Topology] all_simple_edges(
  graph : G,
  from : Int32,
  to : Int32,
) -> Iter[Array[Int32]] {
  let n = graph.node_count()
  if from < 0 || from >= n || to < 0 || to >= n {
    return ([] : Array[Array[Int32]]).iter()
  }
  let walk = SimpleWalk::{
    graph,
    source: from,
    target: to,
    on_path: Array::make(n, false),
    path: [],
    edges_path: [],
    stack: [],
    started: false,
    done: false,
  }
  Iter::Iter(fn() { walk.next_edges() })
}

///|
/// The state of a lazy enumeration of simple routes, advanced one route per call.
///
/// The stack holds one frame per node on the current route: the node, its sorted
/// edges, and how many of them have been tried. That is the recursion of the
/// textbook algorithm written out, which is what lets the enumeration pause
/// between routes instead of building every one up front.
priv struct SimpleWalk[G] {
  graph : G
  source : Int32
  target : Int32
  on_path : Array[Bool]
  path : Array[Int32]
  edges_path : Array[Int32]
  stack : Array[(Int32, Array[(Int32, Int32)], Int32)]
  mut started : Bool
  mut done : Bool
}

///|
fn[G : @moongraph.Topology] SimpleWalk::next_nodes(
  self : SimpleWalk[G],
) -> Array[Int32]? {
  match self.advance() {
    Some((route, _)) => Some(route)
    None => None
  }
}

///|
fn[G : @moongraph.Topology] SimpleWalk::next_edges(
  self : SimpleWalk[G],
) -> Array[Int32]? {
  match self.advance() {
    Some((_, edges)) => Some(edges)
    None => None
  }
}

///|
/// One step of the walk: the next complete route, or nothing when every branch has
/// been tried.
fn[G : @moongraph.Topology] SimpleWalk::advance(
  self : SimpleWalk[G],
) -> (Array[Int32], Array[Int32])? {
  if self.done {
    return None
  }
  if !self.started {
    self.started = true
    if self.source == self.target {
      self.done = true
      return Some(([self.source], []))
    }
    self.on_path[self.source] = true
    self.path.push(self.source)
    self.stack.push(
      (self.source, @internal.out_edges(self.graph, self.source), 0),
    )
  }
  while self.stack.length() > 0 {
    let top = self.stack.length() - 1
    let (node, edges, at) = self.stack[top]
    if at < edges.length() {
      self.stack[top] = (node, edges, at + 1)
      let (nbr, eid) = edges[at]
      if !self.on_path[nbr] {
        if nbr == self.target {
          let route = self.path.copy()
          route.push(self.target)
          let used = self.edges_path.copy()
          used.push(eid)
          return Some((route, used))
        }
        self.on_path[nbr] = true
        self.path.push(nbr)
        self.edges_path.push(eid)
        self.stack.push((nbr, @internal.out_edges(self.graph, nbr), 0))
      }
    } else {
      self.on_path[node] = false
      self.path.pop() |> ignore
      self.edges_path.pop() |> ignore
      self.stack.pop() |> ignore
    }
  }
  self.done = true
  None
}

///|
/// Whether a node sequence is a simple path: every node distinct, and every
/// consecutive pair joined by an edge.
pub fn[G : @moongraph.Topology] is_simple_path(
  graph : G,
  path : Array[Int32],
) -> Bool {
  if path.length() == 0 {
    return false
  }
  let seen : Array[Int32] = []
  for node in path {
    if node < 0 || node >= graph.node_count() {
      return false
    }
    if seen.contains(node) {
      return false
    }
    seen.push(node)
  }
  for i in 1..<path.length() {
    let nbrs = graph.neighbors(path[i - 1])
    let mut joined = false
    for nbr in nbrs {
      if nbr == path[i] {
        joined = true
        break
      }
    }
    if !joined {
      return false
    }
  }
  true
}
