///|
/// The middle of a tree's longest route: the one or two nodes with the smallest
/// eccentricity. A tree has one centre.
pub fn[G : @moongraph.Topology] tree_center(
  graph : G,
) -> Array[Int32] raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    return []
  }
  if @moongraph.Topology::edge_count(graph) != n - 1 || !is_tree_like(graph) {
    raise @moongraph.Refused::NotA(kind="tree", what="the graph is not a tree")
  }
  let degree : Array[Int32] = Array::make(n, 0)
  let alive : Array[Bool] = Array::make(n, true)
  for node in 0..<n {
    degree[node] = @moongraph.Topology::neighbors(graph, node).length()
  }
  let mut leaves : Array[Int32] = []
  for node in 0..<n {
    if degree[node] <= 1 {
      leaves.push(node)
    }
  }
  let mut left = n
  while left > 2 && leaves.length() > 0 {
    left = left - leaves.length()
    let next : Array[Int32] = []
    for leaf in leaves {
      alive[leaf] = false
      for nbr in @moongraph.Topology::neighbors(graph, leaf) {
        if alive[nbr] {
          degree[nbr] = degree[nbr] - 1
          if degree[nbr] == 1 {
            next.push(nbr)
          }
        }
      }
    }
    leaves = next
  }
  let out : Array[Int32] = []
  for node in 0..<n {
    if alive[node] {
      out.push(node)
    }
  }
  out
}

///|
/// The node whose removal leaves the largest remaining piece as small as possible.
pub fn[G : @moongraph.Topology] tree_centroid(
  graph : G,
) -> Array[Int32] raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    return []
  }
  if @moongraph.Topology::edge_count(graph) != n - 1 || !is_tree_like(graph) {
    raise @moongraph.Refused::NotA(kind="tree", what="the graph is not a tree")
  }
  let size : Array[Int32] = Array::make(n, 1)
  let parent : Array[Int32] = Array::make(n, -1)
  let order : Array[Int32] = []
  let seen : Array[Bool] = Array::make(n, false)
  let stack : Array[Int32] = [0]
  seen[0] = true
  while stack.length() > 0 {
    let node = stack[stack.length() - 1]
    stack.pop() |> ignore
    order.push(node)
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if !seen[nbr] {
        seen[nbr] = true
        parent[nbr] = node
        stack.push(nbr)
      }
    }
  }
  let mut i = order.length() - 1
  while i > 0 {
    let node = order[i]
    if parent[node] >= 0 {
      size[parent[node]] = size[parent[node]] + size[node]
    }
    i = i - 1
  }
  let out : Array[Int32] = []
  let mut best = n
  for node in 0..<n {
    let mut largest = n - size[node]
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if parent[nbr] == node {
        if size[nbr] > largest {
          largest = size[nbr]
        }
      }
    }
    if largest < best {
      best = largest
      out.clear()
      out.push(node)
    } else if largest == best {
      out.push(node)
    }
  }
  out
}

///|
/// The node whose furthest node is nearest: the best place to start a broadcast.
pub fn[G : @moongraph.Topology] broadcast_center(
  graph : G,
) -> (Int32, Int32) raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    raise @moongraph.Refused::OutOfRange(node=0)
  }
  let mut best_node = 0
  let mut best_worst = -1
  for start in 0..<n {
    let depth : Array[Int32] = Array::make(n, -1)
    depth[start] = 0
    let queue : Array[Int32] = [start]
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      for nbr in @moongraph.Topology::neighbors(graph, node) {
        if depth[nbr] < 0 {
          depth[nbr] = depth[node] + 1
          queue.push(nbr)
        }
      }
    }
    let mut worst = 0
    for node in 0..<n {
      if depth[node] < 0 {
        continue
      }
      if depth[node] > worst {
        worst = depth[node]
      }
    }
    if best_worst < 0 || worst < best_worst {
      best_worst = worst
      best_node = start
    }
  }
  (best_node, best_worst)
}

///|
/// The depth of every node below `root`.
pub fn[G : @moongraph.Topology] tree_depth(
  graph : G,
  root : Int32,
) -> Array[Int32] raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if root < 0 || root >= n {
    raise @moongraph.Refused::OutOfRange(node=root)
  }
  let depth : Array[Int32] = Array::make(n, -1)
  depth[root] = 0
  let queue : Array[Int32] = [root]
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if depth[nbr] < 0 {
        depth[nbr] = depth[node] + 1
        queue.push(nbr)
      }
    }
  }
  depth
}

///|
/// The number of nodes in the subtree under each node when the tree is rooted at
/// `root`, the node itself included.
pub fn[G : @moongraph.Topology] subtree_sizes(
  graph : G,
  root : Int32,
) -> Array[Int32] raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if root < 0 || root >= n {
    raise @moongraph.Refused::OutOfRange(node=root)
  }
  let size : Array[Int32] = Array::make(n, 0)
  let parent : Array[Int32] = Array::make(n, -1)
  let order : Array[Int32] = []
  let seen : Array[Bool] = Array::make(n, false)
  seen[root] = true
  let stack : Array[Int32] = [root]
  while stack.length() > 0 {
    let node = stack[stack.length() - 1]
    stack.pop() |> ignore
    order.push(node)
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if !seen[nbr] {
        seen[nbr] = true
        parent[nbr] = node
        stack.push(nbr)
      }
    }
  }
  let mut i = order.length() - 1
  while i > 0 {
    let node = order[i]
    size[node] = size[node] + 1
    if parent[node] >= 0 {
      size[parent[node]] = size[parent[node]] + size[node]
    }
    i = i - 1
  }
  if order.length() > 0 {
    size[root] = size[root] + 1
  }
  size
}

///|
/// Prüfer's code of a labelled tree: the sequence of labels a leaf-stripping walk
/// leaves behind.
///
/// Refuses `NotA` when the graph is not a tree, because the code is only defined
/// there.
pub fn[G : @moongraph.Topology] prufer_sequence(
  graph : G,
) -> Array[Int32] raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    return []
  }
  if @moongraph.Topology::edge_count(graph) != n - 1 || !is_tree_like(graph) {
    raise @moongraph.Refused::NotA(kind="tree", what="the graph is not a tree")
  }
  let degree : Array[Int32] = Array::make(n, 0)
  for node in 0..<n {
    degree[node] = @moongraph.Topology::neighbors(graph, node).length()
  }
  let out : Array[Int32] = []
  let removed : Array[Bool] = Array::make(n, false)
  for _ in 0..<(n - 2) {
    let mut leaf = -1
    for node in 0..<n {
      if !removed[node] && degree[node] <= 1 {
        leaf = node
        break
      }
    }
    if leaf < 0 {
      break
    }
    removed[leaf] = true
    for nbr in @moongraph.Topology::neighbors(graph, leaf) {
      if !removed[nbr] {
        out.push(nbr)
        degree[nbr] = degree[nbr] - 1
        degree[leaf] = degree[leaf] - 1
      }
    }
  }
  out
}

///|
/// Whether the graph is connected and acyclic, the two properties Prüfer's code
/// needs.
fn[G : @moongraph.Topology] is_tree_like(graph : G) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    return true
  }
  let seen : Array[Bool] = Array::make(n, false)
  let queue : Array[Int32] = [0]
  seen[0] = true
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if !seen[nbr] {
        seen[nbr] = true
        queue.push(nbr)
      }
    }
  }
  queue.length() == n
}

///|
/// The tree a Prüfer code describes, over node numbers `0 .. n`.
pub fn from_prufer(sequence : Array[Int32]) -> @moongraph.Graph[Int32, Unit] {
  let n = sequence.length() + 2
  let graph : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::new(
    directed=false,
  )
  for node in 0..<n {
    graph.add_node(node) |> ignore
  }
  let degree : Array[Int32] = Array::make(n, 1)
  for value in sequence {
    if value >= 0 && value < n {
      degree[value] = degree[value] + 1
    }
  }
  for value in sequence {
    if value < 0 || value >= n {
      continue
    }
    let mut leaf = -1
    for node in 0..<n {
      if degree[node] == 1 {
        leaf = node
        break
      }
    }
    if leaf < 0 {
      break
    }
    graph.add_edge(leaf, value, ()) |> ignore
    degree[leaf] = degree[leaf] - 1
    degree[value] = degree[value] - 1
  }
  let mut last = -1
  for node in 0..<n {
    if degree[node] == 1 {
      if last < 0 {
        last = node
      } else {
        graph.add_edge(last, node, ()) |> ignore
        break
      }
    }
  }
  graph
}
