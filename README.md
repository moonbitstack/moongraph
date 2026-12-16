# moongraph

Graphs and graph algorithms for MoonBit: four storage types behind one interface, and twenty-four
packages of algorithms that run on all of them.

<p>
  <a href="https://moonbitstack.github.io/moongraph/">Home</a> ·
  <a href="https://moonbitstack.github.io/moongraph/guide.html">Guide</a> ·
  <a href="https://moonbitstack.github.io/moongraph/api.html">API</a> ·
  <a href="https://mooncakes.io/docs/moonbitstack/moongraph">mooncakes</a>
</p>

```moonbit
let g : @moongraph.Graph[String, Double] = @moongraph.Graph::new(directed=false)
let a = g.add_node("a")
let b = g.add_node("b")
let c = g.add_node("c")
g.add_edge(a, b, 1.0) |> ignore
g.add_edge(b, c, 2.0) |> ignore
g.add_edge(a, c, 5.0) |> ignore
let w = g.weights(fn(cost) { cost })
let paths = @path.dijkstra(g, a, weight=w)
assert_eq(paths.path_to(c), Some([a, b, c]))
assert_eq(paths.distance[c], Some(3.0))
```

## A graph is numbers

A graph is a set of numbered nodes and a set of numbered edges, each carrying a payload of its
own. The numbers are dense and start at zero, so an algorithm can index an array by node instead
of hashing it. Everything else — names, records, keys of any kind — goes in the payload, or
through `Keyed`, which holds the translation and hands the numbers to the algorithms.

| Type | Shape | Parallel edges | Numbers after a deletion | Use it when |
|:--|:--|:--:|:--|:--|
| `Graph[N, E]` | Adjacency list | Yes | Renumbered | The default: build it, change it, run algorithms on it |
| `StableGraph[N, E]` | Adjacency list with holes | Yes | Kept | You hold node numbers across deletions |
| `Csr[N, E]` | Compressed adjacency, both directions | Yes | — | Read-only, built once, walked many times |
| `Matrix[E]` | V x V cells | No | Renumbered | Dense graphs and the passes that look at every pair |

All four implement the same trait, so an algorithm is written once and takes any of them — or a
graph type of your own:

<!-- nocheck -->

```moonbit
pub(open) trait Topology {
  node_count(Self) -> Int
  edge_count(Self) -> Int
  directed(Self) -> Bool
  neighbors(Self, Int) -> ArrayView[Int]   // one entry per edge
  incident(Self, Int) -> ArrayView[Int]    // the edge numbers, in the same order
  endpoints(Self, Int) -> (Int, Int)
}

pub(open) trait Inbound {
  in_neighbors(Self, Int) -> ArrayView[Int]
  in_incident(Self, Int) -> ArrayView[Int]
}
```

`neighbors` and `incident` are parallel views, so a walk that only needs nodes allocates nothing
and a walk that needs weights reads both without a lookup. `Inbound` is the extra ability a handful
of algorithms need — the ones that walk edges backwards, like strong components or the second half
of a bidirectional search.

## Weights are a function

An edge payload can be anything, so a weight is a function from edge number to cost rather than a
field the library reserves. `Graph::weights` turns a function over payloads into one over numbers.
An algorithm that is given no weight treats every edge as costing one.

```moonbit
let by_cost = @path.dijkstra(g, a, weight=w)   // the payload is the cost
let by_hop = @path.dijkstra(g, a)              // every edge costs one
assert_eq(by_cost.distance[c], Some(3.0))
assert_eq(by_hop.distance[c], Some(1.0))
```

Results are arrays indexed by node number, so no lookup can fail: `distance` holds `Double?`, and
`None` means the node was not reached — not infinity, not a large number, so a forgotten case is a
type error rather than a poisoned sum.

## Refusals carry the reason

A graph-level mistake is a value, not an abort. A negative weight reaching Dijkstra, a cycle
reaching a topological order, a graph that is not the shape the function needs: each comes back as
`Refused`, naming the node, the edge, or a witness cycle.

```moonbit
let r : @moongraph.Graph[Unit, Double] = @moongraph.Graph::new()
r.add_node(()) |> ignore
r.add_node(()) |> ignore
r.add_edge(0, 1, -1.0) |> ignore
let outcome = try {
  let _ = @path.dijkstra(r, 0, weight=r.weights(fn(cost) { cost }))
  "answered"
} catch {
  @moongraph.Refused::NegativeWeight(edge~) => "edge " + edge.to_string() + " is negative"
  _ => "answered"
}
assert_eq(outcome, "edge 0 is negative")
```

## Walks that answer one item at a time

The enumerations — every simple cycle, every topological order, every spanning tree, every least
cut, every simple route, every depth-first event — hand back one item per call and hold their place
in between. A caller that wants the first ten pays for ten, which is the only way to use a count
that grows factorially.

<!-- nocheck -->

```moonbit
for cycle in @cycle.simple_cycles(g).take(10) {
  inspect(cycle)
}
```

`Iter` is the only shape these come in, so `collect()` is the way to ask for the whole list when
the graph is small enough for that to be the point.

## Packages

The root package holds the types, the two traits and the records results take. Every algorithm
lives in the package for its family, so a program that imports one pays for one.

| Package | What it answers |
|:--|:--|
| `moongraph` | `Graph`, `StableGraph`, `Csr`, `Matrix`, `Keyed`, the traits, the result records |
| `moongraph/traverse` | breadth-first, depth-first, and iterative deepening (`iddfs`) walks, their trees, layers and events |
| `moongraph/path` | Dijkstra, Bellman-Ford, Johnson, Floyd-Warshall, A\*, IDA\*, UCS, 0-1 BFS, bidirectional BFS, k shortest, widest, simple routes, contraction hierarchies |
| `moongraph/grid` | board pathfinding: breadth first, Dijkstra, A\*, bidirectional A\*, Wavefront, LPA\*, ARA\*, LRTA\*, RTAA\*, AD\*, JPS, Theta\*, and D\* Lite |
| `moongraph/component` | components, strong components in topological order, condensation, vertex/edge biconnected pieces, block-cut tree, bridges, cuts |
| `moongraph/dsu` | the disjoint-set forest: union, find, and the pieces a graph falls into |
| `moongraph/sat` | two-variable clauses, and the assignment when one exists |
| `moongraph/dag` | topological orders (Kahn and DFS), generations, DAG DP, closures, longest path, Lengauer-Tarjan dominator tree, minimum path cover |
| `moongraph/cycle` | cycles and cycle bases, girth, Euler walks (Hierholzer and Fleury), Hamiltonian path/cycle, the postman's route |
| `moongraph/tree` | spanning trees (and second-best/bottleneck MST), branchings, Steiner tree, diameter, centres, Prüfer codes, offline LCA, HLD, tree diff, virtual tree, centroid/edge decomposition, DSU on tree, Euler tour, AHU isomorphism |
| `moongraph/flow` | maximum flow (Dinitz, Push-Relabel, Edmonds-Karp, Ford-Fulkerson, ISAP, HLPP, Boykov-Kolmogorov), minimum cut, lower/upper bounded flow, max-weight closure, cost flow, connectivity |
| `moongraph/matching` | matchings (Hopcroft-Karp, Kuhn-Munkres, Blossom), assignments, covers, bipartite independent set, Gale-Shapley stable marriage |
| `moongraph/color` | greedy and saturation colourings, edge colouring, chromatic number |
| `moongraph/clique` | maximal cliques, independent sets, chordality |
| `moongraph/centrality` | degree, closeness, betweenness, eigenvector, PageRank, hubs and authorities |
| `moongraph/community` | Louvain, Leiden, label propagation, edge-betweenness splitting |
| `moongraph/metric` | density, distance, clustering, similarity, assortativity, accessibility, the Weisfeiler-Lehman fingerprint |
| `moongraph/struct` | what kind of graph this is — tree, bipartite, planar, regular — and the cores and trusses that say how tightly it is knit |
| `moongraph/iso` | isomorphism, and the mapping when there is one |
| `moongraph/op` | unions, products, complements, subgraphs, line graphs, contraction, and the algebraic operators: `nmap`, `emap`, `gmap`, `remove_vertex`, `remove_edge`, `connect`, `closure` |
| `moongraph/approx` | tours, covers, dominating sets, spanners, treewidth bounds |
| `moongraph/gen` | the named graphs, and the random families worth having by seed |
| `moongraph/io` | edge lists, adjacency lists, GML, graph6, sparse6, Pajek, GraphSON |
| `moongraph/incremental` | a flow network you keep: capacity changes, and re-answering from where the last answer ended |
| `moongraph/io/graphml` | GraphML, on top of an XML parser |

Two things are deliberately absent. Hypergraphs are not modelled: a hyperedge is a set, and every
question here is stated over a pair of nodes, so none of these algorithms carries over unchanged —
a caller holding hyperedges builds the graph its members justify and hands that to a package.
Geometric constructions — Delaunay triangulation, Voronoi cells — need the plane rather than the
graph, and stay with the geometry that produces them; `path.voronoi` here is the graph reading,
which is the nearest of a set of nodes by distance along edges.

## A degree sequence is a graph

Some questions are about the counts alone, not the graph you drew. `is_graphical` says whether a
list of degrees can be the degrees of a simple graph; `is_digraphical` says whether a list of
in/out-degree pairs can be the degrees of a directed graph; `is_multigraphical` relaxes both to
allow repeated edges. The directed case runs the Gale-Ryser criterion: a pair is digraphical
exactly when some `0`-`1` matrix has the out-degrees as its row sums and the in-degrees as its
column sums.

```moonbit
assert_eq(@struct.is_digraphical([(0, 1), (0, 1)]), false)
assert_eq(@struct.is_digraphical([(1, 1), (1, 1), (1, 1)]), true)
assert_eq(@struct.gale_ryser([3, 0], [3, 0]), false)
```

`gale_ryser` is the criterion itself, over two non-increasing sequences, so a caller that has its
own row and column sums can reach it without wrapping them in pairs.

## Reading and writing

Six text formats in `io`, and GraphML in `io/graphml` so the XML dependency stays behind one
package. Every reader refuses a broken document with the byte offset, the line and the column.

```moonbit
let text = @io.edge_list(g)
let back = @io.parse_edges(text)   // Graph[Unit, Double]; the third column is the weight
assert_eq(back.node_count(), 3)
assert_eq(back.edge_count(), 3)
```

| Format | Writes | Reads | Notes |
|:--|:--:|:--:|:--|
| Edge list | yes | yes | two or three columns, `#` for comments |
| Adjacency list | yes | yes | one line per node |
| GML | yes | yes | nested `key value` lists |
| graph6 | yes | yes | one bit per possible edge |
| sparse6 | yes | yes | only the edges that are there, with a repeat flag |
| Pajek | yes | yes | counts nodes from one |
| GraphML | yes | yes | node labels and edge weights as data |

The two bit formats are the graph itself rather than a list of it, so the text is the answer:
`graph6` writes one bit per possible edge, `sparse6` one pair of node numbers per edge that is
there. Both open with the node count, which takes one byte up to 62 nodes, four up to 258047 and
eight above that, and both fill the last byte so a reader stops at the end of the edges instead of
inventing one.

## Semiring path algebra

`path.closure` and `path.single_source_semiring` parameterise all-pairs and
single-source path problems over any `@alg.Semiring` (such as min-plus
shortest paths, widest-capacity bottlenecks, or boolean reachability):

```moonbit
#derive(Eq, Debug)
priv enum MinPlus {
  Inf
  Fin(Int32)
}

impl @alg.Semiring for MinPlus with fn zero() {
  Inf
}

impl @alg.Semiring for MinPlus with fn one() {
  Fin(0)
}

impl @alg.Semiring for MinPlus with fn sr_add(self, other) {
  match (self, other) {
    (Inf, x) | (x, Inf) => x
    (Fin(a), Fin(b)) => Fin(if a < b { a } else { b })
  }
}

impl @alg.Semiring for MinPlus with fn sr_mul(self, other) {
  match (self, other) {
    (Inf, _) | (_, Inf) => Inf
    (Fin(a), Fin(b)) => Fin(a + b)
  }
}
```

```moonbit
let sg : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=true)
for _i = 0; _i < 3; _i = _i + 1 {
  let _ = sg.add_node(())
}
let se0 = sg.add_edge(0, 1, ())
let se1 = sg.add_edge(1, 2, ())
let sw = fn(e : Int32) -> MinPlus {
  if e == se0 { Fin(2) } else if e == se1 { Fin(3) } else { Inf }
}
let mat = @path.closure(sg, sw)
let ss = @path.single_source_semiring(sg, 0, sw)
assert_eq(mat[0][2], Fin(5))
assert_eq(ss[2], Fin(5))
```

See [`src/examples/semiring`](src/examples/semiring/main.mbt) for a runnable
example.

## Consistency

The answers here are checked against independent implementations rather than against
themselves. `scripts/gen_vectors.py` builds the seven graphs the families share, asks NetworkX
3.7 for 375 answers on them and on the shapes a single family needs — eighteen boards, seven
flow networks, four networks with a price per unit, nine shapes read three ways — and writes the
pairs into `src/internal/vectors.mbt`, which the test suite replays on every build and on all
four backends.
The generator also carries its own writer for the two bit formats, written from the format's
description, and refuses to emit a sparse6 text unless that reading and the reference's agree.

Two families have a reference of their own, because the question is not a graph library's:
`scripts/gen_vectors_sat.py` puts fifteen two-variable instances to a general CDCL solver
(`python-sat` 1.8.dev24) and records whether a model exists and which variables every model
agrees on, and `scripts/gen_vectors_dsu.py` replays twelve merge sequences through a reference
union-find that relabels the whole piece on each merge, cross-checking every partition against
NetworkX's connected components. Together the corpus is 402 answers.

A second implementation is asked the same questions in CI: `scripts/compare_references.py` puts
rustworkx 0.18.1 beside NetworkX 3.7 on the same shapes and compares 104 answers across paths,
connectivity, metrics, matching and boards. Where the two agree, the vector is a fact two mature
implementations hold. Where they part company, a reading had to be chosen, and the readings are
recorded here rather than left to be found.

The vectors cover the routes and their costs, the spanning weights, the component counts, the
similarity scores, the chromatic numbers, the cliques, the community blocks, the shortest cycles
with the Eulerian answer, the transitive reductions, the isomorphisms, the degree-sequence tests,
the sizes of the graph operations, the generators, the file formats, the graph statistics, the
Weisfeiler-Lehman fingerprints byte for byte, the cheapest route across a board, the flow a kept
network carries as its capacities grow, the price of every unit that network can send, the pieces
a merge sequence leaves, the assignment a clause set admits, and the three readings of a
triangle on the same shapes.

Where this library and the references read a question differently, the difference is listed here
rather than left to be found:

- **The girth of a directed graph.** The reference refuses one. The reading here is the shortest
  closed walk that follows the arcs, and the vector for it is the reference's own `simple_cycles`
  answer, so the two agree arc for arc.
- **A graph with parallel edges.** The reference refuses both the girth and the fingerprint on
  one. Here two parallel edges are a cycle of two, and a repeated edge is one neighbour when a
  fingerprint round collects labels, which is what the same graph without the repeat would give.
- **The filler of a sparse6 text.** The format's description asks for a zero bit before the run of
  ones when the node below the last one carries an edge; the reference implementation asks for it
  whenever the last node carries none. Both texts decode to the same graph. This library follows
  the reference, so a text written here is byte for byte the text written there.
- **The transitivity of a directed graph.** The references do not agree with each other, so
  there is no single answer to follow: on the four-node diamond of the vectors NetworkX answers
  0.5 and rustworkx 0.375, and a directed ring is 0 there and 0.5 there. Rather than pick one,
  the reading is a parameter. `neighborhood=Undirected` is the arcs dropped, which is NetworkX's
  number for the graph without its directions; `neighborhood=Transitive` is NetworkX's reading
  of the directed graph, over ordered pairs of successors; and the default, `Outward`, is the
  third reading — the nodes the arcs leave, a corner closed when either direction joins the two
  — which answers 1.0 and 0 on those two shapes. On an undirected graph all three agree. The
  default is the cheapest of the three, because it needs nothing but the arcs leaving a node;
  `clustering`, `average_clustering` and `triangles` take the same parameter, and the two
  small-world coefficients use the default.
- **The source of a single-source answer.** rustworkx leaves the source out of the mapping its
  shortest-path functions return, and NetworkX includes it at zero. The vectors and the class here
  always hold every node, with `None` for one that cannot be reached.

## Installing

```sh
moon add moonbitstack/moongraph
```

All four backends — `wasm`, `wasm-gc`, `js` and `native` — with no native code of its own, so
nothing about the library is platform-specific.

## Conformance

All passes: formal graph invariants (`moon prove src/laws`), NetworkX/rustworkx differential reference comparison (`scripts/compare_references.py`), and 4-target `--deny-warn` test suite (`moon test --target all`).

## Licence

Apache-2.0.
