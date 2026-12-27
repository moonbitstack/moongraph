// McKay-Piperno individualization-refinement canonical graph labeling and
// automorphism group generator discovery (distinguishes non-isomorphic
// strongly regular graphs where 1-WL hashing collides).

///|
/// Canonical certificate of a graph: `labeling` maps old node -> canonical
/// position, and `signature` is the exact canonical adjacency bitstring.
pub(all) struct CanonicalCert {
  labeling : Array[Int32]
  signature : String
}

///|
/// Computes the canonical vertex relabeling (mapping `old_node -> canon_pos`)
/// using equitable partition refinement (1-WL) and individualization backtracking.
pub fn[G : @moongraph.Topology] canonical_label(graph : G) -> Array[Int32] {
  canonical_certificate(graph).labeling
}

///|
/// Computes the canonical certificate (unique up to graph isomorphism) for any
/// directed or undirected graph without hash collisions.
pub fn[G : @moongraph.Topology] canonical_certificate(
  graph : G,
) -> CanonicalCert {
  let n = @moongraph.Topology::node_count(graph).to_int()
  if n == 0 {
    return { labeling: [], signature: "", }
  }
  let dir = @moongraph.Topology::directed(graph)
  let adj = build_adj_mat(graph, n)
  let init_part : Array[Array[Int32]] = [Array::makei(n, fn(i) { i })]
  let best_sig : Array[String] = [""]
  let best_perm : Array[Array[Int32]] = [Array::makei(n, fn(i) { i })]
  let has_best : Array[Bool] = [false]
  let seen_sigs : Map[String, Array[Int32]] = Map([])

  fn search(part : Array[Array[Int32]], depth : Int32) -> Unit {
    let ref_part = refine_partition(adj, dir, part)
    let mut target_cell = -1
    for i = 0; i < ref_part.length(); i = i + 1 {
      if ref_part[i].length() > 1 {
        target_cell = i
        break
      }
    }
    if target_cell < 0 {
      // Discrete partition: order[pos] = original node
      let order : Array[Int32] = Array::make(n, 0)
      for i = 0; i < n; i = i + 1 {
        order[i] = ref_part[i][0]
      }
      let sig = adj_signature(adj, order, dir)
      if seen_sigs.get(sig) is None {
        seen_sigs[sig] = order
      }
      if !has_best[0] || sig < best_sig[0] {
        has_best[0] = true
        best_sig[0] = sig
        best_perm[0] = order
      }
      return
    }
    if depth > n + 2 {
      return
    }
    let cell = ref_part[target_cell]
    for pick in cell {
      let next_part : Array[Array[Int32]] = []
      for i = 0; i < ref_part.length(); i = i + 1 {
        if i == target_cell {
          next_part.push([pick])
          let rest : Array[Int32] = []
          for x in cell {
            if x != pick {
              rest.push(x)
            }
          }
          if rest.length() > 0 {
            next_part.push(rest)
          }
        } else {
          next_part.push(ref_part[i])
        }
      }
      search(next_part, depth + 1)
    }
  }

  search(init_part, 0)
  let order = best_perm[0]
  let inv = Array::make(n, 0)
  for pos = 0; pos < n; pos = pos + 1 {
    inv[order[pos]] = pos
  }
  { labeling: Array::makei(n, fn(i) { inv[i] }), signature: best_sig[0], }
}

///|
/// Returns nontrivial automorphism permutations (`node -> mapped_node`) discovered
/// during canonical search for a graph.
pub fn[G : @moongraph.Topology] automorphism_generators(
  graph : G,
  limit~ : Int32 = 32,
) -> Array[Array[Int32]] {
  let n = @moongraph.Topology::node_count(graph).to_int()
  let gens : Array[Array[Int32]] = []
  if n < 2 || limit <= 0 {
    return gens
  }
  let dir = @moongraph.Topology::directed(graph)
  let adj = build_adj_mat(graph, n)
  let init_part : Array[Array[Int32]] = [Array::makei(n, fn(i) { i })]
  let by_sig : Map[String, Array[Int32]] = Map([])

  fn search(part : Array[Array[Int32]], depth : Int32) -> Unit {
    if gens.length() >= limit.to_int() {
      return
    }
    let ref_part = refine_partition(adj, dir, part)
    let mut target_cell = -1
    for i = 0; i < ref_part.length(); i = i + 1 {
      if ref_part[i].length() > 1 {
        target_cell = i
        break
      }
    }
    if target_cell < 0 {
      let order : Array[Int32] = Array::make(n, 0)
      for i = 0; i < n; i = i + 1 {
        order[i] = ref_part[i][0]
      }
      let sig = adj_signature(adj, order, dir)
      match by_sig.get(sig) {
        None => by_sig[sig] = order
        Some(first) => {
          let perm : Array[Int32] = Array::make(n, 0)
          let mut nontrivial = false
          for i = 0; i < n; i = i + 1 {
            perm[first[i]] = order[i]
            if first[i] != order[i] {
              nontrivial = true
            }
          }
          if nontrivial {
            let mut dup = false
            for g in gens {
              let mut same = true
              for i = 0; i < n; i = i + 1 {
                if g[i] != perm[i] {
                  same = false
                  break
                }
              }
              if same {
                dup = true
                break
              }
            }
            if !dup {
              gens.push(perm)
            }
          }
        }
      }
      return
    }
    if depth > n + 2 {
      return
    }
    let cell = ref_part[target_cell]
    for pick in cell {
      if gens.length() >= limit.to_int() {
        return
      }
      let next_part : Array[Array[Int32]] = []
      for i = 0; i < ref_part.length(); i = i + 1 {
        if i == target_cell {
          next_part.push([pick])
          let rest : Array[Int32] = []
          for x in cell {
            if x != pick {
              rest.push(x)
            }
          }
          if rest.length() > 0 {
            next_part.push(rest)
          }
        } else {
          next_part.push(ref_part[i])
        }
      }
      search(next_part, depth + 1)
    }
  }

  search(init_part, 0)
  gens
}

///|
fn[G : @moongraph.Topology] build_adj_mat(
  graph : G,
  n : Int32,
) -> Array[Array[Bool]] {
  let adj : Array[Array[Bool]] = Array::makei(n, fn(_) { Array::make(n, false) })
  for u = 0; u < n; u = u + 1 {
    for v in graph.neighbors(u) {
      let vi = v.to_int()
      if vi >= 0 && vi < n {
        adj[u][vi] = true
      }
    }
  }
  adj
}

///|
fn refine_partition(
  adj : Array[Array[Bool]],
  directed : Bool,
  start : Array[Array[Int32]],
) -> Array[Array[Int32]] {
  let part : Array[Array[Int32]] = start.map(fn(c) { c.copy() })
  let mut changed = true
  while changed {
    changed = false
    let mut wi = 0
    while wi < part.length() {
      let splitter = part[wi]
      wi = wi + 1
      let next_part : Array[Array[Int32]] = []
      for cell in part {
        if cell.length() <= 1 {
          next_part.push(cell)
          continue
        }
        // Bucket by (out-degree into splitter, in-degree from splitter)
        let keyed : Array[(Int32, Int32)] = []
        for u in cell {
          let mut out_c = 0
          let mut in_c = 0
          for w in splitter {
            if adj[u][w] {
              out_c = out_c + 1
            }
            if directed && adj[w][u] {
              in_c = in_c + 1
            }
          }
          let key = if directed { out_c * 100000 + in_c } else { out_c }
          keyed.push((key, u))
        }
        keyed.sort_by(fn(a, b) {
          if a.0 != b.0 {
            a.0 - b.0
          } else {
            a.1 - b.1
          }
        })
        let groups : Array[Array[Int32]] = []
        for (k, u) in keyed {
          if groups.length() == 0 {
            groups.push([u])
          } else {
            let prev_k = keyed[groups.fold(init=0, fn(acc, g) {
                acc + g.length()
              }) -
              1].0
            if k == prev_k {
              groups[groups.length() - 1].push(u)
            } else {
              groups.push([u])
            }
          }
        }
        if groups.length() > 1 {
          changed = true
        }
        for g in groups {
          next_part.push(g)
        }
      }
      if changed {
        part.clear()
        for c in next_part {
          part.push(c)
        }
        break
      }
    }
  }
  part
}

///|
fn adj_signature(
  adj : Array[Array[Bool]],
  order : Array[Int32],
  directed : Bool,
) -> String {
  let n = order.length()
  let sb = StringBuilder()
  for i = 0; i < n; i = i + 1 {
    let start_j = if directed { 0 } else { i }
    for j = start_j; j < n; j = j + 1 {
      sb.write_char(if adj[order[i]][order[j]] { '1' } else { '0' })
    }
  }
  sb.to_string()
}
