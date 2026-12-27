// Breadth-first and depth-first walks over any graph that implements
// `@moongraph.Topology`.
//
// Two rules run through the whole package. A walk visits the edges of a node in
// ascending neighbour number, then ascending edge number, so two walks over the
// same edges agree. And a walk from a node that is not there is a no-op rather
// than an error: there is nothing contradictory about asking.

///|
/// The preorder of a depth-first walk: a node is listed when the walk reaches it,
/// and its edges are visited in ascending neighbour number.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (0, 2), (1, 3)],
///     node=(),
///     edge=(),
///   )
///   assert_eq(@traverse.dfs(g, 0), [0, 1, 3, 2])
/// }
/// ```
pub fn[G : @moongraph.Topology] dfs(graph : G, source : Int32) -> Array[Int32] {
  let out : Array[Int32] = []
  let n = graph.node_count()
  if source < 0 || source >= n {
    return out
  }
  let seen : Array[Bool] = Array::make(n, false)
  let stack : Array[(Int32, Int32)] = [(source, 0)]
  seen[source] = true
  out.push(source)
  while stack.length() > 0 {
    let top = stack.length() - 1
    let (node, at) = stack[top]
    let edges = @internal.out_edges(graph, node)
    if at < edges.length() {
      stack[top] = (node, at + 1)
      let nbr = edges[at].0
      if !seen[nbr] {
        seen[nbr] = true
        out.push(nbr)
        stack.push((nbr, 0))
      }
    } else {
      stack.pop() |> ignore
    }
  }
  out
}

///|
/// The postorder of the same walk: a node is listed after all of its descendants.
pub fn[G : @moongraph.Topology] dfs_postorder(
  graph : G,
  source : Int32,
) -> Array[Int32] {
  let out : Array[Int32] = []
  let n = graph.node_count()
  if source < 0 || source >= n {
    return out
  }
  let seen : Array[Bool] = Array::make(n, false)
  let stack : Array[(Int32, Int32)] = [(source, 0)]
  seen[source] = true
  while stack.length() > 0 {
    let top = stack.length() - 1
    let (node, at) = stack[top]
    let edges = @internal.out_edges(graph, node)
    if at < edges.length() {
      stack[top] = (node, at + 1)
      let nbr = edges[at].0
      if !seen[nbr] {
        seen[nbr] = true
        stack.push((nbr, 0))
      }
    } else {
      out.push(node)
      stack.pop() |> ignore
    }
  }
  out
}

///|
/// The depth-first forest from one source, as distances (how many edges deep) and
/// parents.
pub fn[G : @moongraph.Topology] dfs_tree(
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
  let seen : Array[Bool] = Array::make(n, false)
  let stack : Array[(Int32, Int32)] = [(source, 0)]
  seen[source] = true
  depth[source] = 0
  distance[source] = Some(0.0)
  while stack.length() > 0 {
    let top = stack.length() - 1
    let (node, at) = stack[top]
    let edges = @internal.out_edges(graph, node)
    if at < edges.length() {
      stack[top] = (node, at + 1)
      let nbr = edges[at].0
      if !seen[nbr] {
        seen[nbr] = true
        depth[nbr] = depth[node] + 1
        distance[nbr] = Some(depth[nbr].to_double())
        previous[nbr] = Some(node)
        stack.push((nbr, 0))
      }
    } else {
      stack.pop() |> ignore
    }
  }
  @moongraph.Paths::{ distance, previous, }
}

///|
/// Every edge a depth-first walk looks at, as `(from, to, kind)`.
///
/// `kind` is 0 for a tree edge (the one that discovered `to`), 1 for an edge to a
/// node that is already finished, and 2 for an edge back to a node still on the
/// walk's stack.
pub fn[G : @moongraph.Topology] dfs_labeled(
  graph : G,
  source : Int32,
) -> Array[(Int32, Int32, Int32)] {
  let out : Array[(Int32, Int32, Int32)] = []
  let n = graph.node_count()
  if source < 0 || source >= n {
    return out
  }
  // 0 white, 1 on the stack, 2 finished
  let state : Array[Int32] = Array::make(n, 0)
  let stack : Array[(Int32, Int32)] = [(source, 0)]
  state[source] = 1
  while stack.length() > 0 {
    let top = stack.length() - 1
    let (node, at) = stack[top]
    let edges = @internal.out_edges(graph, node)
    if at < edges.length() {
      stack[top] = (node, at + 1)
      let (nbr, _) = edges[at]
      if state[nbr] == 0 {
        state[nbr] = 1
        out.push((node, nbr, 0))
        stack.push((nbr, 0))
      } else if state[nbr] == 1 {
        out.push((node, nbr, 2))
      } else {
        out.push((node, nbr, 1))
      }
    } else {
      state[node] = 2
      stack.pop() |> ignore
    }
  }
  out
}

///|
/// A depth first walk reported as one event per step: entering a node, looking at an
/// edge to a node already on the stack, looking at an edge to a node already finished,
/// and leaving a node.
///
/// The walk holds its place between calls, so a caller that stops after ten events
/// stops the walk too.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1)],
///     node=(),
///     edge=(),
///   )
///   let events = @traverse.dfs_events(g, 0).collect()
///   assert_eq(events.length(), 4)
/// }
/// ```
pub fn[G : @moongraph.Topology] dfs_events(
  graph : G,
  source : Int32,
) -> Iter[Event] {
  let n = graph.node_count()
  if source < 0 || source >= n {
    return Iter::empty()
  }
  let walk = EventWalk::{
    graph,
    source,
    state: Array::make(n, 0),
    stack: [(source, 0)],
    started: false,
  }
  Iter::Iter(fn() { walk.next() })
}

///|
/// The state of the event walk: 0 for a node not reached, 1 for a node on the stack,
/// 2 for a finished node, and one frame per node on the stack.
priv struct EventWalk[G] {
  graph : G
  source : Int32
  state : Array[Int32]
  stack : Array[(Int32, Int32)]
  mut started : Bool
}

///|
/// The next event, or nothing once the walk has left its last node.
fn[G : @moongraph.Topology] EventWalk::next(self : EventWalk[G]) -> Event? {
  let mut out : Event? = None
  if !self.started {
    self.started = true
    self.state[self.source] = 1
    out = Some(Enter(node=self.source))
    return out
  }
  while self.stack.length() > 0 {
    let top = self.stack.length() - 1
    let (node, at) = self.stack[top]
    let edges = @internal.out_edges(self.graph, node)
    if at < edges.length() {
      self.stack[top] = (node, at + 1)
      let (nbr, eid) = edges[at]
      if self.state[nbr] == 0 {
        self.state[nbr] = 1
        self.stack.push((nbr, 0))
        out = Some(Enter(node=nbr))
        break
      }
      if self.state[nbr] == 1 {
        out = Some(Back(edge=eid, to=nbr))
        break
      }
      out = Some(Forward(edge=eid, to=nbr))
      break
    }
    self.state[node] = 2
    self.stack.pop() |> ignore
    out = Some(Leave(node~))
    break
  }
  out
}

///|
/// A moment in a depth-first walk.
#derive(Eq, @debug.Debug)
pub(all) enum Event {
  /// The walk reached the node for the first time.
  Enter(node~ : Int32)
  /// The walk finished the node: every edge out of it has been looked at.
  Leave(node~ : Int32)
  /// The walk looked at an edge to a node that is already finished.
  Forward(edge~ : Int32, to~ : Int32)
  /// The walk looked at an edge back to a node still on its stack, which is
  /// what a cycle in a directed graph looks like from inside.
  Back(edge~ : Int32, to~ : Int32)
}

///|
pub extend Event with Eq::{equal, not_equal}

///|
pub extend Event with @debug.Debug::{to_repr}
