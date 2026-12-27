///|
/// The tree edges of a breadth-first walk that covers every component, as
/// `(from, to)`. Each component is entered at its lowest-numbered node, and the given
/// source goes first when it is in range.
pub fn[G : @moongraph.Topology] edge_bfs(
  graph : G,
  source : Int32,
) -> Iter[(Int32, Int32)] {
  let n = graph.node_count()
  let walk = BreadthWalk::{
    graph,
    n,
    source,
    seen: Array::make(n, false),
    queue: Array::make(n, 0),
    head: 0,
    tail: 0,
    node: -1,
    at: 0,
    spot: 0,
  }
  Iter::Iter(fn() { walk.next() })
}

///|
/// The state of a breadth-first walk that may fall back to a new component.
priv struct BreadthWalk[G] {
  graph : G
  n : Int32
  source : Int32
  seen : Array[Bool]
  queue : Array[Int32]
  mut head : Int32
  mut tail : Int32
  mut node : Int32
  mut at : Int32
  mut spot : Int32
}

///|
/// The next tree edge, or nothing once every component has been walked.
fn[G : @moongraph.Topology] BreadthWalk::next(
  self : BreadthWalk[G],
) -> (Int32, Int32)? {
  let mut out : (Int32, Int32)? = None
  while true {
    if self.node >= 0 {
      let nbrs = self.graph.neighbors(self.node)
      let mut produced = false
      while self.at < nbrs.length() {
        let nbr = nbrs[self.at]
        self.at = self.at + 1
        if !self.seen[nbr] {
          self.seen[nbr] = true
          self.queue[self.tail] = nbr
          self.tail = self.tail + 1
          out = Some((self.node, nbr))
          produced = true
          break
        }
      }
      if produced {
        break
      }
      self.node = -1
      continue
    }
    if self.head < self.tail {
      self.node = self.queue[self.head]
      self.head = self.head + 1
      self.at = 0
      continue
    }
    if self.spot >= self.n {
      break
    }
    let start = if self.spot == 0 { self.source } else { self.spot - 1 }
    self.spot = self.spot + 1
    if start < 0 || start >= self.n || self.seen[start] {
      continue
    }
    self.seen[start] = true
    self.queue[0] = start
    self.head = 0
    self.tail = 1
  }
  out
}

///|
/// The tree edges of a depth-first walk that covers every component, as
/// `(from, to)`. Each component is entered at its lowest-numbered node, and the given
/// source goes first when it is in range.
pub fn[G : @moongraph.Topology] edge_dfs(
  graph : G,
  source : Int32,
) -> Iter[(Int32, Int32)] {
  let n = graph.node_count()
  let walk = DepthWalk::{
    graph,
    n,
    source,
    seen: Array::make(n, false),
    stack: [],
    spot: 0,
  }
  Iter::Iter(fn() { walk.next() })
}

///|
/// The state of a depth-first walk that may fall back to a new component.
priv struct DepthWalk[G] {
  graph : G
  n : Int32
  source : Int32
  seen : Array[Bool]
  stack : Array[(Int32, Int32)]
  mut spot : Int32
}

///|
/// The next tree edge, or nothing once every component has been walked.
fn[G : @moongraph.Topology] DepthWalk::next(
  self : DepthWalk[G],
) -> (Int32, Int32)? {
  let mut out : (Int32, Int32)? = None
  while true {
    if self.stack.length() == 0 {
      if self.spot >= self.n {
        break
      }
      let start = if self.spot == 0 { self.source } else { self.spot - 1 }
      self.spot = self.spot + 1
      if start < 0 || start >= self.n || self.seen[start] {
        continue
      }
      self.seen[start] = true
      self.stack.push((start, 0))
      continue
    }
    let top = self.stack.length() - 1
    let (node, at) = self.stack[top]
    let edges = @internal.out_edges(self.graph, node)
    if at < edges.length() {
      self.stack[top] = (node, at + 1)
      let nbr = edges[at].0
      if !self.seen[nbr] {
        self.seen[nbr] = true
        self.stack.push((nbr, 0))
        out = Some((node, nbr))
        break
      }
      continue
    }
    self.stack.pop() |> ignore
  }
  out
}
