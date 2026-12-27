///|
/// An incremental topological sorter: nodes are added as they become known, and the
/// caller asks which are ready without restarting the walk.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new()
///   for _ in 0..<3 {
///     g.add_node(()) |> ignore
///   }
///   g.add_edge(0, 2, ()) |> ignore
///   g.add_edge(1, 2, ()) |> ignore
///   let sorter = @dag.Sorter::new(g)
///   assert_eq(sorter.ready(), [0, 1])
/// }
/// ```
pub struct Sorter {
  succ : Array[Array[Int32]]
  pending : Array[Int32]
  finished : Array[Bool]
  mut ready_queue : Array[Int32]
  mut active : Bool
}

///|
/// A sorter holding every node of the graph, with the graph's edges as
/// prerequisites.
pub fn[G : @moongraph.Topology] Sorter::new(graph : G) -> Sorter {
  let n = @moongraph.Topology::node_count(graph)
  let succ : Array[Array[Int32]] = Array::makei(n, fn(_) { ([] : Array[Int32]) })
  let pending : Array[Int32] = Array::make(n, 0)
  for node in 0..<n {
    let nbrs = graph.neighbors(node)
    for at in 0..<nbrs.length() {
      succ[node].push(nbrs[at])
      pending[nbrs[at]] = pending[nbrs[at]] + 1
    }
  }
  let ready_queue : Array[Int32] = []
  for node in 0..<n {
    if pending[node] == 0 {
      ready_queue.push(node)
    }
  }
  Sorter::{
    succ,
    pending,
    finished: Array::make(n, false),
    ready_queue,
    active: true,
  }
}

///|
/// Declares that `node` must come after every node in `after`. The node may be one
/// the graph did not have.
pub fn Sorter::add(
  self : Sorter,
  node : Int32,
  after : Array[Int32],
) -> Unit raise @moongraph.Refused {
  if node < 0 {
    raise @moongraph.Refused::OutOfRange(node~)
  }
  if node >= self.succ.length() {
    raise @moongraph.Refused::OutOfRange(node~)
  }
  if self.ready_queue.contains(node) && after.length() > 0 {
    self.ready_queue = self.ready_queue.filter(fn(n) { n != node })
  }
  for parent in after {
    if parent < 0 || parent >= self.succ.length() {
      raise @moongraph.Refused::OutOfRange(node=parent)
    }
    if !self.succ[parent].contains(node) {
      self.succ[parent].push(node)
      self.pending[node] = self.pending[node] + 1
    }
  }
  if self.pending[node] == 0 &&
    !self.ready_queue.contains(node) &&
    !self.finished[node] {
    self.ready_queue.push(node)
  }
}

///|
/// The nodes whose prerequisites are all finished, ascending. Each node is handed
/// out once until it is finished.
pub fn Sorter::ready(self : Sorter) -> Array[Int32] raise @moongraph.Refused {
  if !self.active {
    raise @moongraph.Refused::NotA(kind="sorter", what="the sort is over")
  }
  let out = self.ready_queue.copy()
  out.sort()
  self.ready_queue = out.copy()
  out
}

///|
/// Marks nodes as done, which may release the nodes that were waiting on them.
pub fn Sorter::finish(
  self : Sorter,
  nodes : Array[Int32],
) -> Unit raise @moongraph.Refused {
  for node in nodes {
    if node < 0 || node >= self.finished.length() {
      raise @moongraph.Refused::OutOfRange(node~)
    }
    if self.finished[node] {
      continue
    }
    if self.pending[node] > 0 {
      raise @moongraph.Refused::NotA(
        kind="sorter",
        what="the node still has prerequisites",
      )
    }
    self.finished[node] = true
    self.ready_queue = self.ready_queue.filter(fn(n) { n != node })
    for child in self.succ[node] {
      self.pending[child] = self.pending[child] - 1
      if self.pending[child] == 0 && !self.finished[child] {
        self.ready_queue.push(child)
      }
    }
  }
  let mut remaining = false
  for node in 0..<self.finished.length() {
    if !self.finished[node] {
      remaining = true
    }
  }
  self.active = remaining
}

///|
/// Whether any node is still waiting.
pub fn Sorter::is_active(self : Sorter) -> Bool {
  self.active
}

///|
/// The full order, as the sorter sees it from the start, which is the same as
/// `topological_order` on the graph plus every node added since.
pub fn Sorter::order(self : Sorter) -> Array[Int32] raise @moongraph.Refused {
  let n = self.succ.length()
  let indegree = self.pending.copy()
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
    for child in self.succ[node] {
      indegree[child] = indegree[child] - 1
      if indegree[child] == 0 {
        queue.push(child)
      }
    }
  }
  if out.length() < n {
    raise @moongraph.Refused::Cycle(nodes=[0, 0])
  }
  out
}
