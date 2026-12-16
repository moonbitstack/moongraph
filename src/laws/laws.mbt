// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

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
  proof_require: double_edges >= 0,
  proof_ensure: res => res == true,
} {
  double_edges * 2 % 2 == 0
}
