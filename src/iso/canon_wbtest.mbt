///|
test "canonical_certificate is relabeling-invariant and beats 1-WL" {
  // Two non-isomorphic 2-regular 6-vertex graphs: C6 vs 2*K3 (1-WL collides!)
  let c6 : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=false)
  let two_k3 : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(
    directed=false,
  )
  let c6_perm : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(
    directed=false,
  )
  let perm = [3, 0, 5, 2, 1, 4]
  for _ in 0..<6 {
    c6.add_node(()) |> ignore
    two_k3.add_node(()) |> ignore
    c6_perm.add_node(()) |> ignore
  }
  for i in 0..<6 {
    let j = (i + 1) % 6
    c6.add_edge(i, j, ()) |> ignore
    c6_perm.add_edge(perm[i], perm[j], ()) |> ignore
  }
  two_k3.add_edge(0, 1, ()) |> ignore
  two_k3.add_edge(1, 2, ()) |> ignore
  two_k3.add_edge(2, 0, ()) |> ignore
  two_k3.add_edge(3, 4, ()) |> ignore
  two_k3.add_edge(4, 5, ()) |> ignore
  two_k3.add_edge(5, 3, ()) |> ignore
  let cert_c6 = canonical_certificate(c6)
  let cert_p = canonical_certificate(c6_perm)
  let cert_2k3 = canonical_certificate(two_k3)
  assert_eq(cert_c6.signature, cert_p.signature)
  assert_true(cert_c6.signature != cert_2k3.signature)
  let gens = automorphism_generators(c6, limit=8)
  assert_true(gens.length() > 0)
}
