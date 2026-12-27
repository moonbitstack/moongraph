///|
/// The edges to duplicate so that the graph becomes Eulerian, as `(from, to)`
/// pairs.
///
/// The odd-degree nodes are paired so that the total weight of the duplicated
/// routes is as small as possible; up to twenty of them are paired exactly, more
/// than that is refused rather than answered approximately.
pub fn[G : @moongraph.Topology] eulerize(
  graph : G,
  weight? : (Int32) -> Double,
) -> Array[(Int32, Int32)] raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  let odd : Array[Int32] = []
  for node in 0..<@moongraph.Topology::node_count(graph) {
    if degree(graph, node) % 2 != 0 {
      odd.push(node)
    }
  }
  if odd.length() == 0 {
    return []
  }
  if odd.length() > 20 {
    raise @moongraph.Refused::NotA(
      kind="Eulerian",
      what="more than twenty odd-degree nodes need an approximate pairing",
    )
  }
  let routes = odd_routes(graph, odd, w)
  let pairings = best_pairing(routes, odd.length())
  let out : Array[(Int32, Int32)] = []
  for i in 0..<(odd.length() / 2) {
    let partner = pairings[i]
    let from = odd[i * 2]
    let to = odd[partner]
    out.push((from, to))
  }
  out
}

///|
/// The cheapest route between every pair of odd-degree nodes, as a matrix of costs.
fn[G : @moongraph.Topology] odd_routes(
  graph : G,
  odd : Array[Int32],
  w : (Int32) -> Double,
) -> Array[Array[Double]] {
  let costs : Array[Array[Double]] = []
  for source in odd {
    let distance : Array[Double?] = Array::make(
      @moongraph.Topology::node_count(graph),
      (None : Double?),
    )
    distance[source] = Some(0.0)
    let queue : Array[Int32] = [source]
    let mut head = 0
    while head < queue.length() {
      let node = queue[head]
      head = head + 1
      let nbrs = @moongraph.Topology::neighbors(graph, node)
      let eids = @moongraph.Topology::incident(graph, node)
      for at in 0..<eids.length() {
        let next = distance[node].unwrap() + w(eids[at])
        let better = match distance[nbrs[at]] {
          Some(old) => next < old
          None => true
        }
        if better {
          distance[nbrs[at]] = Some(next)
          queue.push(nbrs[at])
        }
      }
    }
    let row : Array[Double] = []
    for other in odd {
      row.push(distance[other].unwrap_or(0.0))
    }
    costs.push(row)
  }
  costs
}

///|
/// A minimum perfect pairing of the odd nodes, as an index per even position.
fn best_pairing(costs : Array[Array[Double]], count : Int32) -> Array[Int32] {
  let full = 1 << count
  let best : Array[Double] = Array::make(full, -1.0)
  let choice : Array[Int32] = Array::make(full, 0)
  best[0] = 0.0
  let scores : Array[Double] = Array::make(full, 0.0)
  scores[0] = 0.0
  for mask in 1..<full {
    let mut first = -1
    for i in 0..<count {
      if (mask & (1 << i)) != 0 {
        first = i
        break
      }
    }
    if first < 0 {
      continue
    }
    let mut best_cost = -1.0
    let mut best_with = 0
    for j in (first + 1)..<count {
      if (mask & (1 << j)) != 0 {
        let rest = mask ^ (1 << first) ^ (1 << j)
        let cost = scores[rest] + costs[first][j]
        if best_cost < 0.0 || cost < best_cost {
          best_cost = cost
          best_with = j
        }
      }
    }
    scores[mask] = best_cost
    choice[mask] = best_with
  }
  let out : Array[Int32] = Array::make(count / 2, 0)
  let mut mask = full - 1
  let mut slot = 0
  while mask > 0 {
    let mut first = -1
    for i in 0..<count {
      if (mask & (1 << i)) != 0 {
        first = i
        break
      }
    }
    let partner = choice[mask]
    out[slot] = partner
    slot = slot + 1
    mask = mask ^ (1 << first) ^ (1 << partner)
  }
  out
}

///|
/// A route that walks every edge at least once, duplicating edges when the graph
/// has odd-degree nodes, as edge numbers in walk order.
///
/// This is the postman's route: the cheapest closed walk that covers the graph. An
/// edge that has to be walked twice appears twice.
pub fn[G : @moongraph.Topology] chinese_postman(
  graph : G,
  weight? : (Int32) -> Double,
) -> Array[Int32] raise @moongraph.Refused {
  let w = @internal.take_weight(weight)
  if count_components(graph) > 1 && @moongraph.Topology::edge_count(graph) > 0 {
    raise @moongraph.Refused::Disconnected(from=0, to=0)
  }
  let duplicated = eulerize(graph, weight=w)
  let n = @moongraph.Topology::node_count(graph)
  // Each duplicated pair adds one more traversal of every edge on the cheapest
  // route between them, and that traversal can start at either end.
  let extra : Array[Array[Int32]] = Array::makei(n, fn(_) {
    ([] : Array[Int32])
  })
  let budget : Array[Int32] = Array::make(
    @moongraph.Topology::edge_count(graph),
    1,
  )
  for (from, to) in duplicated {
    let route = route_edges(graph, from, to, w)
    for edge in route {
      budget[edge] = budget[edge] + 1
      let (a, b) = @moongraph.Topology::endpoints(graph, edge)
      extra[a].push(edge)
      extra[b].push(edge)
    }
  }
  let nodes : Array[Int32] = [0]
  let stack : Array[Int32] = []
  let out : Array[Int32] = []
  while nodes.length() > 0 {
    let node = nodes[nodes.length() - 1]
    let nbrs = graph.neighbors(node)
    let eids = graph.incident(node)
    let mut next = -1
    let mut next_edge = -1
    for at in 0..<eids.length() {
      let edge = eids[at]
      if budget[edge] > 0 {
        next = nbrs[at]
        next_edge = edge
        break
      }
    }
    if next < 0 {
      for at in 0..<extra[node].length() {
        let edge = extra[node][at]
        if budget[edge] > 0 {
          let (a, b) = graph.endpoints(edge)
          next = if a == node { b } else { a }
          next_edge = edge
          break
        }
      }
    }
    if next < 0 {
      nodes.pop() |> ignore
      if stack.length() > 0 {
        out.push(stack[stack.length() - 1])
        stack.pop() |> ignore
      }
    } else {
      budget[next_edge] = budget[next_edge] - 1
      stack.push(next_edge)
      nodes.push(next)
    }
  }
  out.rev_in_place()
  out
}

///|
/// The edges of a cheapest route between two nodes, by Dijkstra over the weights.
fn[G : @moongraph.Topology] route_edges(
  graph : G,
  from : Int32,
  to : Int32,
  w : (Int32) -> Double,
) -> Array[Int32] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[Int32] = []
  if from < 0 || from >= n || to < 0 || to >= n {
    return out
  }
  let distance : Array[Double?] = Array::make(n, (None : Double?))
  let previous : Array[Int32?] = Array::make(n, (None : Int32?))
  distance[from] = Some(0.0)
  let heap = @moonstl.PairingHeap::new_by(cmp=@internal.entry_cmp)
  heap.insert((0.0, from)) |> ignore
  while heap.pop() is Some((cost, node)) {
    if distance[node] is Some(best) && cost > best {
      continue
    }
    let nbrs = @moongraph.Topology::neighbors(graph, node)
    let eids = @moongraph.Topology::incident(graph, node)
    for at in 0..<eids.length() {
      let next = cost + w(eids[at])
      let better = match distance[nbrs[at]] {
        Some(old) => next < old
        None => true
      }
      if better {
        distance[nbrs[at]] = Some(next)
        previous[nbrs[at]] = Some(eids[at])
        heap.insert((next, nbrs[at])) |> ignore
      }
    }
  }
  if distance[to] is None {
    return out
  }
  let mut at = to
  while previous[at] is Some(edge) {
    out.push(edge)
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    at = if a == at { b } else { a }
  }
  out
}
