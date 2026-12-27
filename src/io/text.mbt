// Reading and writing the text formats.
//
// Every reader reports a refusal with the byte offset, the line and the column, because a
// caller looking at a file wants a place to jump to and a caller reading a stream wants an
// offset.

///|
/// A graph as an edge list: one `from to` pair per line, an optional third column for the
/// weight, and `#` for comments.
///
/// ```mbt check
/// test {
///   let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::from_edges(
///     [(0, 1)],
///     node=(),
///     edge=(),
///     directed=false,
///   )
///   assert_eq(@io.edge_list(g), "0 1\n")
/// }
/// ```
pub fn[G : @moongraph.Topology] edge_list(
  graph : G,
  data~ : Bool = false,
) -> String {
  let mut out = if @moongraph.Topology::directed(graph) {
    "# directed\n"
  } else {
    ""
  }
  for edge in 0..<@moongraph.Topology::edge_count(graph) {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a < 0 || b < 0 {
      continue
    }
    out = out + a.to_string() + " " + b.to_string()
    if data {
      out = out + " 1"
    }
    out = out + "\n"
  }
  out
}

///|
/// The graph an edge list describes.
///
/// A line that does not hold two numbers is refused with the offset it starts at.
pub fn parse_edges(
  text : StringView,
  directed~ : Bool = false,
) -> @moongraph.Graph[Unit, Double] raise @moongraph.Refused {
  let graph : @moongraph.Graph[Unit, Double] = @moongraph.Graph::new(directed~)
  for (offset, line) in lines_of(text) {
    let trimmed = line.trim()
    if trimmed.length() == 0 || trimmed[0] == '#' {
      continue
    }
    let fields = fields_of(trimmed)
    if fields.length() < 2 {
      raise @moongraph.Refused::at_offset(
        text, offset, line, "two node numbers",
      )
    }
    let a = match to_int(fields[0]) {
      Some(value) => value
      None =>
        raise @moongraph.Refused::at_offset(text, offset, fields[0], "a number")
    }
    let b = match to_int(fields[1]) {
      Some(value) => value
      None =>
        raise @moongraph.Refused::at_offset(text, offset, fields[1], "a number")
    }
    let weight = if fields.length() > 2 {
      match to_double(fields[2]) {
        Some(value) => value
        None =>
          raise @moongraph.Refused::at_offset(
            text,
            offset,
            fields[2],
            "a number",
          )
      }
    } else {
      1.0
    }
    while graph.node_count() <= a || graph.node_count() <= b {
      graph.add_node(()) |> ignore
    }
    graph.add_edge(a, b, weight) |> ignore
  }
  graph
}

///|
/// A graph as an adjacency list: one line per node, starting with its number.
pub fn[G : @moongraph.Topology] adjacency_list(graph : G) -> String {
  let n = @moongraph.Topology::node_count(graph)
  let mut out = if @moongraph.Topology::directed(graph) {
    "# directed\n"
  } else {
    ""
  }
  for node in 0..<n {
    out = out + node.to_string()
    for nbr in @moongraph.Topology::neighbors(graph, node) {
      out = out + " " + nbr.to_string()
    }
    out = out + "\n"
  }
  out
}

///|
/// The graph an adjacency list describes.
pub fn parse_adjacency(
  text : StringView,
  directed~ : Bool = false,
) -> @moongraph.Graph[Unit, Unit] raise @moongraph.Refused {
  let graph : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed~)
  for (offset, line) in lines_of(text) {
    let trimmed = line.trim()
    if trimmed.length() == 0 || trimmed[0] == '#' {
      continue
    }
    let fields = fields_of(trimmed)
    let node = match to_int(fields[0]) {
      Some(value) => value
      None =>
        raise @moongraph.Refused::at_offset(text, offset, fields[0], "a number")
    }
    while graph.node_count() <= node {
      graph.add_node(()) |> ignore
    }
    for i in 1..<fields.length() {
      let nbr = match to_int(fields[i]) {
        Some(value) => value
        None =>
          raise @moongraph.Refused::at_offset(
            text,
            offset,
            fields[i],
            "a number",
          )
      }
      while graph.node_count() <= nbr {
        graph.add_node(()) |> ignore
      }
      if directed || node <= nbr {
        graph.add_edge(node, nbr, ()) |> ignore
      }
    }
  }
  graph
}

///|
/// A graph in GML: a nested list of key and value.
pub fn[G : @moongraph.Topology] gml(graph : G) -> String {
  let n = @moongraph.Topology::node_count(graph)
  let mut out = "graph [\n"
  if @moongraph.Topology::directed(graph) {
    out = out + "  directed 1\n"
  }
  for node in 0..<n {
    out = out + "  node [\n    id " + node.to_string() + "\n  ]\n"
  }
  for edge in 0..<@moongraph.Topology::edge_count(graph) {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a < 0 || b < 0 {
      continue
    }
    out = out +
      "  edge [\n    source " +
      a.to_string() +
      "\n    target " +
      b.to_string() +
      "\n  ]\n"
  }
  out + "]\n"
}

///|
/// The graph a GML document describes.
pub fn parse_gml(
  text : StringView,
) -> @moongraph.Graph[Unit, Unit] raise @moongraph.Refused {
  let tokens = gml_tokens(text)
  if tokens.length() == 0 || tokens[0] != "graph" {
    raise @moongraph.Refused::at_offset(
      text, 0, "the start of the document", "graph [",
    )
  }
  // The direction is a property of the whole graph, so it is read before the graph exists.
  let mut directed = false
  for i in 0..<tokens.length() {
    if tokens[i] == "directed" &&
      i + 1 < tokens.length() &&
      tokens[i + 1] == "1" {
      directed = true
    }
  }
  let graph : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed~)
  let mut inside_node = false
  let mut inside_edge = false
  let mut source = -1
  let mut at = 0
  while at < tokens.length() {
    let token = tokens[at]
    if token == "node" {
      inside_node = true
      at = at + 1
    } else if token == "edge" {
      inside_edge = true
      at = at + 1
    } else if token == "id" && inside_node && at + 1 < tokens.length() {
      match to_int(tokens[at + 1]) {
        Some(value) =>
          while graph.node_count() <= value {
            graph.add_node(()) |> ignore
          }
        None => ()
      }
      at = at + 2
    } else if token == "source" && inside_edge && at + 1 < tokens.length() {
      source = to_int(tokens[at + 1]).unwrap_or(-1)
      at = at + 2
    } else if token == "target" && inside_edge && at + 1 < tokens.length() {
      let target = to_int(tokens[at + 1]).unwrap_or(-1)
      if source >= 0 && target >= 0 {
        while graph.node_count() <= source || graph.node_count() <= target {
          graph.add_node(()) |> ignore
        }
        graph.add_edge(source, target, ()) |> ignore
      }
      inside_edge = false
      at = at + 2
    } else if token == "]" {
      inside_edge = false
      inside_node = false
      at = at + 1
    } else {
      at = at + 1
    }
  }
  graph
}

///|
/// The words of a GML document, in order.
fn gml_tokens(text : StringView) -> Array[String] {
  let out : Array[String] = []
  let mut at = 0
  while at < text.length() {
    let c = text[at]
    if c == ' ' || c == '\n' || c == '\r' || c == '\t' {
      at = at + 1
    } else if c == '[' || c == ']' {
      out.push(if c == '[' { "[" } else { "]" })
      at = at + 1
    } else if c == '"' {
      let mut end = at + 1
      while end < text.length() && text[end] != '"' {
        end = end + 1
      }
      out.push(text.exact_view(start=at + 1, end~).to_owned())
      at = end + 1
    } else {
      let mut end = at
      while end < text.length() &&
            text[end] != ' ' &&
            text[end] != '\n' &&
            text[end] != '\r' &&
            text[end] != '\t' &&
            text[end] != '[' &&
            text[end] != ']' {
        end = end + 1
      }
      out.push(text.exact_view(start=at, end~).to_owned())
      at = end
    }
  }
  out
}

///|
/// A graph in Pajek's format: a vertex count, then the arcs.
pub fn[G : @moongraph.Topology] pajek(graph : G) -> String {
  let n = @moongraph.Topology::node_count(graph)
  let mut out = "*Vertices " + n.to_string() + "\n"
  for node in 0..<n {
    out = out + " " + (node + 1).to_string() + "\n"
  }
  out = out +
    (if @moongraph.Topology::directed(graph) { "*Arcs\n" } else { "*Edges\n" })
  for edge in 0..<@moongraph.Topology::edge_count(graph) {
    let (a, b) = @moongraph.Topology::endpoints(graph, edge)
    if a < 0 || b < 0 {
      continue
    }
    out = out + (a + 1).to_string() + " " + (b + 1).to_string() + "\n"
  }
  out
}

///|
/// The graph a Pajek document describes. Node numbers are shifted down by one, because the
/// format counts from one.
pub fn parse_pajek(
  text : StringView,
) -> @moongraph.Graph[Unit, Unit] raise @moongraph.Refused {
  let mut directed = false
  for (_, line) in lines_of(text) {
    let trimmed = line.trim()
    if trimmed.length() > 0 && starts_with(trimmed, "*arcs") {
      directed = true
    }
  }
  let graph : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed~)
  let mut counting = false
  for (offset, line) in lines_of(text) {
    let trimmed = line.trim()
    if trimmed.length() == 0 {
      continue
    }
    if trimmed[0] == '*' {
      if starts_with(trimmed, "*vertices") {
        counting = true
        let fields = fields_of(trimmed)
        if fields.length() > 1 {
          match to_int(fields[1]) {
            Some(count) =>
              for _ in 0..<count {
                graph.add_node(()) |> ignore
              }
            None =>
              raise @moongraph.Refused::at_offset(
                text,
                offset,
                fields[1],
                "a vertex count",
              )
          }
        }
      } else if starts_with(trimmed, "*arcs") {
        counting = false
      } else if starts_with(trimmed, "*edges") {
        counting = false
      } else {
        counting = false
      }
      continue
    }
    if counting {
      continue
    }
    let fields = fields_of(trimmed)
    if fields.length() >= 2 {
      let a = to_int(fields[0]).unwrap_or(0) - 1
      let b = to_int(fields[1]).unwrap_or(0) - 1
      if a >= 0 && b >= 0 {
        while graph.node_count() <= a || graph.node_count() <= b {
          graph.add_node(()) |> ignore
        }
        graph.add_edge(a, b, ()) |> ignore
      }
    }
  }
  graph
}
