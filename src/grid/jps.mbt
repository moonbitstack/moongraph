///|
/// A cheapest route from `start` to `goal` found by the jump-point search, or `None` when the
/// goal cannot be reached.
///
/// The search is A* that does not expand a cell whose parent can be reached from a cell before
/// it by the same step: along an open straight or diagonal run it jumps straight to the next
/// cell that matters, a corner of a blocked cell or the goal itself. The route it returns is
/// cell by cell, and it costs the same as the one A* returns.
pub fn Grid::jps(self : Grid, start : Int32, goal : Int32) -> Array[Int32]? {
  let total = self.width * self.height
  if start < 0 || start >= total || goal < 0 || goal >= total {
    return None
  }
  if self.blocked_at(start) || self.blocked_at(goal) {
    return None
  }
  if start == goal {
    return Some([start])
  }
  let best : Array[Double] = Array::make(total, 1.0e300)
  let previous : Array[Int32] = Array::make(total, -1)
  let done : Array[Bool] = Array::make(total, false)
  best[start] = 0.0
  let open : Array[Int32] = [start]
  let mut reached = false
  while open.length() > 0 && !reached {
    let mut pick = 0
    let mut pick_score = 1.0e300
    for at in 0..<open.length() {
      let node = open[at]
      let score = best[node] + self.estimate(node, goal)
      if score < pick_score {
        pick_score = score
        pick = at
      }
    }
    let node = open[pick]
    open.remove(pick) |> ignore
    if node == goal {
      reached = true
    } else if !done[node] {
      done[node] = true
      for (dx, dy) in directions() {
        match self.jump(node, dx, dy, start, goal) {
          Some(found) => {
            let add = self.path_cost(self.straight(node, found))
            if best[node] + add < best[found] {
              best[found] = best[node] + add
              previous[found] = node
              open.push(found)
            }
          }
          None => ()
        }
      }
    }
  }
  if !reached {
    None
  } else {
    // Expand the jump points back into every cell the walk crosses.
    let waypoints = rebuilt(previous, start, goal)
    let out : Array[Int32] = [waypoints[0]]
    for at in 1..<waypoints.length() {
      let from = waypoints[at - 1]
      let to = waypoints[at]
      let dx = sign(self.x(to) - self.x(from))
      let dy = sign(self.y(to) - self.y(from))
      let mut x = self.x(from) + dx
      let mut y = self.y(from) + dy
      while x != self.x(to) || y != self.y(to) {
        out.push(self.node(x, y))
        x = x + dx
        y = y + dy
      }
      out.push(to)
    }
    Some(out)
  }
}

///|
/// The eight directions a step can take.
fn directions() -> Array[(Int32, Int32)] {
  [(0, -1), (0, 1), (-1, 0), (1, 0), (-1, -1), (1, -1), (-1, 1), (1, 1)]
}

///|
/// The sign of a number: -1, 0, or 1.
fn sign(value : Int32) -> Int32 {
  if value > 0 {
    1
  } else if value < 0 {
    -1
  } else {
    0
  }
}

///|
/// Whether the cell is free and on the board.
fn Grid::free(self : Grid, x : Int32, y : Int32) -> Bool {
  !self.is_blocked(x, y)
}

///|
/// The cells a straight walk between two jump points crosses, both ends included.
fn Grid::straight(self : Grid, from : Int32, to : Int32) -> Array[Int32] {
  let dx = sign(self.x(to) - self.x(from))
  let dy = sign(self.y(to) - self.y(from))
  let out : Array[Int32] = [from]
  let mut x = self.x(from) + dx
  let mut y = self.y(from) + dy
  while x != self.x(to) || y != self.y(to) {
    out.push(self.node(x, y))
    x = x + dx
    y = y + dy
  }
  out.push(to)
  out
}

///|
/// Whether a cell has a forced neighbour in the direction a walk came from: a free cell a
/// straight walk could not have reached, which is what makes the run worth stopping at.
fn Grid::forced(
  self : Grid,
  x : Int32,
  y : Int32,
  dx : Int32,
  dy : Int32,
) -> Bool {
  if dx != 0 && dy == 0 {
    // Walking left or right: a blocked cell above or below with a free diagonal past it.
    let above = self.is_blocked(x, y - 1) && self.free(x + dx, y - 1)
    let below = self.is_blocked(x, y + 1) && self.free(x + dx, y + 1)
    above || below
  } else if dx == 0 && dy != 0 {
    let before = self.is_blocked(x - 1, y) && self.free(x - 1, y + dy)
    let after = self.is_blocked(x + 1, y) && self.free(x + 1, y + dy)
    before || after
  } else {
    // Walking diagonally: a blocked cell beside the start with a free cell past it.
    let side_a = self.is_blocked(x - dx, y) && self.free(x - dx, y + dy)
    let side_b = self.is_blocked(x, y - dy) && self.free(x + dx, y - dy)
    side_a || side_b
  }
}

///|
/// Jumps from `node` in direction `(dx, dy)` and answers the next jump point, or `None` when the
/// path runs into a wall or leaves the board.
fn Grid::jump(
  self : Grid,
  node : Int32,
  dx : Int32,
  dy : Int32,
  start : Int32,
  goal : Int32,
) -> Int32? {
  let mut x = self.x(node) + dx
  let mut y = self.y(node) + dy
  while self.free(x, y) {
    let at = self.node(x, y)
    if at == goal {
      return Some(at)
    }
    if self.forced(x, y, dx, dy) {
      return Some(at)
    }
    if dx != 0 && dy != 0 {
      // A diagonal run can be entered from either of its two sides.
      match self.jump(at, dx, 0, start, goal) {
        Some(_) => return Some(at)
        None => ()
      }
      match self.jump(at, 0, dy, start, goal) {
        Some(_) => return Some(at)
        None => ()
      }
    }
    x = x + dx
    y = y + dy
  }
  None
}
