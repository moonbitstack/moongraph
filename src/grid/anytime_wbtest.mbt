///|
test "astar_bi, wavefront, ara_star, lrta_star, rtaa_star, lpa_star, ad_star" {
  let g = Grid::new(6, 6)
  g.block(2, 0)
  g.block(2, 1)
  g.block(2, 2)
  g.block(2, 3)
  let s = g.node(0, 0)
  let t = g.node(5, 0)
  let oracle = g.a_star(s, t).unwrap()
  let oracle_cost = g.path_cost(oracle)

  let bi = g.astar_bi(s, t).unwrap()
  assert_true((g.path_cost(bi) - oracle_cost).abs() < 1.0e-9)

  let wf = g.wavefront(s, t).unwrap()
  assert_eq(wf[0], s)
  assert_eq(wf[wf.length() - 1], t)

  let ara = g.ara_star(s, t, epsilon=1.5).unwrap()
  assert_true(g.path_cost(ara) <= 1.5 * oracle_cost + 1.0e-9)

  let lrta = g.lrta_star(s, t).unwrap()
  assert_eq(lrta[0], s)
  assert_eq(lrta[lrta.length() - 1], t)

  let rtaa = g.rtaa_star(s, t, expansions=16).unwrap()
  assert_eq(rtaa[0], s)
  assert_eq(rtaa[rtaa.length() - 1], t)

  let lpa = g.lpa_star(s, t)
  assert_eq(lpa.path().unwrap().length(), oracle.length())
  let replanned = lpa.replan([g.node(2, 4)]).unwrap()
  assert_true(g.path_cost(replanned) >= oracle_cost)

  let ad = g.ad_star(s, t, epsilon=1.2)
  let ad_p = ad.replan([], epsilon=1.0).unwrap()
  assert_true((g.path_cost(ad_p) - g.path_cost(replanned)).abs() < 1.0e-9)
}
