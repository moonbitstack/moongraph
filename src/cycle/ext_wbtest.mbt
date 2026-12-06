///|
test "eulerian_path_fleury, hamiltonian_path, and hamiltonian_cycle" {
  let e_graph : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
    [(0, 1), (1, 2), (2, 0), (0, 3)],
    node=(),
    edge=(),
    directed=false,
  )
  let ep = eulerian_path_fleury(e_graph).unwrap()
  assert_eq(ep.length(), 5)
  assert_eq(ep[0], 0)
  assert_eq(ep[4], 3)

  let k4 : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
    [(0, 1), (0, 2), (0, 3), (1, 2), (1, 3), (2, 3)],
    node=(),
    edge=(),
    directed=false,
  )
  let hp = hamiltonian_path(k4).unwrap()
  assert_eq(hp.length(), 4)
  let hc = hamiltonian_cycle(k4).unwrap()
  assert_eq(hc.length(), 5)
  assert_eq(hc[0], hc[4])

  let star : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
    [(0, 1), (0, 2), (0, 3)],
    node=(),
    edge=(),
    directed=false,
  )
  assert_true(hamiltonian_cycle(star) is None)
}
