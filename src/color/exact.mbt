///|
/// A colouring of the edges: no two edges of the same colour share a node.
///
/// Greedy by edge number, which is the smallest number of colours Vizing's theorem
/// allows within one.
pub fn[G : @moongraph.Topology] edge_coloring(graph : G) -> @moongraph.Coloring {
  let n = @moongraph.Topology::node_count(graph)
  let total = @moongraph.Topology::edge_count(graph)
  let colour : Array[Int32] = Array::make(total, -1)
  let mut count = 0
  for node in 0..<n {
    let eids = @moongraph.Topology::incident(graph, node)
    for edge in eids {
      if edge < 0 || edge >= total || colour[edge] >= 0 {
        continue
      }
      let (a, b) = @moongraph.Topology::endpoints(graph, edge)
      let taken : Array[Bool] = []
      for other in @moongraph.Topology::incident(graph, a) {
        let value = colour[other]
        if other != edge && value >= 0 {
          while taken.length() <= value {
            taken.push(false)
          }
          taken[value] = true
        }
      }
      if b >= 0 && b < n {
        for other in @moongraph.Topology::incident(graph, b) {
          let value = colour[other]
          if other != edge && value >= 0 {
            while taken.length() <= value {
              taken.push(false)
            }
            taken[value] = true
          }
        }
      }
      let mut pick = 0
      while pick < taken.length() && taken[pick] {
        pick = pick + 1
      }
      colour[edge] = pick
      if pick + 1 > count {
        count = pick + 1
      }
    }
  }
  { color: colour, count, }
}

///|
/// Whether no two neighbours share a colour.
pub fn[G : @moongraph.Topology] is_coloring(
  graph : G,
  coloring : @moongraph.Coloring,
) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  for node in 0..<n {
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      if nbr != node && coloring.color[node] == coloring.color[nbr] {
        return false
      }
    }
  }
  true
}

///|
/// Whether no two edges of the same colour touch.
pub fn[G : @moongraph.Topology] is_edge_coloring(
  graph : G,
  coloring : @moongraph.Coloring,
) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  for node in 0..<n {
    let eids = @moongraph.Topology::incident(graph, node)
    for i in 0..<eids.length() {
      for j in (i + 1)..<eids.length() {
        let a = eids[i]
        let b = eids[j]
        if a != b && a < coloring.color.length() && b < coloring.color.length() {
          if coloring.color[a] == coloring.color[b] {
            return false
          }
        }
      }
    }
  }
  true
}

///|
/// The fewest colours any colouring needs, by trying each count in turn.
///
/// Refuses `NoSolution` when `limit` colours are not enough, rather than answering a
/// number that would quietly mean "at least this many".
pub fn[G : @moongraph.Topology] chromatic_number(
  graph : G,
  limit~ : Int32 = 32,
) -> Int32 raise @moongraph.Refused {
  let n = @moongraph.Topology::node_count(graph)
  if n == 0 {
    return 0
  }
  let cap = if limit < 1 { 1 } else { limit }
  let colour : Array[Int32] = Array::make(n, -1)
  for candidate in 1..<(cap + 1) {
    if colour_try(graph, colour, 0, candidate) {
      return candidate
    }
  }
  raise @moongraph.Refused::NoSolution
}

///|
/// Whether the nodes from `at` on can be coloured with `limit` colours.
fn[G : @moongraph.Topology] colour_try(
  graph : G,
  colour : Array[Int32],
  at : Int32,
  limit : Int32,
) -> Bool {
  let n = @moongraph.Topology::node_count(graph)
  if at == n {
    return true
  }
  for candidate in 0..<limit {
    let mut clash = false
    for nbr in @moongraph.Topology::neighbors(graph, at) {
      if nbr != at && colour[nbr] == candidate {
        clash = true
        break
      }
    }
    if !clash {
      colour[at] = candidate
      if colour_try(graph, colour, at + 1, limit) {
        return true
      }
      colour[at] = -1
    }
  }
  false
}
