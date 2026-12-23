// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "graph law invariants" {
  assert_true(@laws.law_directed_edge_count_nonneg(0, 0))
  assert_true(@laws.law_directed_edge_count_nonneg(5, 12))
  assert_true(@laws.law_undirected_handshake_even(0))
  assert_true(@laws.law_undirected_handshake_even(7))
}
