// Tree queries: diameter, Tarjan offline LCA, Euler tour, and AHU isomorphism.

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
