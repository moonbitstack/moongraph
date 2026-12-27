// Sleator-Tarjan Link-Cut Tree for dynamic forests: amortized O(log V) link,
// cut, evert (re-root), connectivity, LCA, point update, and associative
// monoid/semigroup path aggregation.

///|
/// Dynamic forest supporting online `link`, `cut`, `evert`, `connected`, `lca`,
/// node value updates `set`, and associative `path_aggregate(u, v)`.
pub struct LinkCutTree[V] {
  parent : Array[Int32]
  left : Array[Int32]
  right : Array[Int32]
  rev : Array[Bool]
  val : Array[V]
  agg : Array[V]
  combine : (V, V) -> V
}

///|
/// Creates a `LinkCutTree` of `node_count` isolated nodes initialized with
/// `init` and aggregated by associative operator `combine`.
pub fn[V] LinkCutTree::new(
  node_count : Int32,
  init : V,
  combine : (V, V) -> V,
) -> LinkCutTree[V] {
  let n = node_count.to_int()
  {
    parent: Array::make(n, -1),
    left: Array::make(n, -1),
    right: Array::make(n, -1),
    rev: Array::make(n, false),
    val: Array::make(n, init),
    agg: Array::make(n, init),
    combine,
  }
}

///|
fn[V] LinkCutTree::is_root(self : LinkCutTree[V], x : Int32) -> Bool {
  let p = self.parent[x]
  p < 0 || (self.left[p] != x && self.right[p] != x)
}

///|
fn[V] LinkCutTree::push(self : LinkCutTree[V], x : Int32) -> Unit {
  if self.rev[x] {
    self.rev[x] = false
    let l = self.left[x]
    let r = self.right[x]
    self.left[x] = r
    self.right[x] = l
    if l >= 0 {
      self.rev[l] = !self.rev[l]
    }
    if r >= 0 {
      self.rev[r] = !self.rev[r]
    }
  }
}

///|
fn[V] LinkCutTree::pull(self : LinkCutTree[V], x : Int32) -> Unit {
  let mut res = self.val[x]
  let l = self.left[x]
  if l >= 0 {
    res = (self.combine)(self.agg[l], res)
  }
  let r = self.right[x]
  if r >= 0 {
    res = (self.combine)(res, self.agg[r])
  }
  self.agg[x] = res
}

///|
fn[V] LinkCutTree::rotate(self : LinkCutTree[V], x : Int32) -> Unit {
  let y = self.parent[x]
  let z = self.parent[y]
  if !self.is_root(y) {
    if self.left[z] == y {
      self.left[z] = x
    } else {
      self.right[z] = x
    }
  }
  self.parent[x] = z
  if self.left[y] == x {
    let b = self.right[x]
    self.left[y] = b
    if b >= 0 {
      self.parent[b] = y
    }
    self.right[x] = y
    self.parent[y] = x
  } else {
    let b = self.left[x]
    self.right[y] = b
    if b >= 0 {
      self.parent[b] = y
    }
    self.left[x] = y
    self.parent[y] = x
  }
  self.pull(y)
  self.pull(x)
}

///|
fn[V] LinkCutTree::splay(self : LinkCutTree[V], x : Int32) -> Unit {
  let stk : Array[Int32] = [x]
  let mut cur = x
  while !self.is_root(cur) {
    cur = self.parent[cur]
    stk.push(cur)
  }
  while stk.length() > 0 {
    self.push(stk.pop().unwrap())
  }
  while !self.is_root(x) {
    let y = self.parent[x]
    if !self.is_root(y) {
      let z = self.parent[y]
      let same = (self.left[y] == x) == (self.left[z] == y)
      self.rotate(if same { y } else { x })
    }
    self.rotate(x)
  }
}

///|
fn[V] LinkCutTree::access(self : LinkCutTree[V], x : Int32) -> Int32 {
  let mut last = -1
  let mut cur = x
  while cur >= 0 {
    self.splay(cur)
    self.right[cur] = last
    self.pull(cur)
    last = cur
    cur = self.parent[cur]
  }
  self.splay(x)
  last
}

///|
/// Makes `node` the root of its represented tree.
pub fn[V] LinkCutTree::evert(self : LinkCutTree[V], node : Int32) -> Unit {
  let x = node.to_int()
  self.access(x) |> ignore
  self.rev[x] = !self.rev[x]
  self.push(x)
}

///|
/// Returns the root representative of `node`'s represented tree.
pub fn[V] LinkCutTree::find_root(self : LinkCutTree[V], node : Int32) -> Int32 {
  let x = node.to_int()
  self.access(x) |> ignore
  let mut cur = x
  while true {
    self.push(cur)
    if self.left[cur] < 0 {
      break
    }
    cur = self.left[cur]
  }
  self.splay(cur)
  cur
}

///|
/// Whether `u` and `v` belong to the same dynamic tree.
pub fn[V] LinkCutTree::connected(
  self : LinkCutTree[V],
  u : Int32,
  v : Int32,
) -> Bool {
  if u == v {
    return true
  }
  self.find_root(u) == self.find_root(v)
}

///|
/// Adds edge `(u, v)` if `u` and `v` are currently in different trees.
/// Returns `true` if linked, `false` if they were already connected.
pub fn[V] LinkCutTree::link(
  self : LinkCutTree[V],
  u : Int32,
  v : Int32,
) -> Bool {
  self.evert(u)
  if self.find_root(v) == u {
    return false
  }
  let ui = u.to_int()
  let vi = v.to_int()
  self.parent[ui] = vi
  true
}

///|
/// Cuts edge `(u, v)` if it exists in the forest.
/// Returns `true` if the edge was cut, `false` otherwise.
pub fn[V] LinkCutTree::cut(self : LinkCutTree[V], u : Int32, v : Int32) -> Bool {
  self.evert(u)
  let ui = u.to_int()
  let vi = v.to_int()
  self.access(vi) |> ignore
  if self.left[vi] == ui && self.right[ui] < 0 {
    self.left[vi] = -1
    self.parent[ui] = -1
    self.pull(vi)
    true
  } else {
    false
  }
}

///|
/// Updates the value stored at `node`.
pub fn[V] LinkCutTree::set(
  self : LinkCutTree[V],
  node : Int32,
  value : V,
) -> Unit {
  let x = node.to_int()
  self.splay(x)
  self.val[x] = value
  self.pull(x)
}

///|
/// Returns the value stored at `node`.
pub fn[V] LinkCutTree::get(self : LinkCutTree[V], node : Int32) -> V {
  self.val[node.to_int()]
}

///|
/// Returns the lowest common ancestor of `u` and `v` in the currently rooted
/// tree, or `None` if they lie in different components.
pub fn[V] LinkCutTree::lca(
  self : LinkCutTree[V],
  u : Int32,
  v : Int32,
) -> Int32? {
  if !self.connected(u, v) {
    return None
  }
  self.access(u.to_int()) |> ignore
  Some(self.access(v.to_int()))
}

///|
/// Aggregates all node values along the unique path between `u` and `v`
/// (inclusive). Returns `None` if `u` and `v` are disconnected.
pub fn[V] LinkCutTree::path_aggregate(
  self : LinkCutTree[V],
  u : Int32,
  v : Int32,
) -> V? {
  if !self.connected(u, v) {
    return None
  }
  self.evert(u)
  let vi = v.to_int()
  self.access(vi) |> ignore
  Some(self.agg[vi])
}
