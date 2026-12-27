// The Leiden walk, in its own file because it carries a small weighted graph with it.
//
// Louvain has two known faults: a node that moves alone can cut its old group in two,
// and a group that is only held together through another group disappears once the
// other group leaves. Leiden answers both by refining every group into pieces that are
// each connected before the graph is folded, and by folding the refined pieces rather
// than the coarse groups. The refinement below does exactly that: a node only joins a
// piece that one of its own neighbours already belongs to.

///|
/// A graph with edge weights, which is what the folds of the walk need: once a group
/// of nodes becomes one node, the edges between the groups carry a count.
priv struct Weighted {
  size : Int32
  nbrs : Array[Array[Int32]]
  weights : Array[Array[Double]]
  loops : Array[Double]
  degree : Array[Double]
  total : Double
}

///|
/// The graph as it comes in: weight one on every edge, and a self-loop kept as a loop
/// so that it stays inside whatever group its node ends up in.
fn[G : @moongraph.Topology] Weighted::from_topology(graph : G) -> Weighted {
  let size = @moongraph.Topology::node_count(graph)
  let nbrs : Array[Array[Int32]] = Array::makei(size, fn(_) {
    ([] : Array[Int32])
  })
  let weights : Array[Array[Double]] = Array::makei(size, fn(_) {
    ([] : Array[Double])
  })
  let loops : Array[Double] = Array::make(size, 0.0)
  for edge in 0..<@moongraph.Topology::edge_count(graph) {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a < 0 || b < 0 || a >= size || b >= size {
      continue
    }
    if a == b {
      loops[a] = loops[a] + 1.0
      continue
    }
    // Both directions, so that a neighbour lookup is one array read either way.
    nbrs[a].push(b)
    weights[a].push(1.0)
    nbrs[b].push(a)
    weights[b].push(1.0)
  }
  let degree : Array[Double] = Array::make(size, 0.0)
  let mut total = 0.0
  for node in 0..<size {
    let (unique, shared) = tidy(nbrs[node], weights[node])
    nbrs[node] = unique
    weights[node] = shared
    let mut sum = 0.0
    for weight in shared {
      sum = sum + weight
    }
    degree[node] = sum + 2.0 * loops[node]
    total = total + degree[node]
  }
  { size, nbrs, weights, loops, degree, total: total / 2.0, }
}

///|
/// Folds repeated neighbours into one entry, summing their weights, and leaves the
/// list sorted by neighbour number so that two runs agree.
fn tidy(
  nbrs : Array[Int32],
  weights : Array[Double],
) -> (Array[Int32], Array[Double]) {
  let pairs : Array[(Int32, Double)] = Array::makei(nbrs.length(), fn(i) {
    (nbrs[i], weights[i])
  })
  pairs.sort_by(fn(x, y) {
    if x.0 < y.0 {
      -1
    } else if x.0 > y.0 {
      1
    } else {
      0
    }
  })
  let unique : Array[Int32] = []
  let shared : Array[Double] = []
  for pair in pairs {
    if unique.length() > 0 && unique[unique.length() - 1] == pair.0 {
      let last = shared.length() - 1
      shared[last] = shared[last] + pair.1
    } else {
      unique.push(pair.0)
      shared.push(pair.1)
    }
  }
  (unique, shared)
}

///|
/// The graph folded along `label`: one node per label, the edges inside a label kept
/// as a loop, and the edges between labels carrying the sum of what joined them.
fn Weighted::fold(
  self : Weighted,
  label : Array[Int32],
  count : Int32,
) -> Weighted {
  let nbrs : Array[Array[Int32]] = Array::makei(count, fn(_) {
    ([] : Array[Int32])
  })
  let weights : Array[Array[Double]] = Array::makei(count, fn(_) {
    ([] : Array[Double])
  })
  let loops : Array[Double] = Array::make(count, 0.0)
  for node in 0..<self.size {
    let here = label[node]
    loops[here] = loops[here] + self.loops[node]
    for at in 0..<self.nbrs[node].length() {
      let other = self.nbrs[node][at]
      let weight = self.weights[node][at]
      let there = label[other]
      if here == there {
        // The two ends of an inside edge each report it once; half of each adds up
        // to the one edge it is.
        loops[here] = loops[here] + weight / 2.0
      } else {
        nbrs[here].push(there)
        weights[here].push(weight)
      }
    }
  }
  let degree : Array[Double] = Array::make(count, 0.0)
  let mut total = 0.0
  for node in 0..<count {
    let (unique, shared) = tidy(nbrs[node], weights[node])
    nbrs[node] = unique
    weights[node] = shared
    let mut sum = 0.0
    for weight in shared {
      sum = sum + weight
    }
    degree[node] = sum + 2.0 * loops[node]
    total = total + degree[node]
  }
  { size: count, nbrs, weights, loops, degree, total: total / 2.0, }
}

///|
/// Every node takes the community that raises modularity most, starting from `opening`,
/// in a queue that re-admits a node whenever a neighbour moves.
fn Weighted::local_move(
  self : Weighted,
  opening : Array[Int32],
  groups : Int32,
  resolution : Double,
) -> Array[Int32] {
  let size = self.size
  let label = opening.copy()
  if self.total <= 0.0 {
    return label
  }
  let totals : Array[Double] = Array::make(groups, 0.0)
  for node in 0..<size {
    totals[label[node]] = totals[label[node]] + self.degree[node]
  }
  let queue : Array[Int32] = Array::makei(size, fn(i) { i })
  let waiting : Array[Bool] = Array::make(size, true)
  let mut head = 0
  let square = 2.0 * self.total * self.total
  while head < queue.length() {
    let node = queue[head]
    head = head + 1
    waiting[node] = false
    let own = label[node]
    let weight = self.degree[node]
    // Compare the gain of every community the node touches, with the node taken out
    // of its own first so that staying put is scored like any other move.
    totals[own] = totals[own] - weight
    let shared : Array[Int32] = []
    let amount : Array[Double] = []
    for at in 0..<self.nbrs[node].length() {
      let there = label[self.nbrs[node][at]]
      let edge = self.weights[node][at]
      let mut found = -1
      for i in 0..<shared.length() {
        if shared[i] == there {
          found = i
          break
        }
      }
      if found >= 0 {
        amount[found] = amount[found] + edge
      } else {
        shared.push(there)
        amount.push(edge)
      }
    }
    // Staying put is scored the same way as moving, and wins every tie, which is
    // what keeps the walk from drifting on rounding noise.
    let mut keep = -resolution * weight * totals[own] / square
    for i in 0..<shared.length() {
      if shared[i] == own {
        keep = amount[i] / self.total -
          resolution * weight * totals[own] / square
        break
      }
    }
    let mut best = own
    let mut best_gain = keep
    for i in 0..<shared.length() {
      let there = shared[i]
      if there == own {
        continue
      }
      let gain = amount[i] / self.total -
        resolution * weight * totals[there] / square
      if gain > best_gain + 1.0e-12 {
        best_gain = gain
        best = there
      }
    }
    label[node] = best
    totals[best] = totals[best] + weight
    if best != own {
      for at in 0..<self.nbrs[node].length() {
        let other = self.nbrs[node][at]
        if !waiting[other] {
          waiting[other] = true
          queue.push(other)
        }
      }
    }
  }
  label
}
