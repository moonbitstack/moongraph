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
