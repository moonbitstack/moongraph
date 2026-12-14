///|
#derive(Eq, Debug)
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
#derive(Eq, Debug)
priv struct WidestCap {
  cap : Int32
}

///|
impl @alg.Semiring for WidestCap with fn zero() {
  { cap: 0, }
}

///|
impl @alg.Semiring for WidestCap with fn one() {
  { cap: 0x3FFF_FFFF, }
}

///|
impl @alg.Semiring for WidestCap with fn sr_add(self, other) {
  { cap: if self.cap > other.cap { self.cap } else { other.cap }, }
}

///|
impl @alg.Semiring for WidestCap with fn sr_mul(self, other) {
  { cap: if self.cap < other.cap { self.cap } else { other.cap }, }
}

///|
#derive(Eq, Debug)
priv struct ReachBool {
  ok : Bool
}

///|
impl @alg.Semiring for ReachBool with fn zero() {
  { ok: false, }
}

///|
impl @alg.Semiring for ReachBool with fn one() {
  { ok: true, }
}

///|
impl @alg.Semiring for ReachBool with fn sr_add(self, other) {
  { ok: self.ok || other.ok, }
}

///|
impl @alg.Semiring for ReachBool with fn sr_mul(self, other) {
  { ok: self.ok && other.ok, }
}

///|
test "semiring closure and single_source_semiring across tropical, widest and boolean semirings" {
  let g : @moongraph.Graph[Unit, Unit] = @moongraph.Graph::new(directed=true)
  for _i = 0; _i < 4; _i = _i + 1 {
    let _ = g.add_node(())
  }
  let e0 = g.add_edge(0, 1, ()) // weight 4
  let e1 = g.add_edge(0, 2, ()) // weight 1
  let e2 = g.add_edge(2, 1, ()) // weight 2
  let e3 = g.add_edge(1, 3, ()) // weight 5
  let w_cost = fn(e : Int32) -> MinPlus {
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
  let mat = closure(g, w_cost)
  assert_eq(mat[0][0], Fin(0))
  assert_eq(mat[0][1], Fin(3))
  assert_eq(mat[0][3], Fin(8))
  assert_eq(mat[3][0], Inf)

  let ss = single_source_semiring(g, 0, w_cost)
  assert_eq(ss[0], Fin(0))
  assert_eq(ss[1], Fin(3))
  assert_eq(ss[2], Fin(1))
  assert_eq(ss[3], Fin(8))

  let w_cap = fn(e : Int32) -> WidestCap {
    if e == e0 {
      { cap: 10, }
    } else if e == e1 {
      { cap: 7, }
    } else if e == e2 {
      { cap: 6, }
    } else if e == e3 {
      { cap: 8, }
    } else {
      { cap: 0, }
    }
  }
  let wid = closure(g, w_cap)
  assert_eq(wid[0][3], { cap: 8, })

  let reach = closure(g, fn(_e) { ({ ok: true, } : ReachBool) })
  assert_eq(reach[0][3], { ok: true, })
  assert_eq(reach[3][0], { ok: false, })
}
