///|
#derive(Eq)
priv enum MinPlus {
  Inf
  Fin(Int32)
}

///|
impl @alg.Semiring for MinPlus with fn zero() {
  Inf
}

///|
impl @alg.Semiring for MinPlus with fn one() {
  Fin(0)
}

///|
impl @alg.Semiring for MinPlus with fn sr_add(self, other) {
  match (self, other) {
    (Inf, x) | (x, Inf) => x
    (Fin(a), Fin(b)) => Fin(if a < b { a } else { b })
  }
}

///|
impl @alg.Semiring for MinPlus with fn sr_mul(self, other) {
  match (self, other) {
    (Inf, _) | (_, Inf) => Inf
    (Fin(a), Fin(b)) => Fin(a + b)
  }
}

///|
fn main {
  let g : @moongraph.Graph[Unit, Int32] = @moongraph.Graph::new(directed=true)
  for _i = 0; _i < 4; _i = _i + 1 {
    let _ = g.add_node(())
  }
  let e0 = g.add_edge(0, 1, 4)
  let e1 = g.add_edge(0, 2, 1)
  let e2 = g.add_edge(2, 1, 2)
  let e3 = g.add_edge(1, 3, 5)
  let w = fn(e : Int32) -> MinPlus {
    if e == e0 {
      Fin(4)
    } else if e == e1 {
      Fin(1)
    } else if e == e2 {
      Fin(2)
    } else if e == e3 {
      Fin(5)
    } else {
      Inf
    }
  }

  let mat = @path.closure(g, w)
  let ss = @path.single_source_semiring(g, 0, w)
  let fmt = fn(x : MinPlus) -> String {
    match x {
      Inf => "Inf"
      Fin(v) => "Fin(\{v})"
    }
  }
  println("closure 0->3: \{fmt(mat[0][3])}")
  println("single_source 0->1: \{fmt(ss[1])}")
  println("single_source 0->3: \{fmt(ss[3])}")
}
