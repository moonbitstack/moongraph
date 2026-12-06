// Advanced tree decompositions, queries, and isomorphism:
// tree diameter, Tarjan offline LCA, Heavy-Light Decomposition (HLD),
// tree difference (prefix/subtree), virtual tree, centroid decomposition,
// edge-divide (edge-centric decomposition), DSU on tree, Euler tour, and AHU
// tree isomorphism.

///|
/// Diameter of an undirected tree `(u, v, length)` computed via two-pass BFS/DFS
/// (or Dijkstra-like weighted distance when `weight` is provided).
pub fn[G : @moongraph.Topology] tree_diameter(
  graph : G,
  weight? : (Int32) -> Double,
) -> (Int32, Int32, Double) raise @moongraph.Refused {
  let n = graph.node_count().to_int()
  if n == 0 {
    raise @moongraph.Refused::NotA(kind="tree", what="empty graph")
  }
  if n == 1 {
    return (0, 0, 0.0)
  }
  let wfn = @internal.take_weight(weight)
  fn farthest(src : Int32) -> (Int32, Double) {
    let dist = Array::make(n, -1.0)
    let stack : Array[Int32] = [src]
    dist[src.to_int()] = 0.0
    let mut best_u = src
    let mut best_d = 0.0
    while stack.length() > 0 {
      let u = stack.pop().unwrap()
      let du = dist[u.to_int()]
      if du > best_d {
        best_d = du
        best_u = u
      }
      let nbrs = graph.neighbors(u)
      let incs = graph.incident(u)
      for k = 0; k < nbrs.length(); k = k + 1 {
        let v = nbrs[k]
        if dist[v.to_int()] < 0.0 {
          dist[v.to_int()] = du + wfn(incs[k])
          stack.push(v)
        }
      }
    }
    (best_u, best_d)
  }

  let (u, _) = farthest(0)
  let (v, d) = farthest(u)
  (u, v, d)
}

///|
/// Offline lowest common ancestor queries via Tarjan's union-find DFS.
pub fn[G : @moongraph.Topology] lca_offline(
  graph : G,
  root : Int32,
  queries : Array[(Int32, Int32)],
) -> Array[Int32] raise @moongraph.Refused {
  let n = graph.node_count()
  if root < 0 || root >= n {
    raise @moongraph.Refused::OutOfRange(node=root)
  }
  let ni = n.to_int()
  let q_len = queries.length()
  let ans : Array[Int32] = Array::make(q_len, -1)
  let by_node : Array[Array[(Int32, Int32)]] = Array::makei(ni, fn(_) { [] })
  for qi = 0; qi < q_len; qi = qi + 1 {
    let (a, b) = queries[qi]
    if a < 0 || a >= n {
      raise @moongraph.Refused::OutOfRange(node=a)
    }
    if b < 0 || b >= n {
      raise @moongraph.Refused::OutOfRange(node=b)
    }
    if a == b {
      ans[qi] = a
    } else {
      by_node[a.to_int()].push((b, qi))
      by_node[b.to_int()].push((a, qi))
    }
  }
  let dsu = @internal.disjoint_new(n)
  let ancestor = Array::makei(ni, fn(i) { i })
  let vis = Array::make(ni, false)
  fn dfs(u : Int32, parent : Int32) -> Unit {
    let ui = u.to_int()
    vis[ui] = true
    ancestor[dsu.find(ui)] = u
    for v in graph.neighbors(u) {
      if v != parent && !vis[v.to_int()] {
        dfs(v, u)
        let _ = dsu.union(ui, v.to_int())
        ancestor[dsu.find(ui)] = u
      }
    }
    for pair in by_node[ui] {
      let (other, qi) = pair
      if vis[other.to_int()] {
        ans[qi] = ancestor[dsu.find(other.to_int())]
      }
    }
  }

  dfs(root, -1)
  ans
}

///|
/// Heavy-Light Decomposition (HLD) of a rooted tree.
pub struct Hld {
  root : Int32
  parent : Array[Int32]
  depth : Array[Int32]
  size : Array[Int32]
  heavy : Array[Int32]
  head : Array[Int32]
  pos : Array[Int32]
  order : Array[Int32]
}

///|
/// Build Heavy-Light Decomposition rooted at `root`.
pub fn[G : @moongraph.Topology] Hld::new(
  graph : G,
  root : Int32,
) -> Hld raise @moongraph.Refused {
  let n = graph.node_count()
  if root < 0 || root >= n {
    raise @moongraph.Refused::OutOfRange(node=root)
  }
  let ni = n.to_int()
  let parent = Array::make(ni, -1)
  let depth = Array::make(ni, 0)
  let size = Array::make(ni, 0)
  let heavy = Array::make(ni, -1)
  let head = Array::make(ni, 0)
  let pos = Array::make(ni, 0)
  let order : Array[Int32] = []

  fn dfs_size(u : Int32, p : Int32, d : Int32) -> Unit {
    let ui = u.to_int()
    parent[ui] = p
    depth[ui] = d
    size[ui] = 1
    let mut best_sz : Int32 = 0
    for v in graph.neighbors(u) {
      if v != p && size[v.to_int()] == 0 {
        dfs_size(v, u, d + 1)
        let vsz = size[v.to_int()]
        size[ui] += vsz
        if vsz > best_sz {
          best_sz = vsz
          heavy[ui] = v
        }
      }
    }
  }

  fn dfs_decomp(u : Int32, h : Int32) -> Unit {
    let ui = u.to_int()
    head[ui] = h
    pos[ui] = order.length()
    order.push(u)
    if heavy[ui] >= 0 {
      dfs_decomp(heavy[ui], h)
    }
    for v in graph.neighbors(u) {
      if v != parent[ui] && v != heavy[ui] {
        dfs_decomp(v, v)
      }
    }
  }

  dfs_size(root, -1, 0)
  dfs_decomp(root, root)
  { root, parent, depth, size, heavy, head, pos, order, }
}

///|
/// Lowest common ancestor of `u` and `v` via HLD.
pub fn Hld::lca(self : Hld, u : Int32, v : Int32) -> Int32 {
  let mut a = u
  let mut b = v
  while self.head[a.to_int()] != self.head[b.to_int()] {
    if self.depth[self.head[a.to_int()].to_int()] <
      self.depth[self.head[b.to_int()].to_int()] {
      let tmp = a
      a = b
      b = tmp
    }
    a = self.parent[self.head[a.to_int()].to_int()]
  }
  if self.depth[a.to_int()] < self.depth[b.to_int()] {
    a
  } else {
    b
  }
}

///|
/// Decompose the path `u..v` into contiguous Euler-pos intervals `[l, r]` (inclusive).
pub fn Hld::path_segments(
  self : Hld,
  u : Int32,
  v : Int32,
) -> Array[(Int32, Int32)] {
  let segs : Array[(Int32, Int32)] = []
  let mut a = u
  let mut b = v
  while self.head[a.to_int()] != self.head[b.to_int()] {
    if self.depth[self.head[a.to_int()].to_int()] <
      self.depth[self.head[b.to_int()].to_int()] {
      let tmp = a
      a = b
      b = tmp
    }
    let ha = self.head[a.to_int()]
    segs.push((self.pos[ha.to_int()], self.pos[a.to_int()]))
    a = self.parent[ha.to_int()]
  }
  if self.depth[a.to_int()] > self.depth[b.to_int()] {
    let tmp = a
    a = b
    b = tmp
  }
  segs.push((self.pos[a.to_int()], self.pos[b.to_int()]))
  segs
}

///|
/// Contiguous Euler-pos range `[l, r]` (inclusive) for the subtree rooted at `u`.
pub fn Hld::subtree_range(self : Hld, u : Int32) -> (Int32, Int32) {
  let l = self.pos[u.to_int()]
  (l, l + self.size[u.to_int()] - 1)
}

///|
/// Tree difference accumulator supporting `O(1)` path and subtree-edge delta
/// updates followed by a single `O(n)` accumulation pass.
pub struct TreeDiff {
  hld : Hld
  node_diff : Array[Double]
  edge_diff : Array[Double]
}

///|
/// Create a tree difference accumulator rooted at `root`.
pub fn[G : @moongraph.Topology] TreeDiff::new(
  graph : G,
  root : Int32,
) -> TreeDiff raise @moongraph.Refused {
  let hld = Hld::new(graph, root)
  let n = graph.node_count().to_int()
  { hld, node_diff: Array::make(n, 0.0), edge_diff: Array::make(n, 0.0), }
}

///|
/// Add `delta` to every node on the path from `u` to `v`.
pub fn TreeDiff::add_path_nodes(
  self : TreeDiff,
  u : Int32,
  v : Int32,
  delta : Double,
) -> Unit {
  let l = self.hld.lca(u, v)
  let pl = self.hld.parent[l.to_int()]
  self.node_diff[u.to_int()] += delta
  self.node_diff[v.to_int()] += delta
  self.node_diff[l.to_int()] -= delta
  if pl >= 0 {
    self.node_diff[pl.to_int()] -= delta
  }
}

///|
/// Add `delta` to every edge on the path from `u` to `v` (stored on the child endpoint).
pub fn TreeDiff::add_path_edges(
  self : TreeDiff,
  u : Int32,
  v : Int32,
  delta : Double,
) -> Unit {
  let l = self.hld.lca(u, v)
  self.edge_diff[u.to_int()] += delta
  self.edge_diff[v.to_int()] += delta
  self.edge_diff[l.to_int()] -= 2.0 * delta
}

///|
/// Accumulate and return `(node_values, parent_edge_values)` via bottom-up sum.
pub fn TreeDiff::resolve(self : TreeDiff) -> (Array[Double], Array[Double]) {
  let n = self.hld.order.length()
  let nv = self.node_diff.copy()
  let ev = self.edge_diff.copy()
  let mut i = n - 1
  while i >= 0 {
    let u = self.hld.order[i]
    let p = self.hld.parent[u.to_int()]
    if p >= 0 {
      nv[p.to_int()] += nv[u.to_int()]
      ev[p.to_int()] += ev[u.to_int()]
    }
    i -= 1
  }
  (nv, ev)
}

///|
/// Build the virtual tree (auxiliary tree) over `terminals` in `graph` rooted
/// at `root`, returning `(virtual_nodes, parent_edges)` where each edge is
/// `(parent, child, distance_in_edges)`.
pub fn[G : @moongraph.Topology] virtual_tree(
  graph : G,
  root : Int32,
  terminals : Array[Int32],
) -> (Array[Int32], Array[(Int32, Int32, Int32)]) raise @moongraph.Refused {
  if terminals.length() == 0 {
    return ([], [])
  }
  let hld = Hld::new(graph, root)
  let pts = terminals.copy()
  pts.sort_by(fn(a, b) { hld.pos[a.to_int()].compare(hld.pos[b.to_int()]) })
  let uniq : Array[Int32] = []
  for x in pts {
    if uniq.length() == 0 || uniq[uniq.length() - 1] != x {
      uniq.push(x)
    }
  }
  let nodes : Array[Int32] = [root]
  let stack : Array[Int32] = [root]
  let edges : Array[(Int32, Int32, Int32)] = []
  for u in uniq {
    if u == root {
      continue
    }
    let l = hld.lca(u, stack[stack.length() - 1])
    if l != stack[stack.length() - 1] {
      while stack.length() >= 2 &&
            hld.pos[l.to_int()] < hld.pos[stack[stack.length() - 2].to_int()] {
        let child = stack.pop().unwrap()
        let par = stack[stack.length() - 1]
        edges.push(
          (par, child, hld.depth[child.to_int()] - hld.depth[par.to_int()]),
        )
      }
      let top = stack[stack.length() - 1]
      if hld.pos[l.to_int()] != hld.pos[top.to_int()] {
        let child = stack.pop().unwrap()
        edges.push(
          (l, child, hld.depth[child.to_int()] - hld.depth[l.to_int()]),
        )
        stack.push(l)
        nodes.push(l)
      }
    }
    stack.push(u)
    nodes.push(u)
  }
  while stack.length() >= 2 {
    let child = stack.pop().unwrap()
    let par = stack[stack.length() - 1]
    edges.push(
      (par, child, hld.depth[child.to_int()] - hld.depth[par.to_int()]),
    )
  }
  (nodes, edges)
}

///|
/// Centroid decomposition tree: `root` is the top centroid, `parent[c]` is the
/// centroid parent of `c` (`-1` for `root`), and `children[c]` are centroid
/// children of `c`.
pub(all) struct CentroidTree {
  root : Int32
  parent : Array[Int32]
  children : Array[Array[Int32]]
  depth : Array[Int32]
}

///|
/// Compute the centroid decomposition of `graph`, returning `CentroidTree`.
pub fn[G : @moongraph.Topology] centroid_decompose(graph : G) -> CentroidTree {
  let n = graph.node_count().to_int()
  let parent = Array::make(n, -1)
  let children : Array[Array[Int32]] = Array::makei(n, fn(_) { [] })
  let depth = Array::make(n, 0)
  if n == 0 {
    return { root: -1, parent, children, depth, }
  }
  let removed = Array::make(n, false)
  let sz = Array::make(n, 0)

  fn calc_sz(u : Int32, p : Int32) -> Int32 {
    let ui = u.to_int()
    sz[ui] = 1
    for v in graph.neighbors(u) {
      if v != p && !removed[v.to_int()] {
        sz[ui] += calc_sz(v, u)
      }
    }
    sz[ui]
  }

  fn find_cent(u : Int32, p : Int32, total : Int32) -> Int32 {
    for v in graph.neighbors(u) {
      if v != p && !removed[v.to_int()] && sz[v.to_int()] * 2 > total {
        return find_cent(v, u, total)
      }
    }
    u
  }

  fn build(u : Int32, p : Int32, d : Int32) -> Int32 {
    let total = calc_sz(u, -1)
    let c = find_cent(u, -1, total)
    let ci = c.to_int()
    removed[ci] = true
    parent[ci] = p
    depth[ci] = d
    if p >= 0 {
      children[p.to_int()].push(c)
    }
    for v in graph.neighbors(c) {
      if !removed[v.to_int()] {
        let _ = build(v, c, d + 1)
      }
    }
    c
  }

  let root = build(0, -1, 0)
  { root, parent, children, depth, }
}

///|
/// Edge-centric divide-and-conquer (edge-divide) on a tree: repeatedly picks a
/// balanced separator edge `(u, v, eid)` in the current component and invokes
/// `visit(u, v, eid, component_nodes)` before recursing on both halves.
pub fn[G : @moongraph.Topology] edge_divide(
  graph : G,
  visit : (Int32, Int32, Int32, Array[Int32]) -> Unit,
) -> Unit {
  let n = graph.node_count().to_int()
  if n <= 1 {
    return
  }
  let blocked = Array::make(graph.edge_count().to_int(), false)
  let sz = Array::make(n, 0)
  let comp_nodes : Array[Int32] = []

  fn collect(u : Int32, p : Int32) -> Int32 {
    comp_nodes.push(u)
    sz[u.to_int()] = 1
    let nbrs = graph.neighbors(u)
    let incs = graph.incident(u)
    for k = 0; k < nbrs.length(); k = k + 1 {
      let v = nbrs[k]
      let eid = incs[k]
      if v != p && !blocked[eid.to_int()] {
        sz[u.to_int()] += collect(v, u)
      }
    }
    sz[u.to_int()]
  }

  fn solve(entry : Int32) -> Unit {
    comp_nodes.clear()
    let total = collect(entry, -1)
    if total <= 1 {
      return
    }
    let mut best_u : Int32 = -1
    let mut best_v : Int32 = -1
    let mut best_eid : Int32 = -1
    let mut best_diff = total + 1
    for u in comp_nodes {
      let nbrs = graph.neighbors(u)
      let incs = graph.incident(u)
      for k = 0; k < nbrs.length(); k = k + 1 {
        let v = nbrs[k]
        let eid = incs[k]
        if !blocked[eid.to_int()] && sz[v.to_int()] < sz[u.to_int()] {
          let side = sz[v.to_int()]
          let diff = (total - 2 * side).abs()
          if diff < best_diff {
            best_diff = diff
            best_u = u
            best_v = v
            best_eid = eid
          }
        }
      }
    }
    if best_eid < 0 {
      return
    }
    visit(best_u, best_v, best_eid, comp_nodes.copy())
    blocked[best_eid.to_int()] = true
    solve(best_u)
    solve(best_v)
  }

  solve(0)
}

///|
/// DSU on tree (Sack / heavy-light small-to-large merging) rooted at `root`.
/// Calls `add(u)` when adding a node to the active bag, `remove(u)` when
/// clearing a light subtree, and `answer(u)` right after `u`'s entire subtree
/// is active.
pub fn[G : @moongraph.Topology] dsu_on_tree(
  graph : G,
  root : Int32,
  add : (Int32) -> Unit,
  remove : (Int32) -> Unit,
  answer : (Int32) -> Unit,
) -> Unit raise @moongraph.Refused {
  let hld = Hld::new(graph, root)
  fn toggle_subtree(u : Int32, skip : Int32, do_add : Bool) -> Unit {
    if do_add {
      add(u)
    } else {
      remove(u)
    }
    for v in graph.neighbors(u) {
      if v != hld.parent[u.to_int()] && v != skip {
        toggle_subtree(v, skip, do_add)
      }
    }
  }

  fn dfs(u : Int32, keep : Bool) -> Unit {
    let ui = u.to_int()
    let hv = hld.heavy[ui]
    for v in graph.neighbors(u) {
      if v != hld.parent[ui] && v != hv {
        dfs(v, false)
      }
    }
    if hv >= 0 {
      dfs(hv, true)
    }
    toggle_subtree(u, hv, true)
    answer(u)
    if !keep {
      toggle_subtree(u, -1, false)
    }
  }

  dfs(root, true)
}

///|
/// Euler tour intervals `(tin, tout, order)` of a tree rooted at `root`, where
/// `tin[u]` and `tout[u]` are inclusive indices in `order`.
pub fn[G : @moongraph.Topology] euler_tour(
  graph : G,
  root : Int32,
) -> (Array[Int32], Array[Int32], Array[Int32]) raise @moongraph.Refused {
  let hld = Hld::new(graph, root)
  let n = graph.node_count().to_int()
  let tin = hld.pos.copy()
  let tout = Array::makei(n, fn(i) { hld.pos[i] + hld.size[i] - 1 })
  (tin, tout, hld.order)
}

///|
/// Check whether two rooted trees `(g1, r1)` and `(g2, r2)` are isomorphic
/// using canonical AHU subtree hashing.
pub fn[G1 : @moongraph.Topology, G2 : @moongraph.Topology] tree_isomorphic(
  g1 : G1,
  r1 : Int32,
  g2 : G2,
  r2 : Int32,
) -> Bool raise @moongraph.Refused {
  let n1 = g1.node_count()
  let n2 = g2.node_count()
  if r1 < 0 || r1 >= n1 {
    raise @moongraph.Refused::OutOfRange(node=r1)
  }
  if r2 < 0 || r2 >= n2 {
    raise @moongraph.Refused::OutOfRange(node=r2)
  }
  if n1 != n2 {
    return false
  }
  let canon : Map[String, Int32] = Map([])
  fn encode1(u : Int32, p : Int32) -> Int32 {
    let cs : Array[Int32] = []
    for v in g1.neighbors(u) {
      if v != p {
        cs.push(encode1(v, u))
      }
    }
    cs.sort()
    let buf = StringBuilder()
    for c in cs {
      buf.write_string(c.to_string())
      buf.write_char(',')
    }
    let key = buf.to_string()
    match canon.get(key) {
      Some(id) => id
      None => {
        let id = canon.length() + 1
        canon[key] = id
        id
      }
    }
  }

  fn encode2(u : Int32, p : Int32) -> Int32 {
    let cs : Array[Int32] = []
    for v in g2.neighbors(u) {
      if v != p {
        cs.push(encode2(v, u))
      }
    }
    cs.sort()
    let buf = StringBuilder()
    for c in cs {
      buf.write_string(c.to_string())
      buf.write_char(',')
    }
    let key = buf.to_string()
    match canon.get(key) {
      Some(id) => id
      None => {
        let id = canon.length() + 1
        canon[key] = id
        id
      }
    }
  }

  encode1(r1, -1) == encode2(r2, -1)
}
