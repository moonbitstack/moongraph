///|
/// A perfect elimination order: a node order in which the later neighbours of each node
/// are all joined to each other. `None` when the graph is not chordal.
pub fn[G : @moongraph.Topology] perfect_elimination_order(
  graph : G,
) -> Array[Int32]? {
  let n = @moongraph.Topology::node_count(graph)
  // Maximum cardinality search: always take the node with the most already-chosen
  // neighbours, which produces a perfect elimination order exactly when one exists.
  let weight : Array[Int32] = Array::make(n, 0)
  let chosen : Array[Bool] = Array::make(n, false)
  let order : Array[Int32] = []
  for _ in 0..<n {
    let mut pick = -1
    for node in 0..<n {
      if !chosen[node] && (pick < 0 || weight[node] > weight[pick]) {
        pick = node
      }
    }
    if pick < 0 {
      break
    }
    chosen[pick] = true
    order.push(pick)
    for nbr in @moongraph.Topology::neighbors(graph, pick) {
      if !chosen[nbr] {
        weight[nbr] = weight[nbr] + 1
      }
    }
  }
  // The search produces the reverse of an elimination order; the check wants the order
  // itself, so it is turned around first.
  let peo = order.copy()
  peo.rev_in_place()
  let position : Array[Int32] = Array::make(n, 0)
  for i in 0..<peo.length() {
    position[peo[i]] = i
  }
  let mut chordal = true
  for node in 0..<n {
    let later : Array[Int32] = []
    for nbr in @internal.distinct_neighbors(graph, node) {
      if position[nbr] > position[node] {
        later.push(nbr)
      }
    }
    for i in 0..<later.length() {
      for j in (i + 1)..<later.length() {
        if !@internal.adjacent(graph, later[i], later[j]) {
          chordal = false
        }
      }
    }
  }
  if chordal {
    Some(peo)
  } else {
    None
  }
}

///|
/// Whether every cycle of four or more nodes has a chord.
pub fn[G : @moongraph.Topology] is_chordal(graph : G) -> Bool {
  perfect_elimination_order(graph) is Some(_)
}

///|
/// The maximal cliques of a chordal graph, read off its elimination order: the node and
/// its later neighbours form one, and the ones that another contains are dropped.
pub fn[G : @moongraph.Topology] chordal_cliques(
  graph : G,
) -> @moongraph.Cliques {
  let n = @moongraph.Topology::node_count(graph)
  let members : Array[Array[Int32]] = []
  match perfect_elimination_order(graph) {
    None => ()
    Some(order) => {
      let position : Array[Int32] = Array::make(n, 0)
      for i in 0..<order.length() {
        position[order[i]] = i
      }
      for node in 0..<n {
        let clique : Array[Int32] = [node]
        for nbr in @internal.distinct_neighbors(graph, node) {
          if position[nbr] > position[node] {
            clique.push(nbr)
          }
        }
        clique.sort()
        let mut contained = false
        for other in members {
          if contains_all(other, clique) {
            contained = true
            break
          }
        }
        if !contained {
          members.push(clique)
        }
      }
    }
  }
  { members, }
}

///|
/// Whether the second set is part of the first.
fn contains_all(outer : Array[Int32], inner : Array[Int32]) -> Bool {
  for node in inner {
    if !outer.contains(node) {
      return false
    }
  }
  true
}

///|
/// The width of the tree decomposition the elimination order gives: one less than the
/// largest clique in it.
pub fn[G : @moongraph.Topology] chordal_treewidth(graph : G) -> Int32 {
  let mut best = 0
  for clique in chordal_cliques(graph).members {
    if clique.length() - 1 > best {
      best = clique.length() - 1
    }
  }
  best
}

///|
/// The edges that have to be added to make the graph chordal, keeping the elimination
/// order the search found. A graph that is already chordal gets none.
pub fn[G : @moongraph.Topology] chordal_fill_in(
  graph : G,
) -> Array[(Int32, Int32)] {
  let n = @moongraph.Topology::node_count(graph)
  let out : Array[(Int32, Int32)] = []
  let order = match perfect_elimination_order(graph) {
    None => return out
    Some(order) => order
  }
  let position : Array[Int32] = Array::make(n, 0)
  for i in 0..<order.length() {
    position[order[i]] = i
  }
  for node in 0..<n {
    let later : Array[Int32] = []
    for nbr in @internal.distinct_neighbors(graph, node) {
      if position[nbr] > position[node] {
        later.push(nbr)
      }
    }
    for i in 0..<later.length() {
      for j in (i + 1)..<later.length() {
        if !@internal.adjacent(graph, later[i], later[j]) {
          out.push((later[i], later[j]))
        }
      }
    }
  }
  out
}

///|
/// Whether every induced subgraph has a clique and an independent set of the same size,
/// which chordal graphs and bipartite graphs both satisfy.
pub fn[G : @moongraph.Topology] is_perfect(graph : G) -> Bool {
  is_chordal(graph) || @internal.is_bipartite(graph)
}
