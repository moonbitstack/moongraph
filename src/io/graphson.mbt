// GraphSON 3.0 JSON serialization and parsing.

///|
/// Serialize `graph` to TinkerPop GraphSON 3.0 JSON text.
pub fn[G : @moongraph.Topology] graphson(graph : G) -> String {
  let n = graph.node_count()
  let m = graph.edge_count()
  let nodes : Array[Json] = Array::makei(n, fn(i) {
    Json::object({
      "id": Json::number(i.to_double()),
      "label": Json::string("vertex"),
    })
  })
  let edges : Array[Json] = Array::makei(m, fn(eid) {
    let (u, v) = graph.endpoints(eid)
    Json::object({
      "id": Json::number(eid.to_double()),
      "label": Json::string("edge"),
      "outV": Json::number(u.to_double()),
      "inV": Json::number(v.to_double()),
    })
  })
  @json.dumps(
    Json::object({
      "mode": Json::string(
        if graph.directed() {
          "directed"
        } else {
          "undirected"
        },
      ),
      "vertices": Json::array(nodes),
      "edges": Json::array(edges),
    }),
  )
}

///|
/// Parse GraphSON 3.0 JSON text back into a `@moongraph.Graph[Unit, Unit]`.
pub fn parse_graphson(
  input : StringView,
) -> @moongraph.Graph[Unit, Unit] raise @moongraph.Refused {
  let doc = @json.loads(input, flavor=@moonjson.strict) catch {
    err =>
      raise @moongraph.Refused::Malformed(
        at=0,
        line=1,
        column=1,
        got=err.message(),
        want="valid GraphSON JSON",
      )
  }
  guard doc is Object(obj) else {
    raise @moongraph.Refused::Malformed(
      at=0,
      line=1,
      column=1,
      got="non-object",
      want="GraphSON object",
    )
  }
  let directed = match obj.get("mode") {
    Some(String("undirected")) => false
    _ => true
  }
  let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed~)
  let id_map : Map[Int32, Int32] = Map([])
  match obj.get("vertices") {
    Some(Array(verts)) =>
      for v in verts {
        guard v is Object(vo) else { continue }
        match vo.get("id") {
          Some(Number(id_num, ..)) => {
            let idx = g.add_node(())
            id_map[id_num.to_int()] = idx
          }
          _ => {
            let _ = g.add_node(())
          }
        }
      }
    _ => ()
  }
  match obj.get("edges") {
    Some(Array(es)) =>
      for e in es {
        guard e is Object(eo) else { continue }
        let out_v = match eo.get("outV") {
          Some(Number(x, ..)) => x.to_int()
          _ => continue
        }
        let in_v = match eo.get("inV") {
          Some(Number(x, ..)) => x.to_int()
          _ => continue
        }
        let u = match id_map.get(out_v) {
          Some(k) => k
          None => continue
        }
        let v = match id_map.get(in_v) {
          Some(k) => k
          None => continue
        }
        let _ = g.add_edge(u, v, ())
      }
    _ => ()
  }
  g
}
