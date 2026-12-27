// Shared view, lookup, payload, and Topology/Inbound impls for Graph and StableGraph.

///|
/// Whether a node number is inside the graph.
pub fn[N, E] Graph::contains_node(self : Graph[N, E], node : Int32) -> Bool {
  node >= 0 && node < self.nodes.length()
}

///|
/// Whether the edge exists and has not been removed.
pub fn[N, E] Graph::contains_edge(self : Graph[N, E], edge : Int32) -> Bool {
  edge >= 0 && edge < self.alive.length() && self.alive[edge]
}

///|
/// The lowest-numbered edge from `from` to `to`, or `None` when there is none. In
/// an undirected graph either direction counts.
pub fn[N, E] Graph::find_edge(
  self : Graph[N, E],
  from : Int32,
  to : Int32,
) -> Int32? {
  if from < 0 || from >= self.out_eids.length() {
    return None
  }
  for eid in self.out_eids[from] {
    if self.matches(eid, from, to) {
      return Some(eid)
    }
  }
  None
}

///|
/// Every edge between the pair, in number order.
pub fn[N, E] Graph::find_edges(
  self : Graph[N, E],
  from : Int32,
  to : Int32,
) -> Array[Int32] {
  let out : Array[Int32] = []
  if from < 0 || from >= self.out_eids.length() {
    return out
  }
  for eid in self.out_eids[from] {
    if self.matches(eid, from, to) {
      out.push(eid)
    }
  }
  out
}

///|
/// Whether an edge is the one between the pair, reading the endpoints the way the
/// graph's direction says to.
fn[N, E] Graph::matches(
  self : Graph[N, E],
  eid : Int32,
  from : Int32,
  to : Int32,
) -> Bool {
  let a = self.froms[eid]
  let b = self.tos[eid]
  if self.directed {
    a == from && b == to
  } else {
    (a == from && b == to) || (a == to && b == from)
  }
}

///|
/// Every node number, ascending.
pub fn[N, E] Graph::nodes(self : Graph[N, E]) -> Iter[Int32] {
  let total = self.nodes.length()
  let at = [0]
  Iter::Iter(fn() {
    if at[0] < total {
      let node = at[0]
      at[0] = node + 1
      Some(node)
    } else {
      None
    }
  })
}

///|
/// Every live edge number, ascending.
pub fn[N, E] Graph::edges(self : Graph[N, E]) -> Iter[Int32] {
  let total = self.alive.length()
  let at = [0]
  Iter::Iter(fn() {
    while at[0] < total && !self.alive[at[0]] {
      at[0] = at[0] + 1
    }
    if at[0] < total {
      let eid = at[0]
      at[0] = eid + 1
      Some(eid)
    } else {
      None
    }
  })
}

///|
/// The payload of a node. Reading a number outside the graph aborts, which is the
/// only place in this package that does: a payload has no neutral value to give.
#alias("_[_]")
pub fn[N, E] Graph::node_data(self : Graph[N, E], node : Int32) -> N {
  self.nodes[node]
}

///|
/// The payload of an edge.
pub fn[N, E] Graph::edge_data(self : Graph[N, E], edge : Int32) -> E {
  self.payload[edge]
}

///|
/// Replaces a node's payload.
#alias("_[_]=_")
pub fn[N, E] Graph::set_node_data(
  self : Graph[N, E],
  node : Int32,
  data : N,
) -> Unit {
  self.nodes[node] = data
}

///|
/// Replaces an edge's payload.
pub fn[N, E] Graph::set_edge_data(
  self : Graph[N, E],
  edge : Int32,
  data : E,
) -> Unit {
  self.payload[edge] = data
}

///|
pub extend Graph with Topology::{
  node_count,
  edge_count,
  directed,
  neighbors,
  incident,
  endpoints,
}

///|
pub extend Graph with Inbound::{in_neighbors, in_incident}

///|
/// Whether a node number is inside the graph and occupied.
pub fn[N, E] StableGraph::contains_node(
  self : StableGraph[N, E],
  node : Int32,
) -> Bool {
  node >= 0 && node < self.nodes.length() && self.node_alive[node]
}

///|
/// Whether the edge exists and has not been removed.
pub fn[N, E] StableGraph::contains_edge(
  self : StableGraph[N, E],
  edge : Int32,
) -> Bool {
  edge >= 0 && edge < self.alive.length() && self.alive[edge]
}

///|
/// The lowest-numbered edge from `from` to `to`.
pub fn[N, E] StableGraph::find_edge(
  self : StableGraph[N, E],
  from : Int32,
  to : Int32,
) -> Int32? {
  if from < 0 || from >= self.out_eids.length() {
    return None
  }
  for eid in self.out_eids[from] {
    let a = self.froms[eid]
    let b = self.tos[eid]
    if self.directed {
      if a == from && b == to {
        return Some(eid)
      }
    } else if (a == from && b == to) || (a == to && b == from) {
      return Some(eid)
    }
  }
  None
}

///|
/// Every edge between the pair, in number order.
pub fn[N, E] StableGraph::find_edges(
  self : StableGraph[N, E],
  from : Int32,
  to : Int32,
) -> Array[Int32] {
  let out : Array[Int32] = []
  if from < 0 || from >= self.out_eids.length() {
    return out
  }
  for eid in self.out_eids[from] {
    let a = self.froms[eid]
    let b = self.tos[eid]
    let hit = if self.directed {
      a == from && b == to
    } else {
      (a == from && b == to) || (a == to && b == from)
    }
    if hit {
      out.push(eid)
    }
  }
  out
}

///|
/// Every occupied node number, ascending.
pub fn[N, E] StableGraph::nodes(self : StableGraph[N, E]) -> Iter[Int32] {
  let total = self.nodes.length()
  let at = [0]
  Iter::Iter(fn() {
    while at[0] < total && !self.node_alive[at[0]] {
      at[0] = at[0] + 1
    }
    if at[0] < total {
      let node = at[0]
      at[0] = node + 1
      Some(node)
    } else {
      None
    }
  })
}

///|
/// Every live edge number, ascending.
pub fn[N, E] StableGraph::edges(self : StableGraph[N, E]) -> Iter[Int32] {
  let total = self.alive.length()
  let at = [0]
  Iter::Iter(fn() {
    while at[0] < total && !self.alive[at[0]] {
      at[0] = at[0] + 1
    }
    if at[0] < total {
      let eid = at[0]
      at[0] = eid + 1
      Some(eid)
    } else {
      None
    }
  })
}

///|
/// The payload of an occupied node.
#alias("_[_]")
pub fn[N, E] StableGraph::node_data(
  self : StableGraph[N, E],
  node : Int32,
) -> N {
  self.nodes[node]
}

///|
/// The payload of an edge.
pub fn[N, E] StableGraph::edge_data(
  self : StableGraph[N, E],
  edge : Int32,
) -> E {
  self.payload[edge]
}

///|
/// Replaces a node's payload.
#alias("_[_]=_")
pub fn[N, E] StableGraph::set_node_data(
  self : StableGraph[N, E],
  node : Int32,
  data : N,
) -> Unit {
  self.nodes[node] = data
}

///|
/// Replaces an edge's payload.
pub fn[N, E] StableGraph::set_edge_data(
  self : StableGraph[N, E],
  edge : Int32,
  data : E,
) -> Unit {
  self.payload[edge] = data
}

///|
pub extend StableGraph with Topology::{
  node_count,
  edge_count,
  directed,
  neighbors,
  incident,
  endpoints,
}

///|
pub extend StableGraph with Inbound::{in_neighbors, in_incident}

///|
pub impl[N, E] Topology for Graph[N, E] with fn node_count(self) {
  self.nodes.length()
}

///|
pub impl[N, E] Topology for Graph[N, E] with fn edge_count(self) {
  self.live
}

///|
pub impl[N, E] Topology for Graph[N, E] with fn directed(self) {
  self.directed
}

///|
pub impl[N, E] Topology for Graph[N, E] with fn neighbors(self, node) {
  if node < 0 || node >= self.out_nbrs.length() {
    return self.empty[:]
  }
  self.out_nbrs[node][:]
}

///|
pub impl[N, E] Topology for Graph[N, E] with fn incident(self, node) {
  if node < 0 || node >= self.out_eids.length() {
    return self.empty[:]
  }
  self.out_eids[node][:]
}

///|
pub impl[N, E] Topology for Graph[N, E] with fn endpoints(self, edge) {
  if edge < 0 || edge >= self.froms.length() {
    return (-1, -1)
  }
  (self.froms[edge], self.tos[edge])
}

///|
pub impl[N, E] Inbound for Graph[N, E] with fn in_neighbors(self, node) {
  if !self.directed {
    if node < 0 || node >= self.out_nbrs.length() {
      return self.empty[:]
    }
    return self.out_nbrs[node][:]
  }
  if node < 0 || node >= self.in_nbrs.length() {
    return self.empty[:]
  }
  self.in_nbrs[node][:]
}

///|
pub impl[N, E] Inbound for Graph[N, E] with fn in_incident(self, node) {
  if !self.directed {
    if node < 0 || node >= self.out_eids.length() {
      return self.empty[:]
    }
    return self.out_eids[node][:]
  }
  if node < 0 || node >= self.in_eids.length() {
    return self.empty[:]
  }
  self.in_eids[node][:]
}
