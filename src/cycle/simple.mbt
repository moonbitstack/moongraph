///|
/// Every simple cycle, each reported once.
///
/// Johnson's walk with the blocking that keeps it from re-walking dead ends, written as
/// a machine that holds its place: a caller that stops after ten cycles never pays for
/// the rest. An undirected cycle and its reverse are the same cycle, and only one of
/// them is reported.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1), (1, 2), (2, 0)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   assert_eq(@cycle.simple_cycles(g).collect(), [[0, 1, 2, 0]])
/// }
/// ```
pub fn[G : @moongraph.Topology] simple_cycles(graph : G) -> Iter[Array[Int32]] {
  let n = @moongraph.Topology::node_count(graph)
  let walk = CycleWalk::{
    graph,
    total: n,
    round: 0,
    next: 0,
    frames: [],
    path: [],
    blocked: Array::make(n, false),
    blocked_by: Array::makei(n, fn(_) { ([] : Array[Int32]) }),
    seen: [],
  }
  Iter::Iter(fn() { walk.next() })
}

///|
/// The state of the enumeration of simple cycles.
///
/// `start` is the node the current round looks for cycles through, and every cycle is
/// only looked for at its smallest node, which is what makes the rounds disjoint.
priv struct CycleWalk[G] {
  graph : G
  total : Int32
  mut round : Int32
  mut next : Int32
  frames : Array[CycleFrame]
  path : Array[Int32]
  blocked : Array[Bool]
  blocked_by : Array[Array[Int32]]
  seen : Array[String]
}

///|
/// The next cycle, or nothing once every node has had its round.
fn[G : @moongraph.Topology] CycleWalk::next(
  self : CycleWalk[G],
) -> Array[Int32]? {
  let mut out : Array[Int32]? = None
  while true {
    if self.frames.length() == 0 {
      if self.next >= self.total {
        break
      }
      self.round = self.next
      self.next = self.next + 1
      // The blocking is bookkeeping for one round only: a node that was a dead end
      // under one starting node says nothing about the next.
      for node in 0..<self.total {
        self.blocked[node] = false
        self.blocked_by[node] = ([] : Array[Int32])
      }
      self.enter(self.round)
      continue
    }
    let top = self.frames.length() - 1
    if self.frames[top].at >= self.frames[top].around.length() {
      self.leave()
      continue
    }
    let other = self.frames[top].around[self.frames[top].at]
    self.frames[top].at = self.frames[top].at + 1
    if other < self.round {
      continue
    }
    if other == self.round {
      // One edge walked there and back is not a cycle: in an undirected graph the
      // walk would otherwise report every edge as a two-node cycle.
      if self.path.length() == 2 && !@moongraph.Topology::directed(self.graph) {
        continue
      }
      let cycle = self.path.copy()
      cycle.push(self.round)
      self.frames[top].found = true
      let key = canonical_cycle(self.graph, cycle)
      if !self.seen.contains(key) {
        self.seen.push(key)
        out = Some(cycle)
        break
      }
      continue
    }
    if !self.blocked[other] {
      self.enter(other)
    }
  }
  out
}

///|
/// Steps into a node: it joins the path and is blocked until something below it works.
fn[G : @moongraph.Topology] CycleWalk::enter(
  self : CycleWalk[G],
  node : Int32,
) -> Unit {
  self.blocked[node] = true
  self.path.push(node)
  self.frames.push({
    node,
    around: @internal.distinct_neighbors(self.graph, node),
    at: 0,
    found: false,
  })
}

///|
/// Steps back out of the last node, unblocking it when a cycle was found below it.
fn[G] CycleWalk::leave(self : CycleWalk[G]) -> Unit {
  let frame = self.frames.pop().unwrap()
  let node = frame.node
  if frame.found {
    unblock(node, self.blocked, self.blocked_by)
  } else {
    // Nothing below this node leads back to the start, so it is blocked for the rest
    // of the round.
    for other in frame.around {
      if other >= self.round && !self.blocked_by[other].contains(node) {
        self.blocked_by[other].push(node)
      }
    }
  }
  self.path.pop() |> ignore
  self.blocked[node] = false
  if frame.found && self.frames.length() > 0 {
    self.frames[self.frames.length() - 1].found = true
  }
}

///|
/// Clears the block on a node and on every node that was only blocked because of it.
fn unblock(
  node : Int32,
  blocked : Array[Bool],
  blocked_by : Array[Array[Int32]],
) -> Unit {
  blocked[node] = false
  let waiting = blocked_by[node].copy()
  blocked_by[node] = ([] : Array[Int32])
  for other in waiting {
    if blocked[other] {
      unblock(other, blocked, blocked_by)
    }
  }
}

///|
/// A name for a cycle that does not depend on where it starts or which way it runs,
/// so an undirected cycle is reported once rather than once per direction.
fn[G : @moongraph.Topology] canonical_cycle(
  graph : G,
  cycle : Array[Int32],
) -> String {
  let body = if cycle.length() > 1 {
    cycle.exact_view(start=0, end=cycle.length() - 1).to_owned()
  } else {
    cycle.copy()
  }
  if body.length() == 0 {
    return ""
  }
  let mut smallest = 0
  for i in 1..<body.length() {
    if body[i] < body[smallest] {
      smallest = i
    }
  }
  let forward = rotate_text(body, smallest, 1)
  if @moongraph.Topology::directed(graph) {
    return forward
  }
  let backward = rotate_text(body, smallest, -1)
  if backward < forward {
    backward
  } else {
    forward
  }
}

///|
/// The cycle written out from `start`, stepping forward or backward.
fn rotate_text(body : Array[Int32], start : Int32, step : Int32) -> String {
  let n = body.length()
  let mut text = ""
  for i in 0..<n {
    let at = ((start + i * step) % n + n) % n
    text = text + body[at].to_string() + ","
  }
  text
}

///|
/// The cycles with no edge joining two of their own nodes.
///
/// `length_bound` caps how many nodes a cycle may run through; the default of 0 means
/// no cap. This filters the walk above one cycle at a time, so stopping early costs
/// nothing.
pub fn[G : @moongraph.Topology] chordless_cycles(
  graph : G,
  length_bound? : Int32,
) -> Iter[Array[Int32]] {
  let limit = match length_bound {
    Some(bound) => if bound > 2 { bound } else { 3 }
    None => 0
  }
  let inner = simple_cycles(graph)
  Iter::Iter(fn() { next_chordless(graph, inner, limit) })
}

///|
/// The next cycle from `inner` that has no chord and fits the length bound.
fn[G : @moongraph.Topology] next_chordless(
  graph : G,
  inner : Iter[Array[Int32]],
  limit : Int32,
) -> Array[Int32]? {
  let mut out : Array[Int32]? = None
  while true {
    match inner.next() {
      Some(cycle) =>
        // A reported cycle names its first node twice, so the number of nodes it
        // runs through is one less than its length.
        if (limit == 0 || cycle.length() - 1 <= limit) &&
          is_chordless(graph, cycle) {
          out = Some(cycle)
          break
        }
      None => break
    }
  }
  out
}

///|
/// Whether a cycle has no chord: no edge between two of its nodes that is not one
/// of its own edges.
fn[G : @moongraph.Topology] is_chordless(
  graph : G,
  cycle : Array[Int32],
) -> Bool {
  let body = if cycle.length() > 1 {
    cycle.exact_view(start=0, end=cycle.length() - 1).to_owned()
  } else {
    cycle.copy()
  }
  for i in 0..<body.length() {
    for j in (i + 2)..<body.length() {
      if i == 0 && j == body.length() - 1 {
        continue
      }
      for nbr in @moongraph.Topology::neighbors(graph, body[i]) {
        if nbr == body[j] {
          return false
        }
      }
    }
  }
  true
}
