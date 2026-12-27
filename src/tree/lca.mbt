///|
/// Lowest common ancestor queries on a rooted tree, after one preprocessing pass.
///
/// The point of the object is that the pass is paid once: a caller with a thousand
/// queries pays `V log V` once instead of walking up the tree each time.
pub struct Lca {
  depth : Array[Int32]
  up : Array[Array[Int32]]
  count : Int32
}

///|
/// Preprocesses the tree rooted at `root`, by binary lifting.
pub fn[G : @moongraph.Topology] Lca::new(
  graph : G,
  root : Int32,
) -> Lca raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if root < 0 || root >= n {
    raise @moongraph.Refused::OutOfRange(node=root)
  }
  let depth : Array[Int32] = Array::make(n, -1)
  let first : Array[Int32] = Array::make(n, root)
  depth[root] = 0
  let queue : Array[Int32] = [root]
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if depth[nbr] < 0 {
        depth[nbr] = depth[node] + 1
        first[nbr] = node
        queue.push(nbr)
      }
    }
  }
  let mut levels = 1
  while 1 << levels <= n {
    levels = levels + 1
  }
  let up : Array[Array[Int32]] = Array::makei(levels, fn(level) {
    if level == 0 {
      first.copy()
    } else {
      ([] : Array[Int32])
    }
  })
  for level in 1..<levels {
    let previous = up[level - 1]
    let row : Array[Int32] = Array::make(n, root)
    for node in 0..<n {
      row[node] = previous[previous[node]]
    }
    up[level] = row
  }
  Lca::{ depth, up, count: levels, }
}

///|
/// The lowest node that is an ancestor of both.
pub fn Lca::of(self : Lca, a : Int32, b : Int32) -> Int32? {
  if a < 0 || a >= self.depth.length() || b < 0 || b >= self.depth.length() {
    return None
  }
  let mut left = a
  let mut right = b
  if self.depth[left] < self.depth[right] {
    let swap = left
    left = right
    right = swap
  }
  let mut rise = self.depth[left] - self.depth[right]
  let mut level = 0
  while rise > 0 {
    if rise % 2 == 1 {
      left = self.up[level][left]
    }
    rise = rise / 2
    level = level + 1
  }
  if left == right {
    return Some(left)
  }
  let mut step = self.count - 1
  while step >= 0 {
    if self.up[step][left] != self.up[step][right] {
      left = self.up[step][left]
      right = self.up[step][right]
    }
    step = step - 1
  }
  Some(self.up[0][left])
}

///|
/// How deep a node is under the root the object was built at.
pub fn Lca::depth(self : Lca, node : Int32) -> Int32 {
  if node < 0 || node >= self.depth.length() {
    return -1
  }
  self.depth[node]
}

///|
/// The ancestor `up` steps above a node, or `None` when the walk leaves the tree.
pub fn Lca::ancestor_at(self : Lca, node : Int32, up : Int32) -> Int32? {
  if node < 0 || node >= self.depth.length() || up < 0 {
    return None
  }
  let mut at = node
  let mut rise = up
  if self.depth[at] < rise {
    return None
  }
  let mut level = 0
  while rise > 0 {
    if rise % 2 == 1 {
      at = self.up[level][at]
    }
    rise = rise / 2
    level = level + 1
  }
  Some(at)
}
