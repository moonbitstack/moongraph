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
