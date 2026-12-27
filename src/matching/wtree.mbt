// Internal primal-dual alternating tree and blossom contraction/expansion state
// for Edmonds' weighted blossom matching.

///|
priv struct WBlossom {
  n : Int32
  has_e : Array[Array[Bool]]
  w : Array[Array[Double]]
  dual : Array[Double]
  match_of : Array[Int32]
  label : Array[Int32]
  blossom : Array[Int32]
  parent : Array[Int32]
  parent_edge : Array[Int32]
  queue : Array[Int32]
  in_blossom : Array[Array[Int32]]
  b_dual : Array[Double]
  b_parent : Array[Int32]
  mut next_b : Int32
  slack_node : Array[Int32]
  eps : Double
}

///|
fn WBlossom::new(
  n : Int32,
  has_e : Array[Array[Bool]],
  w : Array[Array[Double]],
  max_w : Double,
) -> WBlossom {
  let cap = 2 * n + 2
  let dual = Array::make(n, max_w * 0.5)
  let blossom = Array::makei(cap, fn(i) { i })
  {
    n,
    has_e,
    w,
    dual,
    match_of: Array::make(n, -1),
    label: Array::make(cap, 0),
    blossom,
    parent: Array::make(cap, -1),
    parent_edge: Array::make(cap, -1),
    queue: [],
    in_blossom: Array::makei(cap, fn(_) { [] }),
    b_dual: Array::make(cap, 0.0),
    b_parent: Array::make(cap, -1),
    next_b: n,
    slack_node: Array::make(cap, -1),
    eps: 1.0e-9 * (if max_w > 1.0 { max_w } else { 1.0 }),
  }
}

///|
fn WBlossom::edge_slack(self : WBlossom, u : Int32, v : Int32) -> Double {
  self.dual[u] + self.dual[v] - self.w[u][v]
}

///|
fn WBlossom::top(self : WBlossom, x : Int32) -> Int32 {
  let mut cur = x
  while self.b_parent[cur] >= 0 {
    cur = self.b_parent[cur]
  }
  cur
}

///|
fn WBlossom::solve(self : WBlossom) -> Array[Int32] {
  for _stage = 0; _stage < self.n; _stage = _stage + 1 {
    if !self.augment_stage() {
      break
    }
  }
  self.match_of
}

///|
fn WBlossom::augment_stage(self : WBlossom) -> Bool {
  for i = 0; i < self.next_b; i = i + 1 {
    self.label[i] = 0
    self.parent[i] = -1
    self.parent_edge[i] = -1
    self.slack_node[i] = -1
  }
  self.queue.clear()
  let mut any_free = false
  for u = 0; u < self.n; u = u + 1 {
    if self.match_of[u] < 0 {
      any_free = true
      self.label[self.top(u)] = 1
      self.queue.push(u)
    }
  }
  if !any_free {
    return false
  }
  let mut qh = 0
  let max_steps = self.n * self.n * 16 + 100
  for _step = 0; _step < max_steps; _step = _step + 1 {
    while qh < self.queue.length() {
      let u = self.queue[qh]
      qh = qh + 1
      let bu = self.top(u)
      if self.label[bu] != 1 {
        continue
      }
      for v = 0; v < self.n; v = v + 1 {
        if !self.has_e[u][v] {
          continue
        }
        let bv = self.top(v)
        if bu == bv || self.edge_slack(u, v) > self.eps {
          continue
        }
        if self.label[bv] == 0 {
          self.label[bv] = 2
          self.parent[bv] = bu
          self.parent_edge[bv] = u
          let mv = self.match_of[v]
          if mv < 0 {
            self.augment_path(u, v)
            return true
          }
          let bmv = self.top(mv)
          self.label[bmv] = 1
          self.parent[bmv] = bv
          self.parent_edge[bmv] = v
          self.push_blossom(bmv)
        } else if self.label[bv] == 1 {
          if self.try_augment_trees(u, v) {
            return true
          }
          self.contract(bu, bv)
        }
      }
    }
    if !self.dual_update() {
      return false
    }
  }
  false
}

///|
fn WBlossom::dual_update(self : WBlossom) -> Bool {
  let mut delta = 1.0e300
  for u = 0; u < self.n; u = u + 1 {
    let bu = self.top(u)
    if self.label[bu] == 1 && self.dual[u] < delta {
      delta = self.dual[u]
    }
  }
  for b = self.n; b < self.next_b; b = b + 1 {
    if self.b_parent[b] < 0 &&
      self.label[b] == 2 &&
      self.b_dual[b] * 0.5 < delta {
      delta = self.b_dual[b] * 0.5
    }
  }
  for u = 0; u < self.n; u = u + 1 {
    let bu = self.top(u)
    if self.label[bu] != 1 {
      continue
    }
    for v = 0; v < self.n; v = v + 1 {
      if !self.has_e[u][v] {
        continue
      }
      let bv = self.top(v)
      if bu == bv {
        continue
      }
      let sl = self.edge_slack(u, v)
      if self.label[bv] == 0 && sl < delta {
        delta = sl
      } else if self.label[bv] == 1 && sl * 0.5 < delta {
        delta = sl * 0.5
      }
    }
  }
  if delta >= 1.0e200 {
    return false
  }
  for u = 0; u < self.n; u = u + 1 {
    let bu = self.top(u)
    if self.label[bu] == 1 {
      self.dual[u] = self.dual[u] - delta
    } else if self.label[bu] == 2 {
      self.dual[u] = self.dual[u] + delta
    }
  }
  for b = self.n; b < self.next_b; b = b + 1 {
    if self.b_parent[b] < 0 {
      if self.label[b] == 1 {
        self.b_dual[b] = self.b_dual[b] + 2.0 * delta
      } else if self.label[b] == 2 {
        self.b_dual[b] = self.b_dual[b] - 2.0 * delta
      }
    }
  }
  for u = 0; u < self.n; u = u + 1 {
    if self.label[self.top(u)] == 1 && self.dual[u] <= self.eps {
      return false
    }
  }
  for b = self.n; b < self.next_b; b = b + 1 {
    if self.b_parent[b] < 0 && self.label[b] == 2 && self.b_dual[b] <= self.eps {
      self.expand(b)
    }
  }
  for u = 0; u < self.n; u = u + 1 {
    if self.label[self.top(u)] == 1 {
      self.queue.push(u)
    }
  }
  true
}

///|
fn WBlossom::push_blossom(self : WBlossom, b : Int32) -> Unit {
  if b < self.n {
    self.queue.push(b)
  } else {
    for item in self.in_blossom[b] {
      self.push_blossom(item)
    }
  }
}

///|
fn WBlossom::root_of(self : WBlossom, b : Int32) -> Int32 {
  let mut cur = self.top(b)
  while self.parent[cur] >= 0 {
    cur = self.top(self.parent[cur])
  }
  cur
}

///|
fn WBlossom::try_augment_trees(self : WBlossom, u : Int32, v : Int32) -> Bool {
  if self.root_of(self.top(u)) == self.root_of(self.top(v)) {
    return false
  }
  self.flip_to_root(u)
  self.flip_to_root(v)
  self.match_of[u] = v
  self.match_of[v] = u
  true
}

///|
fn WBlossom::augment_path(self : WBlossom, u : Int32, v : Int32) -> Unit {
  self.flip_to_root(u)
  self.match_of[u] = v
  self.match_of[v] = u
}

///|
fn WBlossom::flip_to_root(self : WBlossom, u : Int32) -> Unit {
  let mut cur = u
  while true {
    let b = self.top(cur)
    let p_raw = self.parent[b]
    if p_raw < 0 {
      break
    }
    let p = self.top(p_raw)
    let pp = self.parent[p]
    let e_in_s = self.parent_edge[p]
    let e_in_t = self.match_of[cur]
    if e_in_t >= 0 {
      self.match_of[e_in_t] = e_in_s
      self.match_of[e_in_s] = e_in_t
    }
    if pp < 0 {
      break
    }
    cur = e_in_s
  }
}

///|
fn WBlossom::contract(self : WBlossom, bu : Int32, bv : Int32) -> Unit {
  let path_u : Array[Int32] = []
  let seen : Map[Int32, Bool] = Map([])
  let mut cur = self.top(bu)
  while cur >= 0 {
    path_u.push(cur)
    seen[cur] = true
    let p = self.parent[cur]
    cur = if p >= 0 { self.top(p) } else { -1 }
  }
  let path_v : Array[Int32] = []
  cur = self.top(bv)
  while cur >= 0 && !seen.get(cur).unwrap_or(false) {
    path_v.push(cur)
    let p = self.parent[cur]
    cur = if p >= 0 { self.top(p) } else { -1 }
  }
  if cur < 0 {
    return
  }
  let lca = cur
  let members : Array[Int32] = []
  for x in path_u {
    members.push(x)
    if x == lca {
      break
    }
  }
  let mut k = path_v.length() - 1
  while k >= 0 {
    members.push(path_v[k])
    k = k - 1
  }
  let bid = self.next_b
  if bid >= self.b_parent.length() {
    self.b_parent.push(-1)
    self.b_dual.push(0.0)
    self.label.push(0)
    self.parent.push(-1)
    self.parent_edge.push(-1)
    self.in_blossom.push([])
    self.blossom.push(bid)
    self.slack_node.push(-1)
  }
  self.next_b = bid + 1
  self.b_parent[bid] = -1
  self.b_dual[bid] = 0.0
  self.label[bid] = 1
  self.parent[bid] = self.parent[lca]
  self.parent_edge[bid] = self.parent_edge[lca]
  self.in_blossom[bid] = members
  for m in members {
    self.b_parent[m] = bid
    self.push_blossom(m)
  }
}

///|
fn WBlossom::expand(self : WBlossom, b : Int32) -> Unit {
  for m in self.in_blossom[b] {
    self.b_parent[m] = -1
    self.label[m] = 0
  }
  self.b_parent[b] = -2
}
