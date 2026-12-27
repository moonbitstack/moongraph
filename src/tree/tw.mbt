// Treewidth elimination decomposition (MinFill, MinDegree, MaxCardinality),
// explicit bag-tree certificate verification, and Nice Tree Decomposition.

///|
/// Elimination ordering heuristic for treewidth decomposition.
#derive(Eq, Debug)
pub(all) enum ElimOrder {
  MinFill
  MinDegree
  MaxCardinality
}

///|
/// Explicit tree decomposition of a graph: `width` is `max(|bag| - 1)`, `bags`
/// holds sorted unique node lists, and `tree` holds undirected edges between
/// bag indices.
pub(all) struct TreeDecomp {
  width : Int32
  bags : Array[Array[Int32]]
  tree : Array[(Int32, Int32)]
}

///|
/// Node of a nice tree decomposition used by fixed-parameter tractable DP.
pub(all) enum NiceNode {
  Leaf(bag~ : Int32)
  Introduce(child~ : Int32, vertex~ : Int32, bag~ : Array[Int32])
  Forget(child~ : Int32, vertex~ : Int32, bag~ : Array[Int32])
  Join(left~ : Int32, right~ : Int32, bag~ : Array[Int32])
}

///|
/// Rooted nice tree decomposition built from a `TreeDecomp`.
pub(all) struct NiceTreeDecomp {
  root : Int32
  nodes : Array[NiceNode]
}

///|
/// Computes a tree decomposition of an undirected graph using the specified
/// elimination ordering heuristic (default `MinFill`).
pub fn[G : @moongraph.Topology] treewidth_decompose(
  graph : G,
  order~ : ElimOrder = ElimOrder::MinFill,
) -> TreeDecomp {
  let n = @moongraph.Topology::node_count(graph).to_int()
  if n == 0 {
    return { width: 0, bags: [], tree: [], }
  }
  let adj : Array[Map[Int32, Bool]] = Array::makei(n, fn(_) { Map([]) })
  for u = 0; u < n; u = u + 1 {
    for v in graph.neighbors(u) {
      let vi = v.to_int()
      if vi >= 0 && vi < n && vi != u {
        adj[u][vi] = true
        adj[vi][u] = true
      }
    }
  }
  let eliminated = Array::make(n, false)
  let elim_pos = Array::make(n, -1)
  let bags : Array[Array[Int32]] = []
  let elim_nbrs : Array[Array[Int32]] = []
  let mut max_bag = 1
  for step = 0; step < n; step = step + 1 {
    let pick = choose_elim(n, adj, eliminated, order)
    eliminated[pick] = true
    elim_pos[pick] = step
    let nbrs : Array[Int32] = []
    adj[pick].each(fn(v, _) { if !eliminated[v] { nbrs.push(v) } })
    nbrs.sort()
    // Fill-in: make neighbors a clique
    for i = 0; i < nbrs.length(); i = i + 1 {
      for j = i + 1; j < nbrs.length(); j = j + 1 {
        let a = nbrs[i]
        let b = nbrs[j]
        adj[a][b] = true
        adj[b][a] = true
      }
    }
    let bag : Array[Int32] = [pick]
    for v in nbrs {
      bag.push(v)
    }
    bag.sort()
    if bag.length() > max_bag {
      max_bag = bag.length()
    }
    bags.push(bag)
    elim_nbrs.push(nbrs)
  }
  // Connect each bag to the earliest-eliminated neighbor bag
  let tree : Array[(Int32, Int32)] = []
  for step = 0; step < n; step = step + 1 {
    let nbrs = elim_nbrs[step]
    if nbrs.length() == 0 {
      continue
    }
    let mut best_pos = n + 1
    for v in nbrs {
      let p = elim_pos[v]
      if p > step && p < best_pos {
        best_pos = p
      }
    }
    if best_pos < n {
      tree.push((step, best_pos))
    }
  }
  // Ensure the bag graph is a single tree if the input graph is disconnected
  let dsu = @internal.disjoint_new(n)
  for (a, b) in tree {
    dsu.union(a, b) |> ignore
  }
  for i = 1; i < n; i = i + 1 {
    if dsu.union(0, i) {
      tree.push((0, i))
    }
  }
  { width: max_bag - 1, bags, tree, }
}

///|
fn choose_elim(
  n : Int32,
  adj : Array[Map[Int32, Bool]],
  eliminated : Array[Bool],
  order : ElimOrder,
) -> Int32 {
  let mut best = -1
  let mut best_score = 2147483647
  for u = 0; u < n; u = u + 1 {
    if eliminated[u] {
      continue
    }
    let nbrs : Array[Int32] = []
    adj[u].each(fn(v, _) { if !eliminated[v] { nbrs.push(v) } })
    let score = match order {
      MinDegree => nbrs.length()
      MaxCardinality => {
        let mut labeled = 0
        adj[u].each(fn(v, _) { if eliminated[v] { labeled = labeled + 1 } })
        -labeled
      }
      MinFill => {
        let mut fill = 0
        for i = 0; i < nbrs.length(); i = i + 1 {
          for j = i + 1; j < nbrs.length(); j = j + 1 {
            if !adj[nbrs[i]].get(nbrs[j]).unwrap_or(false) {
              fill = fill + 1
            }
          }
        }
        fill
      }
    }
    if score < best_score {
      best_score = score
      best = u
    }
  }
  best
}

///|
/// Independently verifies the three tree-decomposition axioms:
/// 1. Every vertex appears in at least one bag.
/// 2. Every edge `(u, v)` has both endpoints together in at least one bag.
/// 3. For every vertex `v`, the bags containing `v` induce a connected subtree.
pub fn[G : @moongraph.Topology] is_valid_tree_decomp(
  graph : G,
  td : TreeDecomp,
) -> Bool {
  let n = @moongraph.Topology::node_count(graph).to_int()
  let b_count = td.bags.length()
  if n == 0 {
    return b_count == 0
  }
  if b_count == 0 {
    return false
  }
  // Check bag graph is a tree
  if td.tree.length() != b_count - 1 {
    return false
  }
  let bag_adj : Array[Array[Int32]] = Array::makei(b_count, fn(_) { [] })
  let dsu = @internal.disjoint_new(b_count)
  for (a, b) in td.tree {
    let ai = a.to_int()
    let bi = b.to_int()
    if ai < 0 || bi < 0 || ai >= b_count || bi >= b_count || ai == bi {
      return false
    }
    if !dsu.union(a, b) {
      return false
    }
    bag_adj[ai].push(bi)
    bag_adj[bi].push(ai)
  }
  // Axiom 1: every vertex in at least one bag + width check
  let v_bags : Array[Array[Int32]] = Array::makei(n, fn(_) { [] })
  let mut max_w = 0
  for bi = 0; bi < b_count; bi = bi + 1 {
    let bag = td.bags[bi]
    if bag.length() - 1 > max_w {
      max_w = bag.length() - 1
    }
    for v in bag {
      let vi = v.to_int()
      if vi < 0 || vi >= n {
        return false
      }
      if !v_bags[vi].contains(bi) {
        v_bags[vi].push(bi)
      }
    }
  }
  if max_w > td.width.to_int() {
    return false
  }
  for vi = 0; vi < n; vi = vi + 1 {
    if v_bags[vi].length() == 0 {
      return false
    }
  }
  // Axiom 2: every edge covered by some bag
  let m = @moongraph.Topology::edge_count(graph)
  for e in 0..<m {
    let (u, v) = graph.endpoints(e)
    if u < 0 || v < 0 {
      continue
    }
    let mut covered = false
    for bi in v_bags[u.to_int()] {
      if td.bags[bi].contains(v) {
        covered = true
        break
      }
    }
    if !covered {
      return false
    }
  }
  // Axiom 3: running intersection (bags containing v induce connected subtree)
  for vi = 0; vi < n; vi = vi + 1 {
    let allowed : Map[Int32, Bool] = Map([])
    for bi in v_bags[vi] {
      allowed[bi] = true
    }
    let start = v_bags[vi][0]
    let seen : Map[Int32, Bool] = Map([])
    seen[start] = true
    let q : Array[Int32] = [start]
    let mut qh = 0
    while qh < q.length() {
      let cur = q[qh]
      qh = qh + 1
      for nbr in bag_adj[cur] {
        if allowed.get(nbr).unwrap_or(false) && !seen.get(nbr).unwrap_or(false) {
          seen[nbr] = true
          q.push(nbr)
        }
      }
    }
    if q.length() != v_bags[vi].length() {
      return false
    }
  }
  true
}

///|
/// Converts a `TreeDecomp` into a rooted `NiceTreeDecomp` using only `Leaf`,
/// `Introduce`, `Forget`, and `Join` nodes.
pub fn to_nice_tree_decomp(td : TreeDecomp) -> NiceTreeDecomp {
  let b_count = td.bags.length()
  if b_count == 0 {
    return { root: -1, nodes: [], }
  }
  let adj : Array[Array[Int32]] = Array::makei(b_count, fn(_) { [] })
  for (a, b) in td.tree {
    adj[a.to_int()].push(b.to_int())
    adj[b.to_int()].push(a.to_int())
  }
  let nodes : Array[NiceNode] = []
  fn emit_leaf(bag : Array[Int32]) -> Int32 {
    let id = nodes.length()
    nodes.push(Leaf(bag=-1))
    let mut cur = id
    let built : Array[Int32] = []
    for v in bag {
      built.push(v)
      let nid = nodes.length()
      nodes.push(Introduce(child=cur, vertex=v, bag=built.copy()))
      cur = nid
    }
    cur
  }

  fn transform(
    cur_node : Int32,
    from_bag : Array[Int32],
    to_bag : Array[Int32],
  ) -> Int32 {
    let cur_set = from_bag.copy()
    let mut cur = cur_node
    // Forget vertices not in to_bag
    let to_forget : Array[Int32] = []
    for v in from_bag {
      if !to_bag.contains(v) {
        to_forget.push(v)
      }
    }
    for v in to_forget {
      let next_set : Array[Int32] = []
      for x in cur_set {
        if x != v {
          next_set.push(x)
        }
      }
      cur_set.clear()
      for x in next_set {
        cur_set.push(x)
      }
      let nid = nodes.length()
      nodes.push(Forget(child=cur, vertex=v, bag=cur_set.copy()))
      cur = nid
    }
    // Introduce vertices missing from from_bag
    for v in to_bag {
      if !cur_set.contains(v) {
        cur_set.push(v)
        cur_set.sort()
        let nid = nodes.length()
        nodes.push(Introduce(child=cur, vertex=v, bag=cur_set.copy()))
        cur = nid
      }
    }
    cur
  }

  fn build(u : Int32, parent : Int32) -> Int32 {
    let children : Array[Int32] = []
    for v in adj[u] {
      if v != parent {
        children.push(v)
      }
    }
    let bag = td.bags[u]
    if children.length() == 0 {
      return emit_leaf(bag)
    }
    let mut acc = transform(build(children[0], u), td.bags[children[0]], bag)
    for i = 1; i < children.length(); i = i + 1 {
      let rhs = transform(build(children[i], u), td.bags[children[i]], bag)
      let nid = nodes.length()
      nodes.push(Join(left=acc, right=rhs, bag=bag.copy()))
      acc = nid
    }
    acc
  }

  let root = build(0, -1)
  { root, nodes, }
}
