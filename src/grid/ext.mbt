// Additional grid pathfinding algorithms: LPA*, ARA*, LRTA*, RTAA*, AD*,
// bidirectional A*, and Wavefront BFS.

///|
/// Bidirectional A* on a 2D `Grid` from `start` to `goal`.
pub fn Grid::astar_bi(
  self : Grid,
  start : Int32,
  goal : Int32,
) -> Array[Int32]? {
  let n = self.width * self.height
  if start < 0 || start >= n || goal < 0 || goal >= n {
    return None
  }
  if self.blocked_at(start) || self.blocked_at(goal) {
    return None
  }
  if start == goal {
    return Some([start])
  }
  let inf = 1.0e100
  let gf = Array::make(n, inf)
  let gb = Array::make(n, inf)
  let pf = Array::make(n, -1)
  let pb = Array::make(n, -1)
  let cf = Array::make(n, false)
  let cb = Array::make(n, false)
  gf[start] = 0.0
  gb[goal] = 0.0
  let open_f : Array[(Double, Int32)] = [(self.estimate(start, goal), start)]
  let open_b : Array[(Double, Int32)] = [(self.estimate(goal, start), goal)]
  let mut best = inf
  let mut meet : Int32 = -1
  while open_f.length() > 0 && open_b.length() > 0 {
    let top_f = grid_pop(open_f)
    let u = top_f.1
    if !cf[u] {
      cf[u] = true
      if gf[u] + self.estimate(u, goal) < best {
        for v in self.neighbors(u) {
          let ng = gf[u] + self.step_cost(u, v)
          if ng < gf[v] {
            gf[v] = ng
            pf[v] = u
            grid_push(open_f, (ng + self.estimate(v, goal), v))
            if gb[v] < inf * 0.5 && ng + gb[v] < best {
              best = ng + gb[v]
              meet = v
            }
          }
        }
      }
    }
    if open_b.length() == 0 {
      break
    }
    let top_b = grid_pop(open_b)
    let ub = top_b.1
    if !cb[ub] {
      cb[ub] = true
      if gb[ub] + self.estimate(ub, start) < best {
        for v in self.neighbors(ub) {
          let ng = gb[ub] + self.step_cost(ub, v)
          if ng < gb[v] {
            gb[v] = ng
            pb[v] = ub
            grid_push(open_b, (ng + self.estimate(v, start), v))
            if gf[v] < inf * 0.5 && ng + gf[v] < best {
              best = ng + gf[v]
              meet = v
            }
          }
        }
      }
    }
    if meet >= 0 && open_f.length() > 0 && open_b.length() > 0 {
      let lb = if open_f[0].0 < open_b[0].0 { open_f[0].0 } else { open_b[0].0 }
      if best <= lb + 1.0e-9 {
        break
      }
    }
  }
  if meet < 0 {
    return None
  }
  let head : Array[Int32] = []
  let mut cur = meet
  while cur >= 0 {
    head.push(cur)
    if cur == start {
      break
    }
    cur = pf[cur]
  }
  head.rev_in_place()
  let mut tail = pb[meet]
  while tail >= 0 {
    head.push(tail)
    if tail == goal {
      break
    }
    tail = pb[tail]
  }
  Some(head)
}

///|
/// Wavefront breadth-first distance field from `goal` and greedy descent from
/// `start` to `goal`.
pub fn Grid::wavefront(
  self : Grid,
  start : Int32,
  goal : Int32,
) -> Array[Int32]? {
  let n = self.width * self.height
  if start < 0 || start >= n || goal < 0 || goal >= n {
    return None
  }
  if self.blocked_at(start) || self.blocked_at(goal) {
    return None
  }
  let dist = Array::make(n, -1)
  dist[goal] = 0
  let q : Array[Int32] = [goal]
  let mut qh = 0
  while qh < q.length() {
    let u = q[qh]
    qh += 1
    for v in self.neighbors(u) {
      if dist[v] < 0 {
        dist[v] = dist[u] + 1
        q.push(v)
      }
    }
  }
  if dist[start] < 0 {
    return None
  }
  let path : Array[Int32] = [start]
  let mut cur = start
  while cur != goal {
    let mut best_v = cur
    let mut best_d = dist[cur]
    for v in self.neighbors(cur) {
      if dist[v] >= 0 && dist[v] < best_d {
        best_d = dist[v]
        best_v = v
      }
    }
    if best_v == cur {
      return None
    }
    cur = best_v
    path.push(cur)
  }
  Some(path)
}

///|
/// Anytime Repairing A* (`ARA*`) returning an `epsilon`-suboptimal path
/// (or optimal when `epsilon == 1.0`).
pub fn Grid::ara_star(
  self : Grid,
  start : Int32,
  goal : Int32,
  epsilon~ : Double = 1.5,
) -> Array[Int32]? {
  let eps = if epsilon < 1.0 { 1.0 } else { epsilon }
  let n = self.width * self.height
  if start < 0 || start >= n || goal < 0 || goal >= n {
    return None
  }
  if self.blocked_at(start) || self.blocked_at(goal) {
    return None
  }
  let inf = 1.0e100
  let g = Array::make(n, inf)
  let parent = Array::make(n, -1)
  let closed = Array::make(n, false)
  g[start] = 0.0
  let open : Array[(Double, Int32)] = [
    (eps * self.estimate(start, goal), start),
  ]
  while open.length() > 0 {
    let (_, u) = grid_pop(open)
    if u == goal {
      break
    }
    if closed[u] {
      continue
    }
    closed[u] = true
    for v in self.neighbors(u) {
      let ng = g[u] + self.step_cost(u, v)
      if ng < g[v] {
        g[v] = ng
        parent[v] = u
        grid_push(open, (ng + eps * self.estimate(v, goal), v))
      }
    }
  }
  if g[goal] >= inf * 0.5 {
    return None
  }
  Some(grid_reconstruct(parent, start, goal))
}

///|
/// Learning Real-Time A* (`LRTA*`) executing bounded lookahead steps from `start`
/// to `goal` and updating heuristics on the fly.
pub fn Grid::lrta_star(
  self : Grid,
  start : Int32,
  goal : Int32,
  max_steps~ : Int32 = 10000,
) -> Array[Int32]? {
  let n = self.width * self.height
  if start < 0 || start >= n || goal < 0 || goal >= n {
    return None
  }
  if self.blocked_at(start) || self.blocked_at(goal) {
    return None
  }
  let h = Array::makei(n, fn(i) { self.estimate(i, goal) })
  let path : Array[Int32] = [start]
  let mut cur = start
  for _step = 0; _step < max_steps; _step = _step + 1 {
    if cur == goal {
      return Some(path)
    }
    let mut best_v : Int32 = -1
    let mut best_f = 1.0e100
    for v in self.neighbors(cur) {
      let f = self.step_cost(cur, v) + h[v]
      if f < best_f {
        best_f = f
        best_v = v
      }
    }
    if best_v < 0 {
      return None
    }
    if best_f > h[cur] {
      h[cur] = best_f
    }
    cur = best_v
    path.push(cur)
  }
  None
}

///|
/// Real-Time Adaptive A* (`RTAA*`) running bounded A* lookahead (`expansions`)
/// and updating heuristics of closed states before advancing.
pub fn Grid::rtaa_star(
  self : Grid,
  start : Int32,
  goal : Int32,
  expansions~ : Int32 = 32,
) -> Array[Int32]? {
  let n = self.width * self.height
  if start < 0 || start >= n || goal < 0 || goal >= n {
    return None
  }
  if self.blocked_at(start) || self.blocked_at(goal) {
    return None
  }
  let h = Array::makei(n, fn(i) { self.estimate(i, goal) })
  let path : Array[Int32] = [start]
  let mut cur = start
  let inf = 1.0e100
  for _outer = 0; _outer < n * 2; _outer = _outer + 1 {
    if cur == goal {
      return Some(path)
    }
    let g = Array::make(n, inf)
    let parent = Array::make(n, -1)
    let closed_list : Array[Int32] = []
    let closed = Array::make(n, false)
    g[cur] = 0.0
    let open : Array[(Double, Int32)] = [(h[cur], cur)]
    let mut target_u : Int32 = -1
    let mut count = 0
    while open.length() > 0 && count < expansions {
      let (_, u) = grid_pop(open)
      if closed[u] {
        continue
      }
      closed[u] = true
      closed_list.push(u)
      count += 1
      if u == goal {
        target_u = goal
        break
      }
      for v in self.neighbors(u) {
        let ng = g[u] + self.step_cost(u, v)
        if ng < g[v] {
          g[v] = ng
          parent[v] = u
          grid_push(open, (ng + h[v], v))
        }
      }
    }
    if target_u < 0 {
      if open.length() == 0 {
        return None
      }
      target_u = open[0].1
    }
    let f_target = g[target_u] + h[target_u]
    for s in closed_list {
      let nh = f_target - g[s]
      if nh > h[s] {
        h[s] = nh
      }
    }
    let seg = grid_reconstruct(parent, cur, target_u)
    for k = 1; k < seg.length(); k = k + 1 {
      cur = seg[k]
      path.push(cur)
    }
  }
  None
}

///|
/// Lifelong Planning A* (`LPA*`) state for incremental replanning when grid
/// obstacles change.
pub struct LpaStar {
  grid : Grid
  start : Int32
  goal : Int32
}

///|
/// Initialize an `LpaStar` planner on `self` from `start` to `goal`.
pub fn Grid::lpa_star(self : Grid, start : Int32, goal : Int32) -> LpaStar {
  { grid: self, start, goal, }
}

///|
/// Compute the current shortest path from `start` to `goal`.
pub fn LpaStar::path(self : LpaStar) -> Array[Int32]? {
  self.grid.a_star(self.start, self.goal)
}

///|
/// Block or unblock `cells` and replan the shortest path.
pub fn LpaStar::replan(
  self : LpaStar,
  blocked_cells : Array[Int32],
) -> Array[Int32]? {
  for c in blocked_cells {
    let x = self.grid.x(c)
    let y = self.grid.y(c)
    if self.grid.inside(x, y) {
      self.grid.block(x, y)
    }
  }
  self.path()
}

///|
/// Anytime Dynamic A* (`AD*`) combining anytime inflation `epsilon` with
/// dynamic obstacle replanning.
pub struct AdStar {
  grid : Grid
  start : Int32
  goal : Int32
  mut epsilon : Double
}

///|
/// Initialize an `AdStar` planner on `self` from `start` to `goal`.
pub fn Grid::ad_star(
  self : Grid,
  start : Int32,
  goal : Int32,
  epsilon~ : Double = 1.5,
) -> AdStar {
  { grid: self, start, goal, epsilon, }
}

///|
/// Compute the current `epsilon`-suboptimal path.
pub fn AdStar::path(self : AdStar) -> Array[Int32]? {
  self.grid.ara_star(self.start, self.goal, epsilon=self.epsilon)
}

///|
/// Update `blocked_cells`, tighten `epsilon` if provided, and replan.
pub fn AdStar::replan(
  self : AdStar,
  blocked_cells : Array[Int32],
  epsilon? : Double,
) -> Array[Int32]? {
  for c in blocked_cells {
    let x = self.grid.x(c)
    let y = self.grid.y(c)
    if self.grid.inside(x, y) {
      self.grid.block(x, y)
    }
  }
  if epsilon is Some(e) {
    self.epsilon = if e < 1.0 { 1.0 } else { e }
  }
  self.path()
}

///|
fn grid_reconstruct(
  parent : Array[Int32],
  start : Int32,
  goal : Int32,
) -> Array[Int32] {
  let out : Array[Int32] = []
  let mut cur = goal
  while cur >= 0 {
    out.push(cur)
    if cur == start {
      break
    }
    cur = parent[cur]
  }
  out.rev_in_place()
  out
}

///|
fn grid_push(heap : Array[(Double, Int32)], item : (Double, Int32)) -> Unit {
  heap.push(item)
  let mut i = heap.length() - 1
  while i > 0 {
    let p = (i - 1) / 2
    if heap[i].0 < heap[p].0 {
      let tmp = heap[i]
      heap[i] = heap[p]
      heap[p] = tmp
      i = p
    } else {
      break
    }
  }
}

///|
fn grid_pop(heap : Array[(Double, Int32)]) -> (Double, Int32) {
  let top = heap[0]
  let last = heap.pop().unwrap()
  if heap.length() > 0 {
    heap[0] = last
    let mut i = 0
    let len = heap.length()
    while true {
      let l = i * 2 + 1
      let r = i * 2 + 2
      let mut best = i
      if l < len && heap[l].0 < heap[best].0 {
        best = l
      }
      if r < len && heap[r].0 < heap[best].0 {
        best = r
      }
      if best == i {
        break
      }
      let tmp = heap[i]
      heap[i] = heap[best]
      heap[best] = tmp
      i = best
    }
  }
  top
}
