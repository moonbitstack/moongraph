// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "graph theory laws hold on witnesses" {
  assert_true(@laws.law_directed_edge_count_nonneg(4, 6))
  assert_true(@laws.law_undirected_handshake_even(5))
  assert_true(@laws.law_maxflow_mincut_weak_duality(7, 10))
  assert_true(@laws.law_flow_conservation(12, 12))
  assert_true(@laws.law_tree_edge_identity(6, 5))
  assert_true(@laws.law_forest_edge_bound(8, 3, 5))
  assert_true(@laws.law_planar_euler_bound(5, 9))
  assert_true(@laws.law_bipartite_planar_bound(6, 8))
  assert_true(@laws.law_matching_size_bound(7, 3))
  assert_true(@laws.law_matching_vertex_cover_duality(3, 4))
  assert_true(@laws.law_shortest_path_triangle(3, 4, 5))
  assert_true(@laws.law_treewidth_bound(6, 2))
}
