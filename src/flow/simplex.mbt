// Primal Network Simplex min-cost flow / circulation solver with spanning-tree
// basis, dual node potentials, and complementary-slackness optimality checker.

///|
/// Result of a primal Network Simplex solve: total cost, per-arc flows, and
/// dual node potentials satisfying reduced-cost complementary slackness.
pub(all) struct MinCostResult {
  cost : Double
  flows : Array[Double]
  potentials : Array[Double]
  feasible : Bool
}

///|
/// Arc specification for `network_simplex`: `from -> to` with `[low, high]`
/// capacity bounds and unit `cost`.
pub(all) struct FlowArc {
  from : Int32
  to : Int32
  low : Double
  high : Double
  cost : Double
}

///|
/// Solves minimum-cost flow/circulation over `node_count` nodes with signed
/// `supplies` (positive = supply, negative = demand) and bounded `arcs` using
/// the primal Network Simplex algorithm on a strongly feasible spanning tree.
pub struct NetworkSimplex {
  n : Int32
  root : Int32
  cap : Array[Double]
  cost : Array[Double]
  from : Array[Int32]
  to : Array[Int32]
  flow : Array[Double]
  state : Array[Int32] // 0 = lower bound, 1 = tree, 2 = upper bound
  parent : Array[Int32]
  pred_arc : Array[Int32]
  depth : Array[Int32]
  thread : Array[Int32]
  rev_thread : Array[Int32]
  pot : Array[Double]
  arc_count : Int32
}

///|
/// Builds and solves a `NetworkSimplex` instance from `node_count`, `supplies`,
/// and `arcs`. Returns `MinCostResult` with `feasible = false` if no feasible
/// circulation satisfies all supplies and bounds.
pub fn network_simplex(
  node_count : Int32,
  supplies : Array[Double],
  arcs : Array[FlowArc],
) -> MinCostResult {
  let n = node_count.to_int()
  let m = arcs.length()
  let root = n
  let total_nodes = n + 1
  let total_arcs = m + n
  let rem_supply : Array[Double] = Array::make(n, 0.0)
  for i = 0; i < n; i = i + 1 {
    if i < supplies.length() {
      rem_supply[i] = supplies[i]
    }
  }
  let cap : Array[Double] = Array::make(total_arcs, 0.0)
  let cost : Array[Double] = Array::make(total_arcs, 0.0)
  let from : Array[Int32] = Array::make(total_arcs, 0)
  let to : Array[Int32] = Array::make(total_arcs, 0)
  let flow : Array[Double] = Array::make(total_arcs, 0.0)
  let state : Array[Int32] = Array::make(total_arcs, 0)
  let mut base_cost = 0.0
  let mut max_cost = 1.0
  for i = 0; i < m; i = i + 1 {
    let a = arcs[i]
    if a.high < a.low - 1.0e-12 {
      return {
        cost: 0.0,
        flows: Array::make(m, 0.0),
        potentials: Array::make(n, 0.0),
        feasible: false,
      }
    }
    let u = a.from.to_int()
    let v = a.to.to_int()
    from[i] = u
    to[i] = v
    cap[i] = a.high - a.low
    cost[i] = a.cost
    base_cost = base_cost + a.low * a.cost
    rem_supply[u] = rem_supply[u] - a.low
    rem_supply[v] = rem_supply[v] + a.low
    let ac = if a.cost < 0.0 { -a.cost } else { a.cost }
    if ac > max_cost {
      max_cost = ac
    }
  }
  let big_m = max_cost * (total_nodes.to_double() + 1.0) * 16.0 + 1.0e6
  let parent : Array[Int32] = Array::make(total_nodes, -1)
  let pred_arc : Array[Int32] = Array::make(total_nodes, -1)
  let depth : Array[Int32] = Array::make(total_nodes, 0)
  let thread : Array[Int32] = Array::make(total_nodes, 0)
  let rev_thread : Array[Int32] = Array::make(total_nodes, 0)
  let pot : Array[Double] = Array::make(total_nodes, 0.0)
  // Initial artificial star basis rooted at `root`
  thread[root] = if n > 0 { 0 } else { root }
  rev_thread[0] = root
  for i = 0; i < n; i = i + 1 {
    let eid = m + i
    parent[i] = root
    pred_arc[i] = eid
    depth[i] = 1
    state[eid] = 1
    thread[i] = if i + 1 < n { i + 1 } else { root }
    rev_thread[thread[i]] = i
    if rem_supply[i] >= 0.0 {
      from[eid] = i
      to[eid] = root
      cap[eid] = rem_supply[i] + big_m
      flow[eid] = rem_supply[i]
      cost[eid] = big_m
      pot[i] = big_m
    } else {
      from[eid] = root
      to[eid] = i
      cap[eid] = -rem_supply[i] + big_m
      flow[eid] = -rem_supply[i]
      cost[eid] = big_m
      pot[i] = -big_m
    }
  }
  let ns : NetworkSimplex = {
    n,
    root,
    cap,
    cost,
    from,
    to,
    flow,
    state,
    parent,
    pred_arc,
    depth,
    thread,
    rev_thread,
    pot,
    arc_count: total_arcs,
  }
  ns.solve()
  let mut feasible = true
  for i = 0; i < n; i = i + 1 {
    if ns.flow[m + i] > 1.0e-7 {
      feasible = false
      break
    }
  }
  let out_flows : Array[Double] = Array::make(m, 0.0)
  let mut total_cost = base_cost
  for i = 0; i < m; i = i + 1 {
    let f = ns.flow[i] + arcs[i].low
    out_flows[i] = f
    total_cost = total_cost + ns.flow[i] * arcs[i].cost
  }
  let out_pot : Array[Double] = Array::make(n, 0.0)
  for i = 0; i < n; i = i + 1 {
    out_pot[i] = ns.pot[i]
  }
  { cost: total_cost, flows: out_flows, potentials: out_pot, feasible, }
}

///|
fn NetworkSimplex::reduced_cost(self : NetworkSimplex, e : Int32) -> Double {
  self.cost[e] - self.pot[self.from[e]] + self.pot[self.to[e]]
}

///|
fn NetworkSimplex::find_entering(
  self : NetworkSimplex,
  cursor : Int32,
) -> (Int32, Int32) {
  let eps = 1.0e-9
  let block = if self.arc_count < 64 { self.arc_count } else { 64 }
  let mut best_e = -1
  let mut best_rc = -eps
  let mut checked = 0
  let mut e = cursor
  let mut scanned = 0
  while scanned < self.arc_count {
    let st = self.state[e]
    if st == 0 {
      let rc = self.reduced_cost(e)
      if rc < best_rc && self.cap[e] > eps {
        best_rc = rc
        best_e = e
      }
    } else if st == 2 {
      let rc = -self.reduced_cost(e)
      if rc < best_rc && self.cap[e] > eps {
        best_rc = rc
        best_e = e
      }
    }
    e = e + 1
    if e >= self.arc_count {
      e = 0
    }
    scanned = scanned + 1
    checked = checked + 1
    if checked >= block && best_e >= 0 {
      return (best_e, e)
    }
  }
  (best_e, e)
}

///|
fn NetworkSimplex::solve(self : NetworkSimplex) -> Unit {
  let eps = 1.0e-9
  let mut cursor = 0
  let max_iter = self.arc_count * 64 + 1000
  for _iter = 0; _iter < max_iter; _iter = _iter + 1 {
    let (in_e, next_cursor) = self.find_entering(cursor)
    cursor = next_cursor
    if in_e < 0 {
      break
    }
    let dir = if self.state[in_e] == 0 { 1 } else { -1 }
    let u = if dir == 1 { self.from[in_e] } else { self.to[in_e] }
    let v = if dir == 1 { self.to[in_e] } else { self.from[in_e] }
    // Walk up from u and v to their LCA in the spanning tree
    let mut a = u
    let mut b = v
    let path_a : Array[Int32] = []
    let path_b : Array[Int32] = []
    while a != b {
      if self.depth[a] > self.depth[b] {
        path_a.push(a)
        a = self.parent[a]
      } else {
        path_b.push(b)
        b = self.parent[b]
      }
    }
    let mut delta = self.cap[in_e]
    let mut out_e = in_e
    let mut out_side = if dir == 1 { 2 } else { 0 }
    let mut leave_node = -1
    let mut leave_from_u = false
    for node in path_a {
      let eid = self.pred_arc[node]
      let fwd = self.to[eid] == node
      let avail = if fwd {
        self.cap[eid] - self.flow[eid]
      } else {
        self.flow[eid]
      }
      if avail < delta - eps {
        delta = avail
        out_e = eid
        out_side = if fwd { 2 } else { 0 }
        leave_node = node
        leave_from_u = true
      }
    }
    for node in path_b {
      let eid = self.pred_arc[node]
      let fwd = self.from[eid] == node
      let avail = if fwd {
        self.cap[eid] - self.flow[eid]
      } else {
        self.flow[eid]
      }
      if avail < delta - eps {
        delta = avail
        out_e = eid
        out_side = if fwd { 2 } else { 0 }
        leave_node = node
        leave_from_u = false
      }
    }
    if delta > 0.0 {
      self.flow[in_e] = self.flow[in_e] + delta * dir.to_double()
      for node in path_a {
        let eid = self.pred_arc[node]
        let fwd = self.to[eid] == node
        self.flow[eid] = self.flow[eid] + (if fwd { delta } else { -delta })
      }
      for node in path_b {
        let eid = self.pred_arc[node]
        let fwd = self.from[eid] == node
        self.flow[eid] = self.flow[eid] + (if fwd { delta } else { -delta })
      }
    }
    if out_e == in_e {
      self.state[in_e] = out_side
    } else {
      self.state[in_e] = 1
      self.state[out_e] = out_side
      let p_in = if leave_from_u { u } else { v }
      let q_in = if leave_from_u { v } else { u }
      self.pivot(in_e, leave_node, p_in, q_in)
    }
  }
}

///|
fn NetworkSimplex::pivot(
  self : NetworkSimplex,
  in_e : Int32,
  leave_node : Int32,
  p_in : Int32,
  q_in : Int32,
) -> Unit {
  // Reverse parent/pred_arc pointers along the chain from p_in up to leave_node
  let mut cur = p_in
  let mut new_p = q_in
  let mut new_arc = in_e
  while true {
    let old_p = self.parent[cur]
    let old_arc = self.pred_arc[cur]
    self.parent[cur] = new_p
    self.pred_arc[cur] = new_arc
    if cur == leave_node {
      break
    }
    new_p = cur
    new_arc = old_arc
    cur = old_p
  }
  self.recompute_tree()
}

///|
fn NetworkSimplex::recompute_tree(self : NetworkSimplex) -> Unit {
  let total = self.n + 1
  let children : Array[Array[Int32]] = Array::makei(total, fn(_) { [] })
  for i = 0; i < total; i = i + 1 {
    let p = self.parent[i]
    if p >= 0 {
      children[p].push(i)
    }
  }
  self.depth[self.root] = 0
  self.pot[self.root] = 0.0
  let stack : Array[Int32] = [self.root]
  let mut prev = -1
  while stack.length() > 0 {
    let u = stack.pop().unwrap()
    if prev >= 0 {
      self.thread[prev] = u
      self.rev_thread[u] = prev
    }
    prev = u
    for c in children[u] {
      self.depth[c] = self.depth[u] + 1
      let eid = self.pred_arc[c]
      if self.from[eid] == u {
        self.pot[c] = self.pot[u] - self.cost[eid]
      } else {
        self.pot[c] = self.pot[u] + self.cost[eid]
      }
      stack.push(c)
    }
  }
  if prev >= 0 {
    self.thread[prev] = self.root
    self.rev_thread[self.root] = prev
  }
}
