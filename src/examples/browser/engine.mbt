// The demo page's engine.
//
// Everything the page draws comes from here: the graph, its layout, and the numbers the chosen
// algorithm produced. The page itself only places what this returns, so a mistake in the demo is
// a mistake in the library and shows up as one.

///|
/// One graph the page offers, with its layout already worked out.
///
/// The layout is part of the answer rather than the page's business: a ring graph is drawn as a
/// ring because a ring is what it is, and a grid keeps its rows.
fn build(
  name : String,
) -> (@moongraph.Graph[Int32, Double], Array[(Double, Double)]) {
  let rng = @moonrand.seeded(b"moongraph-demo")
  match name {
    "grid" => {
      let graph = @gen.grid(4, 5)
      let positions : Array[(Double, Double)] = []
      for row in 0..<4 {
        for column in 0..<5 {
          positions.push(
            (column.to_double() * 90.0 + 120.0, row.to_double() * 90.0 + 90.0),
          )
        }
      }
      (weighted(graph, rng), positions)
    }
    "tree" => {
      let graph = @gen.random_tree(13, rng~)
      (weighted(graph, rng), circle(13, 300.0, 300.0, 210.0))
    }
    "petersen" => {
      let graph = @gen.petersen()
      (weighted(graph, rng), petersen_positions())
    }
    "circles" => {
      let graph : @moongraph.Graph[Int32, Double] = @moongraph.Graph::new(
        directed=false,
      )
      for node in 0..<14 {
        graph.add_node(node) |> ignore
      }
      // Two rings joined by a single bridge, which is the shape that shows what a component
      // walk and a betweenness score are for.
      for node in 0..<6 {
        graph.add_edge(node, (node + 1) % 6, 1.0) |> ignore
      }
      for node in 7..<13 {
        graph.add_edge(node, 7 + (node - 6) % 6, 1.0) |> ignore
      }
      graph.add_edge(0, 7, 1.0) |> ignore
      (graph, circle(14, 300.0, 300.0, 210.0))
    }
    "dag" => {
      // A five-node directed acyclic graph: the shape a topological order is for.
      let graph : @moongraph.Graph[Int32, Double] = @moongraph.Graph::new(
        directed=true,
      )
      for node in 0..<5 {
        graph.add_node(node) |> ignore
      }
      for (a, b) in [(0, 2), (0, 1), (1, 3), (2, 3), (3, 4)] {
        graph.add_edge(a, b, 1.0) |> ignore
      }
      (
        graph,
        [
          (110.0, 140.0),
          (300.0, 110.0),
          (490.0, 140.0),
          (300.0, 300.0),
          (300.0, 470.0),
        ],
      )
    }
    _ => {
      let graph = @gen.cycle(10)
      (weighted(graph, rng), circle(10, 300.0, 300.0, 210.0))
    }
  }
}

///|
/// Gives every edge a small whole-number weight, so the page can show a cost without printing a
/// long fraction.
fn weighted(
  graph : @moongraph.Graph[Int32, Unit],
  rng : &@contract.Rng,
) -> @moongraph.Graph[Int32, Double] {
  let out : @moongraph.Graph[Int32, Double] = @moongraph.Graph::new(
    directed=false,
  )
  for node in 0..<graph.node_count() {
    out.add_node(node) |> ignore
  }
  for edge in 0..<graph.edge_count() {
    let (a, b) = graph.endpoints(edge)
    let cost = 1.0 + @moonrand.randint(rng, 0, 5).to_double()
    out.add_edge(a, b, cost) |> ignore
  }
  out
}

///|
fn circle(
  count : Int32,
  cx : Double,
  cy : Double,
  radius : Double,
) -> Array[(Double, Double)] {
  let out : Array[(Double, Double)] = []
  for node in 0..<count {
    let angle = 6.283185307179586 * node.to_double() / count.to_double()
    out.push((cx + radius * cosine(angle), cy + radius * sine(angle)))
  }
  out
}

///|
fn petersen_positions() -> Array[(Double, Double)] {
  let outer = circle(5, 300.0, 300.0, 210.0)
  let inner = circle(5, 300.0, 300.0, 100.0)
  let out : Array[(Double, Double)] = []
  for i in 0..<5 {
    out.push(outer[i])
  }
  for i in 0..<5 {
    out.push(inner[i])
  }
  out
}

///|
/// Sine, by the series around zero after the argument is folded into a quarter turn.
fn sine(x : Double) -> Double {
  let mut angle = x
  while angle > 3.141592653589793 {
    angle = angle - 6.283185307179586
  }
  while angle < -3.141592653589793 {
    angle = angle + 6.283185307179586
  }
  let squared = angle * angle
  let mut term = angle
  let mut total = angle
  for n in 1..<12 {
    term = term * -squared / ((2 * n).to_double() * (2 * n + 1).to_double())
    total = total + term
  }
  total
}

///|
fn cosine(x : Double) -> Double {
  sine(x + 1.5707963267948966)
}

///|
/// The engine is loaded for its exported functions; it has nothing to run on its own.

///|
/// The names the page offers, as a JSON array.
#export_name("graphs")
pub fn graphs() -> String {
  "[\"grid\",\"tree\",\"petersen\",\"circles\",\"dag\"]"
}

///|
/// Runs one algorithm on one graph and answers everything the page needs to draw it: the nodes
/// with their place and their number, the edges with the ones the algorithm chose, and a line of
/// text that says what was computed.
#export_name("run")
pub fn run(
  graph_name : String,
  algorithm : String,
  source : Int32,
  text : String,
) -> String {
  let (graph, positions) = if graph_name == "custom" {
    build_custom(text)
  } else {
    build(graph_name)
  }
  let n = graph.node_count()
  let values : Array[String] = Array::make(n, "\"\"")
  let chosen : Array[Bool] = Array::make(graph.edge_count(), false)
  let mut note = ""
  match algorithm {
    "bfs" => {
      let start = clamp(source, n)
      let paths = @traverse.bfs_tree(graph, start)
      for node in 0..<n {
        values[node] = match paths.distance[node] {
          Some(d) => "\"" + d.to_int().to_string() + "\""
          None => "\"—\""
        }
      }
      note = "Hops from node " + start.to_string() + ", breadth first."
    }
    "dijkstra" => {
      let start = clamp(source, n)
      let paths = @path.dijkstra(
        graph,
        start,
        weight=graph.weights(fn(cost) { cost }),
      ) catch {
        _ =>
          @moongraph.Paths::{
            distance: Array::make(n, (None : Double?)),
            previous: Array::make(n, (None : Int32?)),
          }
      }
      for node in 0..<n {
        values[node] = match paths.distance[node] {
          Some(d) => "\"" + d.to_string() + "\""
          None => "\"—\""
        }
      }
      // The tree of cheapest routes: an edge is drawn when it is the parent edge of a node.
      for node in 0..<n {
        match paths.previous[node] {
          Some(parent) =>
            match graph.find_edge(parent, node) {
              Some(edge) => chosen[edge] = true
              None => ()
            }
          None => ()
        }
      }
      note = "Cost of the cheapest route from node " + start.to_string() + "."
    }
    "mst" => {
      let tree = @tree.minimum_spanning(
        graph,
        weight=graph.weights(fn(cost) { cost }),
      ) catch {
        _ => @moongraph.Spanning::{ edges: [], weight: 0.0, }
      }
      for edge in tree.edges {
        if edge >= 0 && edge < chosen.length() {
          chosen[edge] = true
        }
      }
      for node in 0..<n {
        values[node] = "\"\""
      }
      note = "The cheapest set of edges that joins every node: " +
        tree.weight.to_string() +
        " in total."
    }
    "coloring" => {
      let colouring = @color.greedy_coloring(graph, order=SmallestLast)
      for node in 0..<n {
        values[node] = "\"" + colouring.color[node].to_string() + "\""
      }
      note = "Colors used: " +
        colouring.count.to_string() +
        ". Neighbours never share one."
    }
    "components" => {
      let parts = @component.components(graph)
      for node in 0..<n {
        values[node] = "\"c" + parts.label[node].to_string() + "\""
      }
      note = "Pieces: " + parts.count.to_string() + "."
    }
    "pagerank" => {
      let scores = @centrality.pagerank(graph)
      for node in 0..<n {
        values[node] = "\"" +
          (scores.score[node] * 1000.0).to_int().to_string() +
          "\""
      }
      note = "Share of a walk's time, in parts per thousand."
    }
    "topo" => {
      let order = @dag.topological_order(graph) catch { _ => [] }
      if order.length() > 0 {
        for place in 0..<n {
          let node = order[place]
          values[node] = "\"" + place.to_string() + "\""
        }
        note = "A topological order, numbered by its place: from " +
          order[0].to_string() +
          " to " +
          order[n - 1].to_string()
      } else {
        note = "Refused: the edges run in a circle, so no order can put every edge first to last."
      }
    }
    "euler" =>
      if @cycle.is_eulerian(graph) {
        for edge in 0..<graph.edge_count() {
          chosen[edge] = true
        }
        note = "Every edge in one trail: " +
          graph.edge_count().to_string() +
          " edges, no edge twice."
      } else {
        note = "Refused: no trail takes every edge exactly once."
      }
    "cycles" => {
      let short = @cycle.girth(graph)
      let ring = a_cycle_of(graph, short)
      for i in 0..<ring.length() {
        match graph.find_edge(ring[i], ring[(i + 1) % ring.length()]) {
          Some(edge) => chosen[edge] = true
          None => ()
        }
      }
      let mut step = 0
      for node in 0..<n {
        if ring.contains(node) {
          values[node] = "\"" + step.to_string() + "\""
          step = step + 1
        } else {
          values[node] = "\"\""
        }
      }
      note = match short {
        Some(length) =>
          "The shortest cycle goes " + length.to_string() + " long."
        None => "No cycle: the edges cannot close a loop."
      }
    }
    _ => {
      for node in 0..<n {
        values[node] = "\"\""
      }
      note = "Nothing chosen."
    }
  }
  let mut out = "{\"nodes\":["
  for node in 0..<n {
    if node > 0 {
      out = out + ","
    }
    let (x, y) = positions[node]
    out = out +
      "{\"i\":" +
      node.to_string() +
      ",\"x\":" +
      x.to_string() +
      ",\"y\":" +
      y.to_string() +
      ",\"v\":" +
      values[node] +
      "}"
  }
  out = out + "],\"edges\":["
  for edge in 0..<graph.edge_count() {
    if edge > 0 {
      out = out + ","
    }
    let (a, b) = graph.endpoints(edge)
    out = out +
      "{\"a\":" +
      a.to_string() +
      ",\"b\":" +
      b.to_string() +
      ",\"w\":" +
      graph.edge_data(edge).to_string() +
      ",\"on\":" +
      (if chosen[edge] { "true" } else { "false" }) +
      "}"
  }
  out = out +
    "],\"directed\":" +
    (if graph.directed() { "true" } else { "false" })
  out + ",\"note\":" + "\"" + note + "\"}"
}

///|
/// Reads the text form of an edge list, "(a, b) (b, c) ...", into a small undirected graph
/// of unit weight, and places its nodes on a circle: the shape the library draws for a graph it
/// was not told the shape of.
fn build_custom(
  text : String,
) -> (@moongraph.Graph[Int32, Double], Array[(Double, Double)]) {
  let graph : @moongraph.Graph[Int32, Double] = @moongraph.Graph::new(
    directed=false,
  )
  let mut count = 0
  let edges : Array[(Int32, Int32)] = []
  // The text is a list of "(a, b)" pairs. The reader walks the characters, keeps the number it
  // is inside, and hands each number to the pair; a ")" closes one edge.
  let mut first : Int32? = None
  let mut second : Int32? = None
  let mut current : Int32? = None
  let chars = text.to_array()
  for char in chars {
    let code = char.to_int()
    if code >= 48 && code <= 57 {
      let value = code - 48
      match current {
        Some(part) => current = Some(part * 10 + value)
        None => current = Some(value)
      }
    } else if code == 44 || code == 41 {
      match current {
        Some(value) => {
          match first {
            Some(_) => second = Some(value)
            None => first = Some(value)
          }
          current = None
        }
        None => ()
      }
      if code == 41 {
        match (first, second) {
          (Some(a), Some(b)) =>
            if a != b && a < 40 && b < 40 {
              let mut same = false
              for (x, y) in edges {
                if x == a && y == b {
                  same = true
                }
              }
              if !same {
                edges.push((a, b))
              }
              count = max3(count, a + 1, b + 1)
            }
          _ => ()
        }
        first = None
        second = None
      }
    } else if code == 40 {
      first = None
      second = None
      current = None
    }
  }
  if count == 0 {
    count = 2
  }
  for node in 0..<count {
    graph.add_node(node) |> ignore
  }
  for (a, b) in edges {
    graph.add_edge(a, b, 1.0) |> ignore
  }
  (graph, circle(count, 300.0, 300.0, 220.0))
}

///|
/// One cycle that goes the shortest way round, so the ring the page draws is the girth.
///
/// Rebuilt by the same breadth-first walk that the girth itself takes: from each start it
/// looks for the edge that closes a cycle of that length, then reads the two search paths
/// back to where they meet. That is polynomial; listing every directed cycle of an
/// undirected graph, which this used to do, is exponential.
fn a_cycle_of(
  graph : @moongraph.Graph[Int32, Double],
  girth : Int32?,
) -> Array[Int32] {
  match girth {
    None => []
    Some(length) => {
      let n = graph.node_count()
      let mut best : Array[Int32] = []
      for start in 0..<n {
        let depth : Array[Int32] = Array::make(n, -1)
        let parent : Array[Int32] = Array::make(n, -1)
        let queue : Array[Int32] = [start]
        depth[start] = 0
        let mut head = 0
        let mut found : Array[Int32] = []
        while head < queue.length() && found.length() == 0 {
          let node = queue[head]
          head = head + 1
          let nbrs = graph.neighbors(node)
          for at in 0..<nbrs.length() {
            let nbr = nbrs[at]
            if depth[nbr] < 0 {
              depth[nbr] = depth[node] + 1
              parent[nbr] = node
              queue.push(nbr)
            } else if parent[node] != nbr &&
              depth[node] + depth[nbr] + 1 == length {
              found = cycle_between(parent, node, nbr)
            }
          }
        }
        if found.length() == length {
          best = found
          break
        }
      }
      best
    }
  }
}

///|
/// The nodes of the cycle closed by the edge between two reached nodes, reading each search
/// path back to where the two meet.
fn cycle_between(parent : Array[Int32], u : Int32, v : Int32) -> Array[Int32] {
  let up : Array[Int32] = []
  let mut cur = u
  while cur >= 0 {
    up.push(cur)
    cur = parent[cur]
  }
  let mut meet = -1
  cur = v
  while cur >= 0 {
    if up.contains(cur) {
      meet = cur
      break
    }
    cur = parent[cur]
  }
  if meet < 0 {
    []
  } else {
    let out : Array[Int32] = []
    let mut a = u
    while a != meet {
      out.push(a)
      a = parent[a]
    }
    out.push(meet)
    let mut b = v
    while b != meet {
      out.push(b)
      b = parent[b]
    }
    out
  }
}

///|
/// The largest of three numbers.
fn max3(a : Int32, b : Int32, c : Int32) -> Int32 {
  if a > b {
    if a > c {
      a
    } else {
      c
    }
  } else if b > c {
    b
  } else {
    c
  }
}

///|
fn clamp(node : Int32, limit : Int32) -> Int32 {
  if node < 0 || node >= limit {
    0
  } else {
    node
  }
}

///|
/// The board bench: one search over a grid the page drew, answered as JSON.
///
/// `walls` is the blocked cells as a comma-separated list of cell numbers, which is what the page
/// hands over when a visitor drags across the board. The route comes back as cell numbers, with
/// its cost and the number of turns it takes, so the page can compare one search against another
/// on the same board.
#export_name("run_grid")
pub fn run_grid(
  algorithm : String,
  width : Int32,
  height : Int32,
  walls : String,
  start : Int32,
  goal : Int32,
) -> String {
  let board = @grid.Grid::new(width, height)
  for cell in parse_cells(walls) {
    if cell >= 0 && cell < width * height {
      board.block(board.x(cell), board.y(cell))
    }
  }
  let route = match algorithm {
    "bfs" => board.bfs(start, goal)
    "dijkstra" => dijkstra_route(board, start, goal)
    "astar" => board.a_star(start, goal)
    "jps" => board.jps(start, goal)
    "theta" => board.theta_star(start, goal)
    "astar_bi" => board.astar_bi(start, goal)
    "wavefront" => board.wavefront(start, goal)
    "ara_star" => board.ara_star(start, goal)
    "lpa_star" => board.lpa_star(start, goal).path()
    "ad_star" => board.ad_star(start, goal).path()
    _ => None
  }
  let mut cost = -1.0
  let mut turns = 0
  let mut cells = 0
  let mut path = "[]"
  match route {
    Some(way) => {
      cells = way.length()
      turns = count_turns(way, width)
      cost = if algorithm == "theta" {
        board.straight_cost(way)
      } else {
        board.path_cost(way)
      }
      let parts : Array[String] = []
      for cell in way {
        parts.push(cell.to_string())
      }
      path = "[" + parts.join(",") + "]"
    }
    None => ()
  }
  let note = if cost < 0.0 {
    "No route: the wall is closed."
  } else {
    let head = algorithm + ": " + cells.to_string() + " cells, "
    let tail = turns.to_string() + " turns, cost " + cost.to_string()
    head + tail
  }
  let head = "{\"path\":" + path + ",\"cost\":" + cost.to_string()
  let middle = ",\"turns\":" +
    turns.to_string() +
    ",\"cells\":" +
    cells.to_string()
  head + middle + ",\"note\":\"" + note + "\"}"
}

///|
/// The cell numbers in a comma-separated list, ignoring anything that is not a digit or a comma.
fn parse_cells(text : String) -> Array[Int32] {
  let out : Array[Int32] = []
  let mut current = 0
  let mut inside = false
  for index in 0..<text.length() {
    let unit = text[index].to_int()
    if unit >= 48 && unit <= 57 {
      current = current * 10 + (unit - 48)
      inside = true
    } else if inside {
      out.push(current)
      current = 0
      inside = false
    }
  }
  if inside {
    out.push(current)
  }
  out
}

///|
/// How many times a route changes direction, counting the runs rather than the cells.
fn count_turns(route : Array[Int32], width : Int32) -> Int32 {
  if route.length() < 3 {
    return 0
  }
  let mut turns = 0
  let mut last_x = 0
  let mut last_y = 0
  let mut known = false
  for at in 1..<route.length() {
    let from = route[at - 1]
    let to = route[at]
    let dx = sign_of(to % width - from % width)
    let dy = sign_of(to / width - from / width)
    if known && (dx != last_x || dy != last_y) {
      turns = turns + 1
    }
    last_x = dx
    last_y = dy
    known = true
  }
  turns
}

///|
/// The sign of a difference: -1, 0, or 1.
fn sign_of(value : Int32) -> Int32 {
  if value > 0 {
    1
  } else if value < 0 {
    -1
  } else {
    0
  }
}

///|
/// A cheapest route read off Dijkstra's distance field: from the goal, step to the neighbour that
/// leaves the least to pay, until the start is reached. The field is the answer; this only spells
/// out a route that attains it.
fn dijkstra_route(
  board : @grid.Grid,
  start : Int32,
  goal : Int32,
) -> Array[Int32]? {
  let distance = board.dijkstra(start)
  if distance[goal] >= 1.0e300 {
    return None
  }
  let backwards : Array[Int32] = [goal]
  let mut node = goal
  while node != start {
    let nbrs = board.neighbors(node)
    let mut next = -1
    let mut best = distance[node]
    for nbr in nbrs {
      if distance[nbr] < best - 1.0e-9 {
        best = distance[nbr]
        next = nbr
      }
    }
    if next < 0 {
      return None
    }
    backwards.push(next)
    node = next
  }
  let route : Array[Int32] = []
  for at in 0..<backwards.length() {
    route.push(backwards[backwards.length() - 1 - at])
  }
  Some(route)
}
