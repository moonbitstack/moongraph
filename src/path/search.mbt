// Additional shortest-path and informed/uninformed search algorithms.

///|
/// Bidirectional breadth-first search for an unweighted shortest path from
/// `source` to `target`.
pub fn[G : @moongraph.Topology + @moongraph.Inbound] bfs_bidirectional(
  graph : G,
  source : Int32,
  target : Int32,
) -> @moongraph.Paths raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if source < 0 || source >= n {
    raise @moongraph.Refused::OutOfRange(node=source)
  }
  if target < 0 || target >= n {
    raise @moongraph.Refused::OutOfRange(node=target)
  }
  let ni = n.to_int()
  let dist : Array[Double?] = Array::make(ni, None)
  let prev : Array[Int32?] = Array::make(ni, None)
  if source == target {
    dist[source.to_int()] = Some(0.0)
    return { distance: dist, previous: prev, }
  }
  let dist_f = Array::make(ni, -1)
  let prev_f : Array[Int32?] = Array::make(ni, None)
  let dist_b = Array::make(ni, -1)
  let next_b : Array[Int32?] = Array::make(ni, None)
  dist_f[source.to_int()] = 0
  dist_b[target.to_int()] = 0
  let qf : Array[Int32] = [source]
  let qb : Array[Int32] = [target]
  let mut hf = 0
  let mut hb = 0
  let mut meet : Int32 = -1
  let mut best_len = 2147483647
  while hf < qf.length() && hb < qb.length() {
    let f_rem = qf.length() - hf
    let b_rem = qb.length() - hb
    if f_rem <= b_rem {
      let cur_d = dist_f[qf[hf].to_int()]
      if cur_d + 1 >= best_len {
        break
      }
      let level_end = qf.length()
      while hf < level_end {
        let u = qf[hf]
        hf += 1
        let du = dist_f[u.to_int()]
        for v in @moongraph.Topology::neighbors(graph, u) {
          let vi = v.to_int()
          if dist_f[vi] < 0 {
            dist_f[vi] = du + 1
            prev_f[vi] = Some(u)
            qf.push(v)
            if dist_b[vi] >= 0 && dist_f[vi] + dist_b[vi] < best_len {
              best_len = dist_f[vi] + dist_b[vi]
              meet = v
            }
          }
        }
      }
    } else {
      let cur_d = dist_b[qb[hb].to_int()]
      if cur_d + 1 >= best_len {
        break
      }
      let level_end = qb.length()
      while hb < level_end {
        let v = qb[hb]
        hb += 1
        let dv = dist_b[v.to_int()]
        for u in @moongraph.Inbound::in_neighbors(graph, v) {
          let ui = u.to_int()
          if dist_b[ui] < 0 {
            dist_b[ui] = dv + 1
            next_b[ui] = Some(v)
            qb.push(u)
            if dist_f[ui] >= 0 && dist_f[ui] + dist_b[ui] < best_len {
              best_len = dist_f[ui] + dist_b[ui]
              meet = u
            }
          }
        }
      }
    }
    if meet >= 0 {
      break
    }
  }
  if meet < 0 {
    dist[source.to_int()] = Some(0.0)
    return { distance: dist, previous: prev, }
  }
  // Reconstruct forward segment into `dist`/`prev`, then stitch backward suffix.
  let seq : Array[Int32] = []
  let mut cur : Int32? = Some(meet)
  while cur is Some(u) {
    seq.push(u)
    cur = prev_f[u.to_int()]
  }
  let mut step = 0
  let mut i = seq.length() - 1
  let mut last : Int32? = None
  while i >= 0 {
    let u = seq[i]
    dist[u.to_int()] = Some(step.to_double())
    prev[u.to_int()] = last
    last = Some(u)
    step += 1
    i -= 1
  }
  let mut tail = next_b[meet.to_int()]
  while tail is Some(u) {
    dist[u.to_int()] = Some(step.to_double())
    prev[u.to_int()] = last
    last = Some(u)
    step += 1
    tail = next_b[u.to_int()]
  }
  { distance: dist, previous: prev, }
}

///|
/// 0-1 BFS for graphs whose edge weights are `0` or `1` (or any non-negative
/// binary weights where zero-cost edges push to the front and positive edges to
/// the back; raises `Refused::NegativeWeight` on negative weights).
pub fn[G : @moongraph.Topology] bfs_01(
  graph : G,
  source : Int32,
  weight? : (Int32) -> Double,
) -> @moongraph.Paths raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if source < 0 || source >= n {
    raise @moongraph.Refused::OutOfRange(node=source)
  }
  let wfn = @internal.take_weight(weight)
  let ni = n.to_int()
  let dist : Array[Double?] = Array::make(ni, None)
  let prev : Array[Int32?] = Array::make(ni, None)
  let front : Array[Int32] = []
  let back : Array[Int32] = [source]
  let mut bi = 0
  dist[source.to_int()] = Some(0.0)
  while front.length() > 0 || bi < back.length() {
    let u = if front.length() > 0 {
      front.pop().unwrap()
    } else {
      let v = back[bi]
      bi += 1
      v
    }
    let du = match dist[u.to_int()] {
      Some(d) => d
      None => continue
    }
    let nbrs = graph.neighbors(u)
    let incs = graph.incident(u)
    for k = 0; k < nbrs.length(); k = k + 1 {
      let v = nbrs[k]
      let eid = incs[k]
      let w = wfn(eid)
      if w < 0.0 {
        raise @moongraph.Refused::NegativeWeight(edge=eid)
      }
      let nd = du + w
      let vi = v.to_int()
      let better = match dist[vi] {
        None => true
        Some(old) => nd < old
      }
      if better {
        dist[vi] = Some(nd)
        prev[vi] = Some(u)
        if w == 0.0 {
          front.push(v)
        } else {
          back.push(v)
        }
      }
    }
  }
  { distance: dist, previous: prev, }
}

///|
/// Uniform-cost search (goal-directed Dijkstra stopping as soon as `target` is
/// settled).
pub fn[G : @moongraph.Topology] ucs(
  graph : G,
  source : Int32,
  target : Int32,
  weight? : (Int32) -> Double,
) -> @moongraph.Paths raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if source < 0 || source >= n {
    raise @moongraph.Refused::OutOfRange(node=source)
  }
  if target < 0 || target >= n {
    raise @moongraph.Refused::OutOfRange(node=target)
  }
  let wfn = @internal.take_weight(weight)
  let ni = n.to_int()
  let dist : Array[Double?] = Array::make(ni, None)
  let prev : Array[Int32?] = Array::make(ni, None)
  let done = Array::make(ni, false)
  let heap : Array[(Double, Int32)] = [(0.0, source)]
  dist[source.to_int()] = Some(0.0)
  while heap.length() > 0 {
    let (du, u) = search_heap_pop(heap)
    let ui = u.to_int()
    if done[ui] {
      continue
    }
    done[ui] = true
    if u == target {
      break
    }
    let nbrs = graph.neighbors(u)
    let incs = graph.incident(u)
    for k = 0; k < nbrs.length(); k = k + 1 {
      let v = nbrs[k]
      let eid = incs[k]
      let w = wfn(eid)
      if w < 0.0 {
        raise @moongraph.Refused::NegativeWeight(edge=eid)
      }
      let nd = du + w
      let vi = v.to_int()
      let better = match dist[vi] {
        None => true
        Some(old) => nd < old
      }
      if better {
        dist[vi] = Some(nd)
        prev[vi] = Some(u)
        search_heap_push(heap, (nd, v))
      }
    }
  }
  { distance: dist, previous: prev, }
}

///|
/// Iterative deepening A* search from `source` to `target` using edge `weight`
/// (default 1.0) and an admissible heuristic `estimate(node)`.
pub fn[G : @moongraph.Topology] ida_star(
  graph : G,
  source : Int32,
  target : Int32,
  weight? : (Int32) -> Double,
  estimate~ : (Int32) -> Double,
) -> Array[Int32]? raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if source < 0 || source >= n {
    raise @moongraph.Refused::OutOfRange(node=source)
  }
  if target < 0 || target >= n {
    raise @moongraph.Refused::OutOfRange(node=target)
  }
  if source == target {
    return Some([source])
  }
  let wfn = @internal.take_weight(weight)
  let on_path = Array::make(n.to_int(), false)
  let path : Array[Int32] = [source]
  on_path[source.to_int()] = true
  let mut bound = estimate(source)
  let inf = 1.0e300
  let eps = 1.0e-12
  fn search(
    u : Int32,
    g_cost : Double,
    limit : Double,
  ) -> (Bool, Double) raise @moongraph.Refused {
    let f = g_cost + estimate(u)
    if f > limit + eps {
      return (false, f)
    }
    if u == target {
      return (true, f)
    }
    let mut min_next = inf
    let nbrs = graph.neighbors(u)
    let incs = graph.incident(u)
    for k = 0; k < nbrs.length(); k = k + 1 {
      let v = nbrs[k]
      let eid = incs[k]
      let w = wfn(eid)
      if w < 0.0 {
        raise @moongraph.Refused::NegativeWeight(edge=eid)
      }
      let vi = v.to_int()
      if !on_path[vi] {
        on_path[vi] = true
        path.push(v)
        let (found, t) = search(v, g_cost + w, limit)
        if found {
          return (true, t)
        }
        if t < min_next {
          min_next = t
        }
        let _ = path.pop()
        on_path[vi] = false
      }
    }
    (false, min_next)
  }

  for _iter = 0; _iter < 100000; _iter = _iter + 1 {
    let (found, t) = search(source, 0.0, bound)
    if found {
      return Some(path)
    }
    if t >= inf * 0.5 {
      return None
    }
    bound = t
  }
  None
}

///|
fn search_heap_push(
  heap : Array[(Double, Int32)],
  item : (Double, Int32),
) -> Unit {
  heap.push(item)
  let mut i = heap.length() - 1
  while i > 0 {
    let p = (i - 1) / 2
    if @internal.entry_cmp(heap[i], heap[p]) < 0 {
      let tmp = heap[i]
      heap[i] = heap[p]
      heap[p] = tmp
      i = p
    } else {
      break
    }
  }
}

///|
fn search_heap_pop(heap : Array[(Double, Int32)]) -> (Double, Int32) {
  let top = heap[0]
  let last = heap.pop().unwrap()
  if heap.length() > 0 {
    heap[0] = last
    let mut i = 0
    let len = heap.length()
    while true {
      let l = i * 2 + 1
      let r = i * 2 + 2
      let mut best = i
      if l < len && @internal.entry_cmp(heap[l], heap[best]) < 0 {
        best = l
      }
      if r < len && @internal.entry_cmp(heap[r], heap[best]) < 0 {
        best = r
      }
      if best == i {
        break
      }
      let tmp = heap[i]
      heap[i] = heap[best]
      heap[best] = tmp
      i = best
    }
  }
  top
}
