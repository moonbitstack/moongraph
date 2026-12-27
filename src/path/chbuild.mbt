// Contraction hierarchies: one preprocessing pass, then queries that only climb.
//
// The idea is the one ch-router and every road-network router is built on. Contract the nodes
// one at a time, always the one that costs least to remove — the one whose removal forces the
// fewest shortcuts. When a node goes, every route that used to pass through it becomes a
// shortcut between its neighbours, so the route survives without the node. Order the
// contractions and every remaining arc points up or down that order, and a query that only
// walks upward from both ends meets in the middle after settling a fraction of the graph.
//
// The preprocessing here is the simple one: a linear scan picks the next node rather than a
// priority queue repairing the order, and the witness search is an exact Dijkstra pruned at the
// shortcut's cost. That keeps the code short and the result correct; on a country-sized road
// network one would want the queue and a hop-limited witness search.

///|
/// The working arcs, with the shortcut tree each one came from, and the two incidence lists the
/// contraction keeps up to date.
priv struct Arcs {
  froms : Array[Int32]
  tos : Array[Int32]
  costs : Array[Double]
  /// The arc this one replaces on the way in, or `-1` when it is one of the graph's own.
  left : Array[Int32]
  /// The arc this one replaces on the way out, or `-1`.
  right : Array[Int32]
  alive : Array[Bool]
  out : Array[Array[Int32]]
  inn : Array[Array[Int32]]
}

///|
fn arcs_new(n : Int32) -> Arcs {
  let out : Array[Array[Int32]] = []
  let inn : Array[Array[Int32]] = []
  for _ in 0..<n {
    out.push([])
    inn.push([])
  }
  { froms: [], tos: [], costs: [], left: [], right: [], alive: [], out, inn, }
}

///|
fn Arcs::arcs_add(
  self : Arcs,
  from : Int32,
  to : Int32,
  cost : Double,
  left : Int32,
  right : Int32,
) -> Int32 {
  let id = self.froms.length()
  self.froms.push(from)
  self.tos.push(to)
  self.costs.push(cost)
  self.left.push(left)
  self.right.push(right)
  self.alive.push(true)
  self.out[from].push(id)
  self.inn[to].push(id)
  id
}

///|
/// How many arcs a contraction of this node would touch: the product of its live in- and
/// out-degrees is the number of pairs that may need a shortcut, and the sum is what the
/// contraction takes away. Lower is cheaper, and the node is contracted first.
fn Arcs::contract_priority(self : Arcs, node : Int32) -> Int32 {
  let mut ins = 0
  for arc in self.inn[node] {
    if self.alive[arc] {
      ins = ins + 1
    }
  }
  let mut outs = 0
  for arc in self.out[node] {
    if self.alive[arc] {
      outs = outs + 1
    }
  }
  ins * outs + ins + outs
}

///|
/// Whether the working graph already has a route from `from` to `to` no more expensive than
/// `limit` that does not pass through `banned`: the witness that makes a shortcut unnecessary.
///
/// The walk is an exact Dijkstra over the live arcs, cut off at `limit`. Cut off at that cost it
/// can only miss a witness that is no cheaper than the shortcut, which is not a witness at all,
/// so the answer agrees with a full search.
fn Arcs::has_witness(
  self : Arcs,
  from : Int32,
  to : Int32,
  limit : Double,
  banned : Int32,
) -> Bool {
  if from == to {
    return true
  }
  let n = self.out.length()
  let distance : Array[Double?] = Array::make(n, (None : Double?))
  let heap = @moonstl.PairingHeap::new_by(cmp=@internal.entry_cmp)
  distance[from] = Some(0.0)
  heap.insert((0.0, from)) |> ignore
  while heap.pop() is Some((cost, node)) {
    match distance[node] {
      Some(best) => if cost > best { continue }
      None => continue
    }
    if cost > limit {
      return false
    }
    if node == to {
      return true
    }
    for arc in self.out[node] {
      if !self.alive[arc] {
        continue
      }
      let next = self.tos[arc]
      if next == banned {
        continue
      }
      let step = cost + self.costs[arc]
      if step > limit {
        continue
      }
      let better = match distance[next] {
        Some(old) => step < old
        None => true
      }
      if better {
        distance[next] = Some(step)
        heap.insert((step, next)) |> ignore
      }
    }
  }
  false
}

///|
/// Whether some live arc already joins `from` to `to` at no more than `cost`, in which case a
/// new shortcut would only be a longer duplicate.
fn Arcs::has_cheaper_arc(
  self : Arcs,
  from : Int32,
  to : Int32,
  cost : Double,
) -> Bool {
  for arc in self.out[from] {
    if self.alive[arc] && self.tos[arc] == to && self.costs[arc] <= cost {
      return true
    }
  }
  false
}

///|
/// Take one node out of the working graph, adding the shortcuts that keep every route through
/// it, and retire the arcs that touched it.
fn Arcs::contract(self : Arcs, node : Int32) -> Unit {
  let ins : Array[Int32] = []
  for arc in self.inn[node] {
    if self.alive[arc] {
      ins.push(arc)
    }
  }
  let outs : Array[Int32] = []
  for arc in self.out[node] {
    if self.alive[arc] {
      outs.push(arc)
    }
  }
  for incoming in ins {
    let from = self.froms[incoming]
    for outgoing in outs {
      let to = self.tos[outgoing]
      if from == to {
        continue
      }
      let cost = self.costs[incoming] + self.costs[outgoing]
      if self.has_witness(from, to, cost, node) {
        continue
      }
      if self.has_cheaper_arc(from, to, cost) {
        continue
      }
      self.arcs_add(from, to, cost, incoming, outgoing) |> ignore
    }
  }
  // The node is gone, so the arcs that ran into or out of it are gone with it. They stay in the
  // structure — the query graph keeps every arc — but the preprocessing never walks them again.
  for arc in ins {
    self.alive[arc] = false
  }
  for arc in outs {
    self.alive[arc] = false
  }
}

///|
/// A graph prepared for repeated cheapest-route queries: the contraction order, and the two
/// halves of every arc, arranged so that a query only ever climbs.
///
/// Building one costs a preprocessing pass; after that a query settles far fewer nodes than
/// Dijkstra would, because it never walks down the order. It is worth it when the same graph is
/// asked many times — a road network answering route requests.
pub(all) struct ContractionHierarchy {
  /// The order each node was contracted in, `0` first. The upward search only climbs it.
  rank : Array[Int32]
  /// The arcs that climb: `(to, cost, arc)` for each arc whose target ranks higher.
  up : Array[Array[(Int32, Double, Int32)]]
  /// The same arcs seen from the other end: `(from, cost, arc)` for each arc whose source
  /// ranks higher. The backward search walks these.
  down : Array[Array[(Int32, Double, Int32)]]
  /// The source of each arc.
  froms : Array[Int32]
  /// The target of each arc.
  tos : Array[Int32]
  /// The cost of each arc.
  costs : Array[Double]
  /// For a shortcut, the arc it replaces on the way in; `-1` for an arc of the graph's own.
  left : Array[Int32]
  /// For a shortcut, the arc it replaces on the way out; `-1` for an arc of the graph's own.
  right : Array[Int32]
}

///|
/// What one query found: where the two searches met, what it cost, and the arcs each of them
/// walked to get there.
priv struct Meeting {
  node : Int32
  cost : Double
  forward : Array[Int32?]
  backward : Array[Int32?]
}
