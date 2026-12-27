// Orders and closures of a directed acyclic graph.

///|
/// A node order in which every edge points forward.
///
/// Refuses `Cycle` carrying a witness, because a partial order that silently drops
/// the edges it cannot place is how a build system ships a broken release order.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (0, 2), (1, 3), (2, 3)],
///     node=(),
///     edge=(),
///   )
///   assert_eq(@dag.topological_order(g), [0, 1, 2, 3])
/// }
/// ```
pub fn[G : @moongraph.Topology] topological_order(
  graph : G,
) -> Array[Int32] raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  let indegree : Array[Int32] = Array::make(n, 0)
  for node in 0..<n {
    for _ in graph.neighbors(node) {
      // Counted below, per edge, so parallel edges are counted separately.
      ()
    }
    let nbrs = graph.neighbors(node)
    for at in 0..<nbrs.length() {
      indegree[nbrs[at]] = indegree[nbrs[at]] + 1
    }
  }
  let queue : Array[Int32] = []
  for node in 0..<n {
    if indegree[node] == 0 {
      queue.push(node)
    }
  }
  let out : Array[Int32] = []
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    out.push(node)
    for nbr in graph.neighbors(node) {
      indegree[nbr] = indegree[nbr] - 1
      if indegree[nbr] == 0 {
        queue.push(nbr)
      }
    }
  }
  if out.length() < n {
    raise @moongraph.Refused::Cycle(nodes=cycle_witness(graph, indegree))
  }
  out
}

///|
/// A cycle among the nodes that were never released, first and last equal.
///
/// Every unreleased node has an unreleased predecessor, so a depth-first walk that
/// stays inside that set must close on itself; the walk is restarted from each
/// unreleased node in turn because the first one tried may only sit downstream of
/// the cycle rather than on it.
fn[G : @moongraph.Topology] cycle_witness(
  graph : G,
  indegree : Array[Int32],
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  for start in 0..<n {
    if indegree[start] <= 0 {
      continue
    }
    let state : Array[Int32] = Array::make(n, 0)
    let stack : Array[Int32] = []
    let path : Array[Int32] = []
    let witness = walk_for_cycle(graph, start, indegree, state, stack, path)
    if witness.length() > 0 {
      return witness
    }
  }
  [0, 0]
}

///|
fn[G : @moongraph.Topology] walk_for_cycle(
  graph : G,
  start : Int32,
  indegree : Array[Int32],
  state : Array[Int32],
  stack : Array[Int32],
  path : Array[Int32],
) -> Array[Int32] {
  if state[start] == 1 {
    // Found the closing edge: the cycle is the path from where the node was
    // entered down to the current end, closed again by the node itself.
    let out : Array[Int32] = []
    let mut at = 0
    while at < path.length() && path[at] != start {
      at = at + 1
    }
    let mut keep = at
    while keep < path.length() {
      out.push(path[keep])
      keep = keep + 1
    }
    out.push(start)
    return out
  }
  if state[start] == 2 {
    return []
  }
  state[start] = 1
  path.push(start)
  for nbr in graph.neighbors(start) {
    if indegree[nbr] > 0 {
      let found = walk_for_cycle(graph, nbr, indegree, state, stack, path)
      if found.length() > 0 {
        return found
      }
    }
  }
  path.pop() |> ignore
  state[start] = 2
  []
}

///|
/// Whether the graph has no cycle.
pub fn[G : @moongraph.Topology] is_dag(graph : G) -> Bool {
  try {
    topological_order(graph) |> ignore
    true
  } catch {
    @moongraph.Refused::Cycle(_) => false
    _ => false
  }
}

///|
/// The smallest-numbered node that is ready at every step, which is the
/// lexicographically smallest topological order.
pub fn[G : @moongraph.Topology] topological_smallest(
  graph : G,
) -> Array[Int32] raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  let indegree : Array[Int32] = Array::make(n, 0)
  for node in 0..<n {
    let nbrs = graph.neighbors(node)
    for at in 0..<nbrs.length() {
      indegree[nbrs[at]] = indegree[nbrs[at]] + 1
    }
  }
  let heap = @moonstl.PairingHeap::new_by(cmp=@internal.entry_cmp)
  for node in 0..<n {
    if indegree[node] == 0 {
      heap.insert((node.to_double(), node)) |> ignore
    }
  }
  let out : Array[Int32] = []
  while heap.pop() is Some((_, node)) {
    out.push(node)
    for nbr in graph.neighbors(node) {
      indegree[nbr] = indegree[nbr] - 1
      if indegree[nbr] == 0 {
        heap.insert((nbr.to_double(), nbr)) |> ignore
      }
    }
  }
  if out.length() < n {
    raise @moongraph.Refused::Cycle(nodes=cycle_witness(graph, indegree))
  }
  out
}

///|
/// The order cut into generations: every node of a generation has all of its
/// predecessors in earlier generations.
///
/// Each generation is ascending, and the generations are in order, so this is also
/// a valid topological order read row by row.
pub fn[G : @moongraph.Topology] topological_generations(
  graph : G,
) -> Array[Array[Int32]] raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  let indegree : Array[Int32] = Array::make(n, 0)
  for node in 0..<n {
    let nbrs = graph.neighbors(node)
    for at in 0..<nbrs.length() {
      indegree[nbrs[at]] = indegree[nbrs[at]] + 1
    }
  }
  let mut layer : Array[Int32] = []
  for node in 0..<n {
    if indegree[node] == 0 {
      layer.push(node)
    }
  }
  let out : Array[Array[Int32]] = []
  let mut placed = 0
  while layer.length() > 0 {
    layer.sort()
    out.push(layer.copy())
    placed = placed + layer.length()
    let next : Array[Int32] = []
    for node in layer {
      for nbr in graph.neighbors(node) {
        indegree[nbr] = indegree[nbr] - 1
        if indegree[nbr] == 0 {
          next.push(nbr)
        }
      }
    }
    layer = next
  }
  if placed < n {
    raise @moongraph.Refused::Cycle(nodes=cycle_witness(graph, indegree))
  }
  out
}

///|
/// Every topological order, in lexicographic order of the node sequences.
///
/// The count grows factorially, so the walk keeps one order in hand and works out the
/// next one when it is asked for: a caller that stops after ten orders never pays for
/// the rest.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (0, 2)],
///     node=(),
///     edge=(),
///     directed=true,
///   )
///   let orders = @dag.all_topological_orders(g).collect()
///   assert_eq(orders, [[0, 1, 2], [0, 2, 1]])
/// }
/// ```
pub fn[G : @moongraph.Topology] all_topological_orders(
  graph : G,
) -> Iter[Array[Int32]] {
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    return Iter::singleton(([] : Array[Int32]))
  }
  let base : Array[Int32] = Array::make(n, 0)
  for node in 0..<n {
    let nbrs = graph.neighbors(node)
    for at in 0..<nbrs.length() {
      base[nbrs[at]] = base[nbrs[at]] + 1
    }
  }
  let walk = OrderWalk::{
    graph,
    n,
    indegree: base.copy(),
    used: Array::make(n, false),
    prefix: [],
    cursor: Array::make(n, 0),
  }
  Iter::Iter(fn() { walk.next() })
}

///|
/// The state of the enumeration: the order built so far, how many candidates have been
/// tried at each depth, and the in-degrees that decide who may come next.
priv struct OrderWalk[G] {
  graph : G
  n : Int32
  indegree : Array[Int32]
  used : Array[Bool]
  prefix : Array[Int32]
  cursor : Array[Int32]
}

///|
/// The next order, or nothing when every branch has been tried.
fn[G : @moongraph.Topology] OrderWalk::next(
  self : OrderWalk[G],
) -> Array[Int32]? {
  let mut out : Array[Int32]? = None
  while true {
    if self.prefix.length() == self.n {
      out = Some(self.prefix.copy())
      // Step back one place so that the next call can take the next branch.
      self.rewind()
      break
    }
    let depth = self.prefix.length()
    let mut placed = false
    while self.cursor[depth] < self.n {
      let node = self.cursor[depth]
      self.cursor[depth] = node + 1
      if !self.used[node] && self.indegree[node] == 0 {
        self.used[node] = true
        self.prefix.push(node)
        if depth + 1 < self.n {
          self.cursor[depth + 1] = 0
        }
        for nbr in self.graph.neighbors(node) {
          self.indegree[nbr] = self.indegree[nbr] - 1
        }
        placed = true
        break
      }
    }
    if !placed {
      if depth == 0 {
        break
      }
      self.rewind()
    }
  }
  out
}

///|
/// Takes the last node back out of the order.
fn[G : @moongraph.Topology] OrderWalk::rewind(self : OrderWalk[G]) -> Unit {
  let node = self.prefix.pop().unwrap()
  self.used[node] = false
  for nbr in self.graph.neighbors(node) {
    self.indegree[nbr] = self.indegree[nbr] + 1
  }
}
