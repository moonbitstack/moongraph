// Graphviz DOT bidirectional codec: supports graph/digraph, node and edge
// key=value attributes, quoted identifiers, comments, and subgraph cluster_*.

///|
/// A parsed Graphviz DOT graph with optional node/edge attributes and clusters.
pub(all) struct DotGraph {
  directed : Bool
  name : String
  graph : @moongraph.Graph[String, Map[String, String]]
  node_attrs : Array[Map[String, String]]
  clusters : Map[String, Array[Int32]]
}

///|
/// Encodes a graph as Graphviz DOT text. Optional `name`, `node_attr`, and
/// `edge_attr` emit graph/node/edge attributes.
pub fn[G : @moongraph.Topology] dot(
  graph : G,
  name~ : String = "G",
  node_attr? : (Int32) -> Map[String, String],
  edge_attr? : (Int32) -> Map[String, String],
) -> String {
  let directed = @moongraph.Topology::directed(graph)
  let kind = if directed { "digraph" } else { "graph" }
  let arrow = if directed { " -> " } else { " -- " }
  let sb = StringBuilder()
  sb.write_string(kind)
  sb.write_char(' ')
  sb.write_string(dot_quote(name))
  sb.write_string(" {\n")
  let n = @moongraph.Topology::node_count(graph)
  for u in 0..<n {
    sb.write_string("  ")
    sb.write_string(u.to_string())
    match node_attr {
      Some(f) => sb.write_string(format_attrs(f(u)))
      None => ()
    }
    sb.write_string(";\n")
  }
  let m = @moongraph.Topology::edge_count(graph)
  for e in 0..<m {
    let (u, v) = graph.endpoints(e)
    if u < 0 || v < 0 {
      continue
    }
    sb.write_string("  ")
    sb.write_string(u.to_string())
    sb.write_string(arrow)
    sb.write_string(v.to_string())
    match edge_attr {
      Some(f) => sb.write_string(format_attrs(f(e)))
      None => ()
    }
    sb.write_string(";\n")
  }
  sb.write_string("}\n")
  sb.to_string()
}

///|
/// Parses a Graphviz DOT string back into a `DotGraph`.
pub fn parse_dot(text : StringView) -> DotGraph raise @moongraph.Refused {
  let toks = dot_tokenize(text)
  let pos : Array[Int32] = [0]
  fn peek() -> String? {
    if pos[0] < toks.length() {
      Some(toks[pos[0]])
    } else {
      None
    }
  }

  fn next() -> String? {
    if pos[0] < toks.length() {
      let t = toks[pos[0]]
      pos[0] = pos[0] + 1
      Some(t)
    } else {
      None
    }
  }

  if peek() == Some("strict") {
    next() |> ignore
  }
  let directed = match next() {
    Some("digraph") => true
    Some("graph") => false
    _ =>
      raise @moongraph.Refused::Malformed(
        at=0,
        line=1,
        column=1,
        got="",
        want="graph or digraph",
      )
  }
  let name = match peek() {
    Some("{") => "G"
    Some(tok) => {
      next() |> ignore
      tok
    }
    None =>
      raise @moongraph.Refused::Malformed(
        at=0,
        line=1,
        column=1,
        got="",
        want="graph body",
      )
  }
  if next() != Some("{") {
    raise @moongraph.Refused::Malformed(
      at=0,
      line=1,
      column=1,
      got="",
      want="{",
    )
  }
  let g : @moongraph.Graph[String, Map[String, String]] = @moongraph.Graph::new(
    directed~,
  )
  let node_ids : Map[String, Int32] = Map([])
  let node_attrs : Array[Map[String, String]] = []
  let clusters : Map[String, Array[Int32]] = Map([])
  let cluster_stack : Array[String] = []
  fn ensure_node(label : String) -> Int32 {
    match node_ids.get(label) {
      Some(id) => id
      None => {
        let id = g.add_node(label)
        node_ids[label] = id
        node_attrs.push({})
        if cluster_stack.length() > 0 {
          let cname = cluster_stack[cluster_stack.length() - 1]
          let members = clusters.get(cname).unwrap_or([])
          if !members.contains(id) {
            members.push(id)
          }
          clusters[cname] = members
        }
        id
      }
    }
  }

  fn parse_attr_block() -> Map[String, String] {
    let attrs : Map[String, String] = Map([])
    if peek() != Some("[") {
      return attrs
    }
    next() |> ignore
    while peek() is Some(k) && k != "]" {
      if k == "," || k == ";" {
        next() |> ignore
        continue
      }
      next() |> ignore
      if peek() == Some("=") {
        next() |> ignore
        let v = next().unwrap_or("")
        attrs[k] = v
      } else {
        attrs[k] = "true"
      }
    }
    if peek() == Some("]") {
      next() |> ignore
    }
    attrs
  }

  while peek() is Some(tok) {
    if tok == "}" {
      next() |> ignore
      if cluster_stack.length() > 0 {
        cluster_stack.pop() |> ignore
        continue
      }
      break
    }
    if tok == ";" {
      next() |> ignore
      continue
    }
    if tok == "subgraph" {
      next() |> ignore
      let cname = match peek() {
        Some("{") => ""
        Some(n) => {
          next() |> ignore
          n
        }
        None => ""
      }
      if peek() == Some("{") {
        next() |> ignore
        cluster_stack.push(cname)
        if cname != "" && clusters.get(cname) is None {
          clusters[cname] = []
        }
      }
      continue
    }
    if tok == "node" || tok == "edge" || tok == "graph" {
      next() |> ignore
      if peek() == Some("[") {
        parse_attr_block() |> ignore
      }
      continue
    }
    let first = next().unwrap()
    if peek() == Some("=") {
      next() |> ignore
      next() |> ignore
      continue
    }
    let u = ensure_node(first)
    if peek() == Some("->") || peek() == Some("--") {
      let chain : Array[Int32] = [u]
      while peek() == Some("->") || peek() == Some("--") {
        next() |> ignore
        match next() {
          Some(v_lbl) => chain.push(ensure_node(v_lbl))
          None => break
        }
      }
      let attrs = parse_attr_block()
      for i = 0; i + 1 < chain.length(); i = i + 1 {
        let e_attrs : Map[String, String] = Map([])
        attrs.each(fn(k, v) { e_attrs[k] = v })
        g.add_edge(chain[i], chain[i + 1], e_attrs) |> ignore
      }
    } else {
      let attrs = parse_attr_block()
      let dst = node_attrs[u.to_int()]
      attrs.each(fn(k, v) { dst[k] = v })
    }
  }
  { directed, name, graph: g, node_attrs, clusters, }
}

///|
fn format_attrs(attrs : Map[String, String]) -> String {
  let keys : Array[String] = []
  attrs.each(fn(k, _) { keys.push(k) })
  if keys.length() == 0 {
    return ""
  }
  keys.sort()
  let sb = StringBuilder()
  sb.write_string(" [")
  for i = 0; i < keys.length(); i = i + 1 {
    if i > 0 {
      sb.write_string(", ")
    }
    let k = keys[i]
    let v = attrs[k]
    sb.write_string(dot_quote(k))
    sb.write_char('=')
    sb.write_string(dot_quote(v))
  }
  sb.write_char(']')
  sb.to_string()
}

///|
fn dot_quote(s : String) -> String {
  let mut simple = s.length() > 0
  for ch in s {
    let ok = (ch >= 'a' && ch <= 'z') ||
      (ch >= 'A' && ch <= 'Z') ||
      (ch >= '0' && ch <= '9') ||
      ch == '_'
    if !ok {
      simple = false
      break
    }
  }
  if simple {
    return s
  }
  let sb = StringBuilder()
  sb.write_char('"')
  for ch in s {
    if ch == '"' || ch == '\\' {
      sb.write_char('\\')
    }
    sb.write_char(ch)
  }
  sb.write_char('"')
  sb.to_string()
}

///|
fn dot_tokenize(text : StringView) -> Array[String] {
  let out : Array[String] = []
  let chars : Array[Char] = text.to_array()
  let n = chars.length()
  let mut i = 0
  while i < n {
    let c = chars[i]
    if c == ' ' || c == '\t' || c == '\n' || c == '\r' {
      i = i + 1
      continue
    }
    if c == '/' && i + 1 < n && chars[i + 1] == '/' {
      while i < n && chars[i] != '\n' {
        i = i + 1
      }
      continue
    }
    if c == '/' && i + 1 < n && chars[i + 1] == '*' {
      i = i + 2
      while i + 1 < n && !(chars[i] == '*' && chars[i + 1] == '/') {
        i = i + 1
      }
      i = i + 2
      continue
    }
    if c == '-' && i + 1 < n && (chars[i + 1] == '>' || chars[i + 1] == '-') {
      out.push(if chars[i + 1] == '>' { "->" } else { "--" })
      i = i + 2
      continue
    }
    if c == '{' ||
      c == '}' ||
      c == '[' ||
      c == ']' ||
      c == ';' ||
      c == ',' ||
      c == '=' {
      out.push(c.to_string())
      i = i + 1
      continue
    }
    if c == '"' {
      i = i + 1
      let sb = StringBuilder()
      while i < n && chars[i] != '"' {
        if chars[i] == '\\' && i + 1 < n {
          i = i + 1
        }
        sb.write_char(chars[i])
        i = i + 1
      }
      if i < n {
        i = i + 1
      }
      out.push(sb.to_string())
      continue
    }
    let sb = StringBuilder()
    while i < n {
      let ch = chars[i]
      if ch == ' ' ||
        ch == '\t' ||
        ch == '\n' ||
        ch == '\r' ||
        ch == '{' ||
        ch == '}' ||
        ch == '[' ||
        ch == ']' ||
        ch == ';' ||
        ch == ',' ||
        ch == '=' {
        break
      }
      if ch == '-' && i + 1 < n && (chars[i + 1] == '>' || chars[i + 1] == '-') {
        break
      }
      sb.write_char(ch)
      i = i + 1
    }
    out.push(sb.to_string())
  }
  out
}
