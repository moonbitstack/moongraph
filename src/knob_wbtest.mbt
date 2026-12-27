///|
test "GraphLimits resolves Preset < Config < Flat via moonknob" {
  let defaults = GraphLimits::resolve()
  assert_eq(defaults, graph_limits)
  let cfg : GraphLimits = {
    rounds: 50,
    tolerance: 1.0e-4,
    damping: 0.9,
    resolution: 1.5,
  }
  let merged = GraphLimits::resolve(config=cfg, rounds=25)
  assert_eq(merged.rounds, 25)
  assert_eq(merged.tolerance, 1.0e-4)
  assert_eq(merged.damping, 0.9)
  assert_eq(merged.resolution, 1.5)
}
