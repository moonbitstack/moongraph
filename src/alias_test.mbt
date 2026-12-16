// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "Graph bracket indexing reads and writes node data" {
  let g : @moongraph.Graph[String, Int32] = @moongraph.Graph::new(directed=true)
  let a = g.add_node("n0")
  let b = g.add_node("n1")
  assert_eq(g[a], "n0")
  g[b] = "updated"
  assert_eq(g[b], "updated")
}
