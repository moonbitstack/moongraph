// VF2++ graph isomorphism, induced subgraph isomorphism, and monomorphism
// with rarity-ordered BFS node ordering and semantic node/edge predicates.

///|
/// Computes a `VF2++` induced subgraph isomorphism mapping every node of
/// `pattern` to a distinct node of `target`, preserving adjacency and optional
/// semantic `node_eq` / `edge_eq` predicates. Returns `None` if no match exists.
pub fn[P : @moongraph.Topology, T : @moongraph.Topology] subgraph_mapping(
  pattern : P,
  target : T,
  induced~ : Bool = true,
  node_eq? : (Int32, Int32) -> Bool,
  edge_eq? : (Int32, Int32) -> Bool,
) -> @moongraph.Mapping? {
  let mut found : @moongraph.Mapping? = None
  vf2_search(pattern, target, induced, node_eq, edge_eq, true, fn(m) {
    found = Some(m)
  })
  found
}

///|
/// Enumerates all `VF2++` induced subgraph isomorphism mappings from `pattern`
/// into `target`. Set `limit` to cap the number of returned mappings.
pub fn[P : @moongraph.Topology, T : @moongraph.Topology] subgraph_mappings(
  pattern : P,
  target : T,
  induced~ : Bool = true,
  node_eq? : (Int32, Int32) -> Bool,
  edge_eq? : (Int32, Int32) -> Bool,
  limit~ : Int32 = 1024,
) -> Array[@moongraph.Mapping] {
  let out : Array[@moongraph.Mapping] = []
  if limit <= 0 {
    return out
  }
  vf2_search(pattern, target, induced, node_eq, edge_eq, false, fn(m) {
    if out.length() < limit.to_int() {
      out.push(m)
    }
  })
  out
}

///|
/// Non-induced subgraph monomorphism from `pattern` into `target`: every edge
/// of `pattern` maps to an edge of `target`, while extra edges in `target` are
/// permitted.
pub fn[P : @moongraph.Topology, T : @moongraph.Topology] monomorphism(
  pattern : P,
  target : T,
  node_eq? : (Int32, Int32) -> Bool,
  edge_eq? : (Int32, Int32) -> Bool,
) -> @moongraph.Mapping? {
  subgraph_mapping(pattern, target, induced=false, node_eq?, edge_eq?)
}

///|
fn[P : @moongraph.Topology, T : @moongraph.Topology] vf2_order(
  pattern : P,
  target : T,
  node_eq : ((Int32, Int32) -> Bool)?,
) -> Array[Int32] {
  let np = @moongraph.Topology::node_count(pattern).to_int()
  let nt = @moongraph.Topology::node_count(target).to_int()
  // Score each pattern node by (compatible target count ascending, degree descending)
  let compat = Array::make(np, nt)
  match node_eq {
    Some(eq) =>
      for u = 0; u < np; u = u + 1 {
        let mut c = 0
        for v = 0; v < nt; v = v + 1 {
          if eq(u, v) {
            c = c + 1
          }
        }
        compat[u] = c
      }
    None => ()
  }
  let deg = Array::makei(np, fn(i) {
    @internal.distinct_neighbors(pattern, i).length()
  })
  let placed = Array::make(np, false)
  let order : Array[Int32] = []
  while order.length() < np {
    // Pick unplaced node with smallest compat count, then largest placed-neighbor
    // count (BFS frontier preference), then largest degree
    let mut best = -1
    let mut best_compat = nt + 1
    let mut best_conn = -1
    let mut best_deg = -1
    for u = 0; u < np; u = u + 1 {
      if placed[u] {
        continue
      }
      let mut conn = 0
      for nbr in pattern.neighbors(u) {
        if placed[nbr.to_int()] {
          conn = conn + 1
        }
      }
      let take = if best < 0 {
        true
      } else if compat[u] != best_compat {
        compat[u] < best_compat
      } else if conn != best_conn {
        conn > best_conn
      } else if deg[u] != best_deg {
        deg[u] > best_deg
      } else {
        false
      }
      if take {
        best = u
        best_compat = compat[u]
        best_conn = conn
        best_deg = deg[u]
      }
    }
    placed[best] = true
    order.push(best)
  }
  order
}

///|
fn[P : @moongraph.Topology, T : @moongraph.Topology] vf2_search(
  pattern : P,
  target : T,
  induced : Bool,
  node_eq : ((Int32, Int32) -> Bool)?,
  edge_eq : ((Int32, Int32) -> Bool)?,
  stop_first : Bool,
  on_match : (@moongraph.Mapping) -> Unit,
) -> Unit {
  let np = @moongraph.Topology::node_count(pattern).to_int()
  let nt = @moongraph.Topology::node_count(target).to_int()
  if np > nt {
    return
  }
  if np == 0 {
    on_match({ to: [], })
    return
  }
  let dir_p = @moongraph.Topology::directed(pattern)
  let dir_t = @moongraph.Topology::directed(target)
  if dir_p != dir_t {
    return
  }
  let order = vf2_order(pattern, target, node_eq)
  let p_deg = Array::makei(np, fn(i) {
    @internal.distinct_neighbors(pattern, i).length()
  })
  let t_deg = Array::makei(nt, fn(i) {
    @internal.distinct_neighbors(target, i).length()
  })
  let core_p = Array::make(np, -1)
  let core_t = Array::make(nt, -1)
  let done : Array[Bool] = [false]

  fn edge_ok(u : Int32, pu : Int32, v : Int32, tv : Int32) -> Bool {
    let e_p = @internal.first_edge(pattern, u, pu)
    let e_t = @internal.first_edge(target, v, tv)
    match (e_p, e_t) {
      (Some(ep), Some(et)) =>
        match edge_eq {
          Some(eq) => eq(ep, et)
          None => true
        }
      (None, None) => true
      (None, Some(_)) => !induced
      (Some(_), None) => false
    }
  }

  fn feasible(u : Int32, v : Int32) -> Bool {
    let ui = u.to_int()
    let vi = v.to_int()
    if core_t[vi] >= 0 {
      return false
    }
    if induced {
      if p_deg[ui] > t_deg[vi] {
        return false
      }
    } else if p_deg[ui] > t_deg[vi] {
      return false
    }
    match node_eq {
      Some(eq) => if !eq(u, v) { return false }
      None => ()
    }
    // Self-loop compatibility
    let lp = @internal.adjacent(pattern, u, u)
    let lt = @internal.adjacent(target, v, v)
    if lp && !lt {
      return false
    }
    if induced && lt && !lp {
      return false
    }
    // Consistency against all already-mapped nodes
    for pi = 0; pi < np; pi = pi + 1 {
      let ti = core_p[pi]
      if ti < 0 {
        continue
      }
      let p_node = pi
      let t_node = ti
      if !edge_ok(u, p_node, v, t_node) {
        return false
      }
      if dir_p && !edge_ok(p_node, u, t_node, v) {
        return false
      }
    }
    true
  }

  fn dfs(depth : Int32) -> Unit {
    if done[0] {
      return
    }
    if depth == np {
      let fwd = Array::makei(np, fn(i) { core_p[i] })
      on_match({ to: fwd, })
      if stop_first {
        done[0] = true
      }
      return
    }
    let u = order[depth]
    for vi = 0; vi < nt; vi = vi + 1 {
      let v = vi
      if feasible(u, v) {
        core_p[u.to_int()] = vi
        core_t[vi] = u.to_int()
        dfs(depth + 1)
        core_p[u.to_int()] = -1
        core_t[vi] = -1
        if done[0] {
          return
        }
      }
    }
  }

  dfs(0)
}
