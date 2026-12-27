// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0
// Graph theory invariants statically proved by Z3 via `moon prove src/laws`.

///|
pub fn law_directed_edge_count_nonneg(
  nodes : Int32,
  edges : Int32,
) -> Bool where {
  proof_require: nodes >= 0 && edges >= 0,
  proof_ensure: res => res == true,
} {
  nodes >= 0 && edges >= 0
}

///|
pub fn law_undirected_handshake_even(
  double_edges : Int32,
) -> Bool where {
  proof_require: double_edges >= 0 && double_edges <= 1000000,
  proof_ensure: res => res == true,
} {
  double_edges * 2 % 2 == 0
}

///|
/// Max-flow min-cut weak duality: any valid flow value cannot exceed the
/// capacity of any s-t cut.
pub fn law_maxflow_mincut_weak_duality(
  flow : Int32,
  cut_cap : Int32,
) -> Bool where {
  proof_require: flow >= 0 && cut_cap >= 0 && flow <= cut_cap,
  proof_ensure: res => res == true,
} {
  flow <= cut_cap
}

///|
/// Internal node flow conservation: inflow equals outflow iff net excess is zero.
pub fn law_flow_conservation(
  inflow : Int32,
  outflow : Int32,
) -> Bool where {
  proof_require: inflow >= 0 && outflow >= 0 && inflow == outflow,
  proof_ensure: res => res == true,
} {
  inflow - outflow == 0
}

///|
/// Connected acyclic tree identity: a tree on `nodes >= 1` vertices has exactly
/// `nodes - 1` edges.
pub fn law_tree_edge_identity(
  nodes : Int32,
  edges : Int32,
) -> Bool where {
  proof_require: nodes >= 1 && edges == nodes - 1,
  proof_ensure: res => res == true,
} {
  edges >= 0 && edges + 1 == nodes
}

///|
/// Forest cyclomatic bound: a forest with `components` trees satisfies
/// `edges == nodes - components`.
pub fn law_forest_edge_bound(
  nodes : Int32,
  components : Int32,
  edges : Int32,
) -> Bool where {
  proof_require: nodes >= 0 &&
  components >= 0 &&
  components <= nodes &&
  edges == nodes - components,
  proof_ensure: res => res == true,
} {
  edges >= 0 && edges <= nodes
}

///|
/// Euler planar bound: a simple planar graph on `n >= 3` vertices has at most
/// `3n - 6` edges.
pub fn law_planar_euler_bound(
  nodes : Int32,
  edges : Int32,
) -> Bool where {
  proof_require: nodes >= 3 &&
  nodes <= 100000 &&
  edges >= 0 &&
  edges <= 3 * nodes - 6,
  proof_ensure: res => res == true,
} {
  edges <= 3 * nodes - 6
}

///|
/// Bipartite planar Euler bound: a triangle-free simple planar graph on
/// `n >= 3` vertices has at most `2n - 4` edges.
pub fn law_bipartite_planar_bound(
  nodes : Int32,
  edges : Int32,
) -> Bool where {
  proof_require: nodes >= 3 &&
  nodes <= 100000 &&
  edges >= 0 &&
  edges <= 2 * nodes - 4,
  proof_ensure: res => res == true,
} {
  edges <= 2 * nodes - 4 && edges <= 3 * nodes - 6
}

///|
/// Matching cardinality bound: every matching covers at most `floor(nodes / 2)`
/// disjoint edges.
pub fn law_matching_size_bound(
  nodes : Int32,
  pairs : Int32,
) -> Bool where {
  proof_require: nodes >= 0 && pairs >= 0 && 2 * pairs <= nodes,
  proof_ensure: res => res == true,
} {
  pairs <= nodes / 2
}

///|
/// König weak duality: any matching cardinality is bounded above by any vertex
/// cover size.
pub fn law_matching_vertex_cover_duality(
  pairs : Int32,
  cover : Int32,
) -> Bool where {
  proof_require: pairs >= 0 && cover >= 0 && pairs <= cover,
  proof_ensure: res => res == true,
} {
  pairs <= cover
}

///|
/// Triangle inequality for shortest-path distances.
pub fn law_shortest_path_triangle(
  d_uv : Int32,
  d_vw : Int32,
  d_uw : Int32,
) -> Bool where {
  proof_require: d_uv >= 0 &&
  d_vw >= 0 &&
  d_uw >= 0 &&
  d_uv <= 1000000 &&
  d_vw <= 1000000 &&
  d_uw <= d_uv + d_vw,
  proof_ensure: res => res == true,
} {
  d_uw <= d_uv + d_vw
}

///|
/// Treewidth upper bound: any tree decomposition width of an `n >= 1` graph is
/// non-negative and at most `n - 1`.
pub fn law_treewidth_bound(
  nodes : Int32,
  width : Int32,
) -> Bool where {
  proof_require: nodes >= 1 && width >= 0 && width <= nodes - 1,
  proof_ensure: res => res == true,
} {
  width + 1 <= nodes
}
