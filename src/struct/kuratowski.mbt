///|
/// Integrates the return edges of `edge` into the pair of its parent, and answers
/// whether they fit.
fn Planarity::add_constraints(
  self : Planarity,
  edge : Int32,
  parent : Int32,
) -> Bool {
  let made = self.new_pair()
  let joined = self.pairs[made]
  // The return edges of `edge` are merged into the right side of the new pair.
  while self.stack.length() > 0 {
    let other = self.stack.pop().unwrap()
    if self.pairs[other].left_low >= 0 {
      swap_sides(self.pairs[other])
    }
    if self.pairs[other].left_low >= 0 {
      // A pair that needs both sides is a crossing that cannot be drawn away.
      return false
    }
    if self.lowpt[self.pairs[other].right_low] > self.lowpt[parent] {
      if joined.right_low < 0 {
        joined.right_high = self.pairs[other].right_high
      } else {
        self.link(joined.right_low, self.pairs[other].right_high)
      }
      joined.right_low = self.pairs[other].right_low
    } else {
      // The interval stops at the parent: everything below it stays where it is.
      self.link(self.pairs[other].right_low, self.lowpt_edge[parent])
    }
    if self.top() == self.bottom[edge] {
      break
    }
  }
  // Return edges of the earlier children that conflict with this one go to the left.
  while self.stack.length() > 0 &&
        (
          self.left_conflicts(self.top(), edge) ||
          self.right_conflicts(self.top(), edge)
        ) {
    let other = self.stack.pop().unwrap()
    if self.right_conflicts(other, edge) {
      swap_sides(self.pairs[other])
    }
    if self.right_conflicts(other, edge) {
      return false
    }
    self.link(joined.right_low, self.pairs[other].right_high)
    if self.pairs[other].right_low >= 0 {
      joined.right_low = self.pairs[other].right_low
    }
    if joined.left_low < 0 {
      joined.left_high = self.pairs[other].left_high
    } else {
      self.link(joined.left_low, self.pairs[other].left_high)
    }
    joined.left_low = self.pairs[other].left_low
  }
  if joined.left_low >= 0 || joined.right_low >= 0 {
    self.stack.push(made)
  }
  true
}

///|
/// Drops the return edges that end at the parent of `edge`, which is finished once
/// its whole subtree has been tested.
fn Planarity::remove_back_edges(self : Planarity, edge : Int32) -> Unit {
  let parent = self.tail[edge]
  while self.stack.length() > 0 &&
        self.lowest(self.top()) == self.height[parent] {
    self.stack.pop() |> ignore
  }
  if self.stack.length() > 0 {
    let picked = self.stack.pop().unwrap()
    let held = self.pairs[picked]
    // Cut the left interval short where it ends at the parent.
    while held.left_high >= 0 && self.head[held.left_high] == parent {
      held.left_high = self.up[held.left_high]
    }
    if held.left_high < 0 && held.left_low >= 0 {
      self.link(held.left_low, held.right_low)
      held.left_low = -1
    }
    while held.right_high >= 0 && self.head[held.right_high] == parent {
      held.right_high = self.up[held.right_high]
    }
    if held.right_high < 0 && held.right_low >= 0 {
      self.link(held.right_low, held.left_low)
      held.right_low = -1
    }
    self.stack.push(picked)
  }
  if self.lowpt[edge] < self.height[parent] {
    // The side of an edge is the side of its highest return edge.
    let top = self.top()
    let left = if top >= 0 { self.pairs[top].left_high } else { -1 }
    let right = if top >= 0 { self.pairs[top].right_high } else { -1 }
    if left >= 0 && (right < 0 || self.lowpt[left] > self.lowpt[right]) {
      self.up[edge] = left
    } else {
      self.up[edge] = right
    }
  }
}

///|
/// The test itself, from one root of the search.
fn Planarity::walk(self : Planarity, root : Int32, at : Array[Int32]) -> Bool {
  let work : Array[(Int32, Int32)] = [(root, -1)]
  while work.length() > 0 {
    let (node, pending) = work.pop().unwrap()
    let taken = self.parent[node]
    let mut skip = pending
    let mut descended = false
    while at[node] < self.ordered[node].length() {
      let edge = self.ordered[node][at[node]]
      if skip == edge {
        skip = -1
      } else {
        self.bottom[edge] = self.top()
        let child = self.head[edge]
        if edge == self.parent[child] {
          // Test the subtree before the edge that leads into it.
          work.push((node, edge))
          work.push((child, -1))
          descended = true
          break
        }
        self.lowpt_edge[edge] = edge
        let pair = self.new_pair()
        self.pairs[pair].right_high = edge
        self.pairs[pair].right_low = edge
        self.stack.push(pair)
      }
      if self.lowpt[edge] < self.height[node] {
        if at[node] == 0 {
          // The first edge keeps the side of the whole subtree.
          self.lowpt_edge[taken] = self.lowpt_edge[edge]
        } else if !self.add_constraints(edge, taken) {
          return false
        }
      }
      at[node] = at[node] + 1
    }
    if !descended && taken >= 0 {
      self.remove_back_edges(taken)
    }
  }
  true
}

///|
/// Runs the orientation and the test, and answers whether the graph is planar.
///
/// `adjacency` holds one entry per edge, `(neighbour, edge number)`, sorted by
/// neighbour, and every node must appear in it even when it has no edges.
fn planar_with(adjacency : Array[Array[(Int32, Int32)]], edges : Int32) -> Bool {
  let count = adjacency.length()
  let state = Planarity::new(count, edges)
  state.orient(adjacency)
  state.order()
  let at : Array[Int32] = Array::make(count, 0)
  for root in state.roots {
    if !state.walk(root, at) {
      return false
    }
  }
  true
}

///|
/// Extracts a minimal non-planar Kuratowski obstruction subgraph (homeomorphic
/// to `K_5` or `K_{3,3}`) as an array of undirected edges `(u, v)`, or returns
/// `None` if the graph is planar.
pub fn[G : @moongraph.Topology] kuratowski_subgraph(
  graph : G,
) -> Array[(Int32, Int32)]? {
  if is_planar(graph) {
    return None
  }
  let n = @moongraph.Topology::node_count(graph).to_int()
  let seen : Map[Int32, Bool] = Map([])
  let edges : Array[(Int32, Int32)] = []
  let m = @moongraph.Topology::edge_count(graph)
  for e in 0..<m {
    let (ua, va) = graph.endpoints(e)
    let u = ua.to_int()
    let v = va.to_int()
    if u < 0 || v < 0 || u >= n || v >= n || u == v {
      continue
    }
    let a = if u < v { u } else { v }
    let b = if u < v { v } else { u }
    let key = a * n + b
    if seen.get(key).unwrap_or(false) {
      continue
    }
    seen[key] = true
    edges.push((a, b))
  }
  let keep = Array::make(edges.length(), true)
  fn still_nonplanar() -> Bool {
    let adj : Array[Array[(Int32, Int32)]] = Array::makei(n, fn(_) { [] })
    let mut eid : Int32 = 0
    for i = 0; i < edges.length(); i = i + 1 {
      if !keep[i] {
        continue
      }
      let (u, v) = edges[i]
      adj[u.to_int()].push((v, eid))
      adj[v.to_int()].push((u, eid))
      eid = eid + 1
    }
    for i = 0; i < n; i = i + 1 {
      adj[i].sort_by(fn(x, y) { if x.0 != y.0 { x.0 - y.0 } else { x.1 - y.1 } })
    }
    !planar_with(adj, eid)
  }

  for i = 0; i < edges.length(); i = i + 1 {
    keep[i] = false
    if !still_nonplanar() {
      keep[i] = true
    }
  }
  let out : Array[(Int32, Int32)] = []
  for i = 0; i < edges.length(); i = i + 1 {
    if keep[i] {
      out.push(edges[i])
    }
  }
  Some(out)
}
