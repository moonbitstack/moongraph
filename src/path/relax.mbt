///|
/// Cheapest routes from one source when edges may be negative.
///
/// Refuses `Cycle` when a cycle is negative: it carries the cycle as the witness,
/// and no shortest path exists to report. A negative edge that leads to no cycle
/// is fine.
pub fn[G : @moongraph.Topology] bellman_ford(
  graph : G,
  source : Int32,
  weight? : (Int32) -> Double,
) -> @moongraph.Paths raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let n = graph.node_count()
  let distance : Array[Double?] = Array::make(n, (None : Double?))
  let previous : Array[Int32?] = Array::make(n, (None : Int32?))
  if source < 0 || source >= n {
    return { distance, previous, }
  }
  distance[source] = Some(0.0)
  let mut changed = true
  for _ in 0..<n {
    if !changed {
      break
    }
    changed = false
    each_arc(graph, fn(from, to, edge) {
      match distance[from] {
        Some(base) => {
          let next = base + w(edge)
          let better = match distance[to] {
            Some(old) => next < old
            None => true
          }
          if better {
            distance[to] = Some(next)
            previous[to] = Some(from)
            changed = true
          }
        }
        None => ()
      }
    })
  }
  // A further pass that still improves something means a negative cycle; the
  // predecessor chain then leads back into it.
  let mut witness = -1
  each_arc(graph, fn(from, to, edge) {
    match distance[from] {
      Some(base) => {
        let next = base + w(edge)
        let better = match distance[to] {
          Some(old) => next < old
          None => true
        }
        if better {
          witness = to
          previous[to] = Some(from)
        }
      }
      None => ()
    }
  })
  if witness >= 0 {
    raise @moongraph.Refused::Cycle(nodes=negative_cycle(previous, witness, n))
  }
  { distance, previous, }
}

///|
/// Walks the predecessor chain far enough to be certain it is inside the cycle,
/// then names it from a node back to itself.
fn negative_cycle(
  previous : Array[Int32?],
  from : Int32,
  n : Int32,
) -> Array[Int32] {
  let mut at = from
  for _ in 0..<n {
    match previous[at] {
      Some(parent) => at = parent
      None => return [from, from]
    }
  }
  let start = at
  let cycle : Array[Int32] = []
  let mut step = start
  while true {
    cycle.push(step)
    match previous[step] {
      Some(parent) => step = parent
      None => break
    }
    if step == start {
      break
    }
  }
  cycle.push(start)
  cycle.rev_in_place()
  cycle
}

///|
/// Cheapest routes from one source by the queue-based relaxation that is
/// Bellman-Ford with the redundant passes skipped. Same answer, usually fewer
/// passes.
pub fn[G : @moongraph.Topology] spfa(
  graph : G,
  source : Int32,
  weight? : (Int32) -> Double,
) -> @moongraph.Paths raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let n = graph.node_count()
  let distance : Array[Double?] = Array::make(n, (None : Double?))
  let previous : Array[Int32?] = Array::make(n, (None : Int32?))
  if source < 0 || source >= n {
    return { distance, previous, }
  }
  let in_queue : Array[Bool] = Array::make(n, false)
  let visits : Array[Int32] = Array::make(n, 0)
  let queue : Array[Int32] = [source]
  distance[source] = Some(0.0)
  in_queue[source] = true
  let mut head = 0
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    in_queue[node] = false
    let base = distance[node].unwrap()
    let nbrs = graph.neighbors(node)
    let eids = graph.incident(node)
    for at in 0..<eids.length() {
      let edge = eids[at]
      let to = nbrs[at]
      let next = base + w(edge)
      let better = match distance[to] {
        Some(old) => next < old
        None => true
      }
      if better {
        distance[to] = Some(next)
        previous[to] = Some(node)
        if !in_queue[to] {
          visits[to] = visits[to] + 1
          if visits[to] > n {
            raise @moongraph.Refused::Cycle(
              nodes=negative_cycle(previous, to, n),
            )
          }
          in_queue[to] = true
          queue.push(to)
        }
      }
    }
  }
  { distance, previous, }
}

///|
/// Every pair, by Johnson's reweighting: one Bellman-Ford pass makes the weights
/// non-negative, then a Dijkstra pass per node.
///
/// Negative edges are fine; only a negative cycle is refused, because that is the
/// one case where no finite answer exists.
pub fn[G : @moongraph.Topology] johnson(
  graph : G,
  weight? : (Int32) -> Double,
) -> @moongraph.AllPairs raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let n = graph.node_count()
  if n == 0 {
    return { distance: [], next: [], }
  }
  // Bellman-Ford from a virtual node joined to every node by a zero edge, which
  // is the same as starting every node at 0.
  let potential : Array[Double] = Array::make(n, 0.0)
  let mut rounds = 0
  let mut changed = true
  while changed && rounds <= n {
    changed = false
    rounds = rounds + 1
    each_arc(graph, fn(from, to, edge) {
      if from < 0 || from >= n || to < 0 || to >= n {
        return
      }
      let next = potential[from] + w(edge)
      if next < potential[to] - 1.0e-12 {
        potential[to] = next
        changed = true
      }
    })
  }
  if changed {
    // An edge that still pays for itself closes a negative cycle.
    let mut offender = -1
    each_arc(graph, fn(from, to, edge) {
      if from >= 0 && from < n && to >= 0 && to < n {
        if potential[from] + w(edge) < potential[to] - 1.0e-12 {
          offender = to
        }
      }
    })
    if offender < 0 {
      offender = 0
    }
    raise @moongraph.Refused::Cycle(nodes=[offender, offender])
  }
  let reweighted = fn(edge) {
    let (from, to) = graph.endpoints(edge)
    w(edge) + potential[from] - potential[to]
  }
  let distance : Array[Array[Double?]] = []
  let next : Array[Array[Int32?]] = []
  for source in 0..<n {
    let paths = search(graph, [source], reweighted, None, None)
    let row : Array[Double?] = Array::make(n, (None : Double?))
    let steps : Array[Int32?] = Array::make(n, (None : Int32?))
    for node in 0..<n {
      match paths.distance[node] {
        Some(d) => {
          row[node] = Some(d - potential[source] + potential[node])
          if node == source {
            steps[node] = Some(node)
          } else {
            match paths.path_to(node) {
              Some(route) =>
                if route.length() > 1 {
                  steps[node] = Some(route[1])
                }
              None => ()
            }
          }
        }
        None => ()
      }
    }
    distance.push(row)
    next.push(steps)
  }
  { distance, next, }
}
