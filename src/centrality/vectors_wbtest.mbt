///|
test "betweenness agrees with the reference" {
  for case in @tests.centrality_cases() {
    let graph = @tests.vector_graph(case.graph)
    let scores = betweenness_centrality(graph)
    for node in 0..<case.graph.nodes {
      if !@tests.close(scores.score[node], case.betweenness[node]) {
        fail(case.graph.name + ": node " + node.to_string() + " differs")
      }
    }
  }
}
