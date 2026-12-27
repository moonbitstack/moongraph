// Convergence, iteration, and tolerance limits resolved through @moonknob.

///|
/// Shared iteration, convergence, and resolution budgets for iterative graph
/// algorithms, resolved via `@moonknob.Merge` across `Preset < Config < Flat`.
#derive(Eq, Debug)
pub(all) struct GraphLimits {
  rounds : Int32
  tolerance : Double
  damping : Double
  resolution : Double
}

///|
pub extend GraphLimits with Eq::{equal, not_equal}

///|
pub extend GraphLimits with Debug::{to_repr}

///|
/// Default iterative algorithm preset (`rounds = 100`, `tolerance = 1e-6`,
/// `damping = 0.85`, `resolution = 1.0`).
pub let graph_limits : GraphLimits = {
  rounds: 100,
  tolerance: 1.0e-6,
  damping: 0.85,
  resolution: 1.0,
}

///|
pub impl @moonknob.Mergeable for GraphLimits with fn merge_into(
  self,
  extra,
  merge,
  prefix,
) {
  let k_rounds = @moonknob.Merge::scoped_name(prefix, "rounds")
  let k_tol = @moonknob.Merge::scoped_name(prefix, "tolerance")
  let k_damp = @moonknob.Merge::scoped_name(prefix, "damping")
  let k_res = @moonknob.Merge::scoped_name(prefix, "resolution")
  {
    rounds: merge.pick(k_rounds, self.rounds, Some(extra.rounds)),
    tolerance: merge.pick(k_tol, self.tolerance, Some(extra.tolerance)),
    damping: merge.pick(k_damp, self.damping, Some(extra.damping)),
    resolution: merge.pick(k_res, self.resolution, Some(extra.resolution)),
  }
}

///|
/// Resolves `GraphLimits` through `@moonknob.Merge` across
/// `Preset < Config < Flat`.
pub fn GraphLimits::resolve(
  config? : GraphLimits,
  rounds? : Int32,
  tolerance? : Double,
  damping? : Double,
  resolution? : Double,
  wins~ : @moonknob.Wins = @moonknob.Wins::Extra,
) -> GraphLimits {
  let m = @moonknob.Merge::new(wins)
  let base = match config {
    Some(cfg) => m.combine(graph_limits, cfg)
    None => graph_limits
  }
  {
    rounds: m.pick("rounds", base.rounds, rounds),
    tolerance: m.pick("tolerance", base.tolerance, tolerance),
    damping: m.pick("damping", base.damping, damping),
    resolution: m.pick("resolution", base.resolution, resolution),
  }
}
