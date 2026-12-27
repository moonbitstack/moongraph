///|
test "approx_betweenness matches exact when sampling all nodes" {
  let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=false)
  for _ in 0..<5 {
    g.add_node(()) |> ignore
  }
  g.add_edge(0, 1, ()) |> ignore
  g.add_edge(1, 2, ()) |> ignore
  g.add_edge(2, 3, ()) |> ignore
  g.add_edge(3, 4, ()) |> ignore
  let exact = betweenness_centrality(g).score
  let rng = @moonrand.seeded(b"approx-betweenness")
  let approx = approx_betweenness(g, samples=5, rng~).score
  for i = 0; i < 5; i = i + 1 {
    let diff = exact[i] - approx[i]
    assert_true(diff < 1.0e-9 && diff > -1.0e-9)
  }
}

///|
test "acl_local_cluster extracts planted clique community" {
  let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=false)
  for _ in 0..<8 {
    g.add_node(()) |> ignore
  }
  // Two K4 cliques joined by one bridge (3, 4)
  for i = 0; i < 4; i = i + 1 {
    for j = i + 1; j < 4; j = j + 1 {
      g.add_edge(i, j, ()) |> ignore
      g.add_edge(i + 4, j + 4, ()) |> ignore
    }
  }
  g.add_edge(3, 4, ()) |> ignore
  let (cluster, phi) = acl_local_cluster(g, seed_node=0, alpha=0.15, eps=1.0e-4)
  assert_eq(cluster, [0, 1, 2, 3])
  assert_true(phi < 0.2)
}

///|
test "pagerank honors personalization restart distribution" {
  let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=false)
  for _ in 0..<4 {
    g.add_node(()) |> ignore
  }
  g.add_edge(0, 1, ()) |> ignore
  g.add_edge(1, 2, ()) |> ignore
  g.add_edge(2, 3, ()) |> ignore
  let pr = pagerank(g, personalization=[1.0, 0.0, 0.0, 0.0]).score
  assert_true(pr[0] > pr[3])
}
