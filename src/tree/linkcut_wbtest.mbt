///|
test "LinkCutTree supports link, cut, evert, lca, and path aggregation" {
  let lct = LinkCutTree::new(6, 0, fn(a, b) { a + b })
  for i in 0..<6 {
    lct.set(i, i + 1)
  }
  assert_true(lct.link(0, 1))
  assert_true(lct.link(1, 2))
  assert_true(lct.link(2, 3))
  assert_true(lct.link(1, 4))
  assert_true(!lct.link(0, 4)) // already connected
  assert_true(lct.connected(0, 4))
  assert_true(!lct.connected(0, 5))
  assert_eq(lct.path_aggregate(0, 3), Some(1 + 2 + 3 + 4))
  assert_eq(lct.path_aggregate(4, 3), Some(5 + 2 + 3 + 4))
  lct.evert(0)
  assert_eq(lct.lca(3, 4), Some(1))
  lct.set(2, 10)
  assert_eq(lct.path_aggregate(0, 3), Some(1 + 2 + 10 + 4))
  assert_true(lct.cut(1, 2))
  assert_true(!lct.connected(0, 3))
  assert_eq(lct.path_aggregate(0, 3), None)
  assert_true(lct.link(4, 5))
  assert_true(lct.link(5, 3))
  assert_eq(lct.path_aggregate(0, 3), Some(1 + 2 + 5 + 6 + 4))
}
