// Iterative deepening depth-first search over any `@moongraph.Topology`.

///|
/// Iterative deepening depth-first search from `source` to `target`, returning
/// the first shortest-hop path found within `max_depth`, or `None` if unreachable.
pub fn[G : @moongraph.Topology] iddfs(
  graph : G,
  source : Int32,
  target : Int32,
  max_depth~ : Int32 = 1000000,
) -> Array[Int32]? {
  let n = graph.node_count()
  if source < 0 || source >= n || target < 0 || target >= n || max_depth < 0 {
    return None
  }
  if source == target {
    return Some([source])
  }
  let on_path = Array::make(n.to_int(), false)
  let path : Array[Int32] = [source]
  on_path[source.to_int()] = true
  fn dls(u : Int32, depth : Int32, limit : Int32) -> Bool {
    if u == target {
      return true
    }
    if depth >= limit {
      return false
    }
    for v in graph.neighbors(u) {
      let vi = v.to_int()
      if !on_path[vi] {
        on_path[vi] = true
        path.push(v)
        if dls(v, depth + 1, limit) {
          return true
        }
        let _ = path.pop()
        on_path[vi] = false
      }
    }
    false
  }

  let cap = if max_depth < n { max_depth } else { n - 1 }
  for limit = 1; limit <= cap; limit = limit + 1 {
    if dls(source, 0, limit) {
      return Some(path)
    }
  }
  None
}
