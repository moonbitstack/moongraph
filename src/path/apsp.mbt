///|
/// Every pair, by the triple loop.
///
/// The straightforward method, and still the right one for a dense graph small
/// enough to hold V squared entries: no heap, no repeated relaxation of the same
/// edges, and the negative-cycle check falls out of the diagonal.
pub fn[G : @moongraph.Topology] floyd_warshall(
  graph : G,
  weight? : (Int32) -> Double,
) -> @moongraph.AllPairs raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let n = graph.node_count()
  let distance : Array[Array[Double?]] = Array::makei(n, fn(_) {
    Array::make(n, (None : Double?))
  })
  let next : Array[Array[Int32?]] = Array::makei(n, fn(_) {
    Array::make(n, (None : Int32?))
  })
  for node in 0..<n {
    distance[node][node] = Some(0.0)
  }
  each_arc(graph, fn(from, to, edge) {
    if from < 0 || from >= n || to < 0 || to >= n {
      return
    }
    let step = w(edge)
    let better = match distance[from][to] {
      Some(old) => step < old
      None => true
    }
    if better {
      distance[from][to] = Some(step)
      next[from][to] = Some(to)
    }
  })
  for through in 0..<n {
    for from in 0..<n {
      let first = distance[from][through]
      if first is None {
        continue
      }
      for to in 0..<n {
        match distance[through][to] {
          Some(second) => {
            let total = first.unwrap() + second
            let better = match distance[from][to] {
              Some(old) => total < old
              None => true
            }
            if better {
              distance[from][to] = Some(total)
              next[from][to] = next[from][through]
            }
          }
          None => ()
        }
      }
    }
  }
  for node in 0..<n {
    if distance[node][node] is Some(d) && d < 0.0 {
      raise @moongraph.Refused::Cycle(nodes=[node, node])
    }
  }
  { distance, next, }
}

///|
/// Every pair, by one Dijkstra pass per node.
pub fn[G : @moongraph.Topology] dijkstra_all(
  graph : G,
  weight? : (Int32) -> Double,
) -> @moongraph.AllPairs raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let n = graph.node_count()
  all_pairs_of(n, fn(source) raise @moongraph.Refused {
    search(graph, [source], w, None, None)
  })
}

///|
/// Every pair on an unweighted graph, by one breadth-first pass per node. On such
/// a graph this is the fastest all-pairs method there is, and naming it keeps a
/// caller from running Dijkstra over unit weights.
pub fn[G : @moongraph.Topology] bfs_all(graph : G) -> @moongraph.AllPairs {
  let n = graph.node_count()
  let distance : Array[Array[Double?]] = []
  let next : Array[Array[Int32?]] = []
  for source in 0..<n {
    let row : Array[Double?] = Array::make(n, (None : Double?))
    let steps : Array[Int32?] = Array::make(n, (None : Int32?))
    let previous : Array[Int32?] = Array::make(n, (None : Int32?))
    row[source] = Some(0.0)
    let queue : Array[Int32] = [source]
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      let step = row[node].unwrap() + 1.0
      for nbr in graph.neighbors(node) {
        if row[nbr] is None {
          row[nbr] = Some(step)
          previous[nbr] = Some(node)
          queue.push(nbr)
        }
      }
    }
    for node in 0..<n {
      if node == source {
        steps[node] = Some(node)
      } else if previous[node] is Some(_) {
        let mut at = node
        while previous[at] is Some(back) && back != source {
          at = back
        }
        steps[node] = Some(at)
      }
    }
    distance.push(row)
    next.push(steps)
  }
  { distance, next, }
}

///|
/// Turns one-source results into the all-pairs record, filling the successor
/// matrix from the reconstructed routes.
fn all_pairs_of(
  n : Int32,
  run : (Int32) -> @moongraph.Paths raise @moongraph.Refused,
) -> @moongraph.AllPairs raise @moongraph.Refused {
  let distance : Array[Array[Double?]] = []
  let next : Array[Array[Int32?]] = []
  for source in 0..<n {
    let paths = run(source)
    let steps : Array[Int32?] = Array::make(n, (None : Int32?))
    for node in 0..<n {
      if node == source {
        steps[node] = Some(node)
      } else {
        match paths.path_to(node) {
          Some(route) => if route.length() > 1 { steps[node] = Some(route[1]) }
          None => ()
        }
      }
    }
    distance.push(paths.distance)
    next.push(steps)
  }
  { distance, next, }
}

///|
/// The cheapest route between two nodes with a hint to steer the search.
///
/// `estimate` must never overestimate the cost from a node to the target;
/// a hint that does is not checked, because checking it costs more than the
/// search. Refuses `NoSolution` when the target cannot be reached at all, which
/// a caller that asked for one route wants to hear rather than receive an empty
/// record.
pub fn[G : @moongraph.Topology] astar(
  graph : G,
  from : Int32,
  to : Int32,
  weight? : (Int32) -> Double,
  estimate~ : (Int32) -> Double,
) -> @moongraph.Paths raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let n = graph.node_count()
  let distance : Array[Double?] = Array::make(n, (None : Double?))
  let previous : Array[Int32?] = Array::make(n, (None : Int32?))
  if from < 0 || from >= n || to < 0 || to >= n {
    raise @moongraph.Refused::NoSolution
  }
  let seen : Array[Bool] = Array::make(n, false)
  let heap = @moonstl.PairingHeap::new_by(cmp=@internal.entry_cmp)
  distance[from] = Some(0.0)
  heap.insert((estimate(from), from)) |> ignore
  while heap.pop() is Some((_, node)) {
    if seen[node] {
      continue
    }
    seen[node] = true
    if node == to {
      break
    }
    let base = distance[node].unwrap()
    let nbrs = graph.neighbors(node)
    let eids = graph.incident(node)
    for at in 0..<eids.length() {
      let edge = eids[at]
      let step = w(edge)
      if step < 0.0 {
        raise @moongraph.Refused::NegativeWeight(edge~)
      }
      let nbr = nbrs[at]
      let next = base + step
      let better = match distance[nbr] {
        Some(old) => next < old
        None => true
      }
      if better {
        distance[nbr] = Some(next)
        previous[nbr] = Some(node)
        heap.insert((next + estimate(nbr), nbr)) |> ignore
      }
    }
  }
  if distance[to] is None {
    raise @moongraph.Refused::NoSolution
  }
  { distance, previous, }
}
