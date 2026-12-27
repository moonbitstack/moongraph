///|
/// A flow that meets the supplies at the least cost.
///
/// `supply[n] > 0` means node `n` produces that much and must ship it; a negative
/// supply consumes. The result is a feasible circulation, so a caller that only wants
/// the bill calls `flow_cost`.
pub fn[G : @moongraph.Topology] min_cost_flow(
  graph : G,
  supply : Array[Double],
  cost? : (Int32) -> Double,
  capacity? : (Int32) -> Double,
) -> @moongraph.Flow raise @moongraph.Refused {
  let c = @internal.take_weight(cost)
  let cap = @internal.take_weight(capacity)
  let n = @moongraph.Topology::node_count(graph)
  let net = Network::build(graph, cap)
  let excess = supply.copy()
  let mut rounds = 0
  while rounds <= n {
    rounds = rounds + 1
    // Successive shortest paths: route one unit of unmet supply along the cheapest
    // residual route until none is left.
    let mut moved = false
    for from in 0..<n {
      if excess[from] <= 0.0 {
        continue
      }
      for to in 0..<n {
        if to == from || excess[to] >= 0.0 {
          continue
        }
        let amount = net.shift(from, to, c)
        if amount > 0.0 {
          let sent = if excess[from] < amount { excess[from] } else { amount }
          excess[from] = excess[from] - sent
          excess[to] = excess[to] + sent
          moved = true
        }
        if excess[from] <= 0.0 {
          break
        }
      }
    }
    if !moved {
      break
    }
  }
  for node in 0..<n {
    if excess[node] > 1.0e-9 {
      raise @moongraph.Refused::Disconnected(from=node, to=node)
    }
  }
  let flow = net.report(graph)
  { value: 0.0, flow: flow.flow, }
}

///|
/// The maximum flow that costs the least to send.
pub fn[G : @moongraph.Topology] max_flow_min_cost(
  graph : G,
  source : Int32,
  sink : Int32,
  cost? : (Int32) -> Double,
  capacity? : (Int32) -> Double,
) -> @moongraph.Flow raise @moongraph.Refused {
  let c = @internal.take_weight(cost)
  let cap = @internal.take_weight(capacity)
  if source < 0 ||
    source >= @moongraph.Topology::node_count(graph) ||
    sink < 0 ||
    sink >= @moongraph.Topology::node_count(graph) {
    raise @moongraph.Refused::OutOfRange(node=source)
  }
  let net = Network::build(graph, cap)
  let mut total = 0.0
  // Keep taking the cheapest augmenting route until the sink cannot be reached.
  let mut rounds = 0
  while rounds <= @moongraph.Topology::node_count(graph) {
    rounds = rounds + 1
    let sent = net.shift(source, sink, c)
    if sent <= 0.0 {
      break
    }
    total = total + sent
  }
  let flow = net.report(graph)
  { value: total, flow: flow.flow, }
}

///|
/// The cost of a flow, edge by edge.
pub fn[G] flow_cost(
  graph : G,
  flow : @moongraph.Flow,
  cost? : (Int32) -> Double,
) -> Double {
  ignore(graph)
  let c = @internal.take_weight(cost)
  let mut total = 0.0
  for edge, amount in flow.flow {
    total = total + amount * c(edge)
  }
  total
}
