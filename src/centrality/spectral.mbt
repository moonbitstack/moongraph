///|
/// The score a walk that keeps stepping to a neighbour settles on, by power iteration
/// over the adjacency matrix.
pub fn[G : @moongraph.Topology] eigenvector_centrality(
  graph : G,
  iterations~ : Int32 = 100,
  tolerance~ : Double = 1.0e-9,
) -> @moongraph.Scores {
  let n = @moongraph.Topology::node_count(graph)
  let score : Array[Double] = Array::make(n, 0.0)
  if n == 0 {
    return { score, }
  }
  for node in 0..<n {
    score[node] = 1.0
  }
  for _ in 0..<iterations {
    let next : Array[Double] = Array::make(n, 0.0)
    for node in 0..<n {
      for nbr in @internal.distinct_neighbors(graph, node) {
        next[nbr] = next[nbr] + score[node]
      }
    }
    let norm = magnitude(next)
    if norm == 0.0 {
      break
    }
    let mut moved = 0.0
    for node in 0..<n {
      let value = next[node] / norm
      let delta = value - score[node]
      moved = moved + (if delta < 0.0 { -delta } else { delta })
      score[node] = value
    }
    if moved < tolerance {
      break
    }
  }
  { score, }
}

///|
fn magnitude(values : Array[Double]) -> Double {
  let mut total = 0.0
  for value in values {
    total = total + value * value
  }
  square_root(total)
}

///|
fn square_root(value : Double) -> Double {
  if value <= 0.0 {
    return 0.0
  }
  let mut guess = if value > 1.0 { value } else { 1.0 }
  for _ in 0..<60 {
    guess = 0.5 * (guess + value / guess)
  }
  guess
}

///|
/// PageRank: the share of a walk's time each node holds, with a jump back to a random
/// node now and then.
///
/// `damping` is the chance of following an edge instead of jumping, 0.85 by default.
/// `personalization`, when provided, specifies the non-negative restart distribution.
pub fn[G : @moongraph.Topology] pagerank(
  graph : G,
  damping~ : Double = 0.85,
  iterations~ : Int32 = 100,
  tolerance~ : Double = 1.0e-9,
  personalization? : Array[Double],
) -> @moongraph.Scores {
  let n = @moongraph.Topology::node_count(graph)
  let score : Array[Double] = Array::make(n, 0.0)
  if n == 0 {
    return { score, }
  }
  let uniform = 1.0 / n.to_double()
  let restart : Array[Double] = match personalization {
    Some(p) if p.length() == n => {
      let mut total = 0.0
      for v in p {
        if v > 0.0 {
          total = total + v
        }
      }
      if total > 0.0 {
        Array::makei(n, fn(i) {
          let v = p[i]
          if v > 0.0 {
            v / total
          } else {
            0.0
          }
        })
      } else {
        Array::make(n, uniform)
      }
    }
    _ => Array::make(n, uniform)
  }
  for node in 0..<n {
    score[node] = restart[node]
  }
  let out_degree : Array[Int32] = Array::make(n, 0)
  for node in 0..<n {
    out_degree[node] = @internal.distinct_neighbors(graph, node).length()
  }
  for _ in 0..<iterations {
    let next : Array[Double] = Array::make(n, 0.0)
    let mut dangling = 0.0
    for node in 0..<n {
      if out_degree[node] == 0 {
        dangling = dangling + score[node]
      } else {
        let share = score[node] / out_degree[node].to_double()
        for nbr in @internal.distinct_neighbors(graph, node) {
          next[nbr] = next[nbr] + share
        }
      }
    }
    let mut moved = 0.0
    for node in 0..<n {
      let value = (1.0 - damping) * restart[node] +
        damping * (next[node] + dangling * restart[node])
      let delta = value - score[node]
      moved = moved + (if delta < 0.0 { -delta } else { delta })
      score[node] = value
    }
    if moved < tolerance {
      break
    }
  }
  { score, }
}

///|
/// The hub and authority scores a link graph implies, by the iteration that gives each
/// node the sum of its neighbours' authority and the other way round.
pub fn[G : @moongraph.Topology] hits(
  graph : G,
  iterations~ : Int32 = 100,
) -> (@moongraph.Scores, @moongraph.Scores) {
  let n = @moongraph.Topology::node_count(graph)
  let hub : Array[Double] = Array::make(n, 1.0)
  let authority : Array[Double] = Array::make(n, 1.0)
  for _ in 0..<iterations {
    let next_authority : Array[Double] = Array::make(n, 0.0)
    for node in 0..<n {
      for nbr in @internal.distinct_neighbors(graph, node) {
        next_authority[nbr] = next_authority[nbr] + hub[node]
      }
    }
    let authority_norm = magnitude(next_authority)
    if authority_norm > 0.0 {
      for node in 0..<n {
        authority[node] = next_authority[node] / authority_norm
      }
    }
    let next_hub : Array[Double] = Array::make(n, 0.0)
    for node in 0..<n {
      for nbr in @internal.distinct_neighbors(graph, node) {
        next_hub[node] = next_hub[node] + authority[nbr]
      }
    }
    let hub_norm = magnitude(next_hub)
    if hub_norm > 0.0 {
      for node in 0..<n {
        hub[node] = next_hub[node] / hub_norm
      }
    }
  }
  ({ score: hub, }, { score: authority, })
}

///|
/// Katz centrality: every route between two nodes counts, with longer routes counting
/// less, which makes it work on graphs a power iteration would stall on.
pub fn[G : @moongraph.Topology] katz(
  graph : G,
  alpha~ : Double = 0.1,
  beta~ : Double = 1.0,
  iterations~ : Int32 = 100,
) -> @moongraph.Scores {
  let n = @moongraph.Topology::node_count(graph)
  let mut score : Array[Double] = Array::make(n, 0.0)
  for _ in 0..<iterations {
    let next : Array[Double] = Array::make(n, 0.0)
    for node in 0..<n {
      let mut total = 0.0
      for nbr in @internal.distinct_neighbors(graph, node) {
        total = total + score[nbr]
      }
      next[node] = beta + alpha * total
    }
    score = next
  }
  { score, }
}
