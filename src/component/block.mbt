// Edge-biconnected components and the block-cut tree of an undirected graph.

///|
/// Edge-biconnected components (2-edge-connected components): maximal vertex sets
/// that remain connected after removing any single edge (bridges).
pub fn[G : @moongraph.Topology] edge_biconnected_components(
  graph : G,
) -> Array[Array[Int32]] {
  let n = graph.node_count().to_int()
  let m = graph.edge_count().to_int()
  if n == 0 {
    return []
  }
  let is_bridge = Array::make(m, false)
  for eid in bridges(graph) {
    is_bridge[eid.to_int()] = true
  }
  let visited = Array::make(n, false)
  let comps : Array[Array[Int32]] = []
  for s in 0..<graph.node_count() {
    let si = s.to_int()
    if visited[si] {
      continue
    }
    let comp : Array[Int32] = []
    let queue : Array[Int32] = [s]
    visited[si] = true
    let mut qh = 0
    while qh < queue.length() {
      let u = queue[qh]
      qh += 1
      comp.push(u)
      let nbrs = graph.neighbors(u)
      let incs = graph.incident(u)
      for k = 0; k < nbrs.length(); k = k + 1 {
        let v = nbrs[k]
        let eid = incs[k]
        if !is_bridge[eid.to_int()] && !visited[v.to_int()] {
          visited[v.to_int()] = true
          queue.push(v)
        }
      }
    }
    comp.sort()
    comps.push(comp)
  }
  comps
}

///|
/// Block-cut tree of an undirected graph, connecting each vertex-biconnected
/// block (nodes `0 ..< block_count`) to its articulation points (and
/// remaining non-cut vertices if needed, indexed in `cut_node_of`).
pub(all) struct BlockCutTree {
  tree : @moongraph.Graph[Int32, Unit]
  blocks : Array[Array[Int32]]
  articulations : Array[Int32]
  block_of_node : Array[Int32]
}

///|
/// Build the block-cut tree from the vertex-biconnected components and
/// articulation points of `graph`.
pub fn[G : @moongraph.Topology] block_cut_tree(graph : G) -> BlockCutTree {
  let n = graph.node_count().to_int()
  let blocks = biconnected_component_nodes(graph)
  let cuts = articulation_points(graph)
  let is_cut = Array::make(n, -1)
  let b_count = blocks.length()
  let tree : @moongraph.Graph[Int32, Unit] = @moongraph.Graph::with_capacity(
    nodes=b_count + cuts.length(),
    directed=false,
  )
  for b = 0; b < b_count; b = b + 1 {
    let _ = tree.add_node(b)
  }
  for idx = 0; idx < cuts.length(); idx = idx + 1 {
    let c = cuts[idx]
    let tid = tree.add_node(c)
    is_cut[c.to_int()] = tid.to_int()
  }
  let block_of_node : Array[Int32] = Array::make(n, -1)
  for b = 0; b < b_count; b = b + 1 {
    for u in blocks[b] {
      let ui = u.to_int()
      if is_cut[ui] >= 0 {
        let _ = tree.add_edge(b, is_cut[ui], ())
      } else {
        block_of_node[ui] = b
      }
    }
  }
  for idx = 0; idx < cuts.length(); idx = idx + 1 {
    let c = cuts[idx]
    block_of_node[c.to_int()] = b_count + idx
  }
  { tree, blocks, articulations: cuts, block_of_node, }
}
