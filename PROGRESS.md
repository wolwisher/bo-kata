# Progress and project memory

## Status (2026-12-13)
- Done: project layout per docs/PLAN.md, E1-1 to E1-4, E2-1 to E2-4.
- Not yet verified in a live Studio play session (built, type-checked, unit-tested and simulated offline only).
- Next up (PLAN.md week 4): E3-1/E3-2 looting with ProximityPrompt, E3-3 ladders and zip lines, E6-1 own rooftop.

## Open items
- No GitHub remote yet: the work is committed locally only. Needs a repo to push to.
- No Roblox Studio MCP connection was available. Files were built as a Rojo project and `BoKata.rbxlx` instead.
- Kites have `CanCollide = false` (they pass through buildings). Revisit when fighting and string-cutting arrive.

## Decisions
- PLAN.md says the kite is "tied to the player's hand with a RopeConstraint". It is tied to an anchored spool that
  follows the hand instead: a rope to the hand would put the kite in the character's client-owned assembly and let
  the client control its physics. It looks the same.
- E1-2 tuning (simulated): ReelInSpeed 6, PullLiftBonus 1.8, window edge 88° while pulling, so a pull gives a speed
  burst (0 → ~24 studs/s) and a climb (~58° → ~68°) instead of just shortening the line.
- E1-1: line starts taut + 3 s lift boost (1.8×). Without it the kite dipped to roof level for ~2 s at wind 18.
- Pech rules: pulling deals 40/s × grip, letting out 10/s; grip drains 0.6/s pulling, recovers 0.45/s. Holding the
  button deals nothing once grip is empty, so timing matters. 12 s timeout: less health left loses; tie = no cut.
- Steering: 140 studs/s² sideways. Simulated: two players 8 studs apart cross strings within ~0.7 s of steering.
- Cut sound uses the built-in rbxasset://sounds/swordslash.wav as a placeholder (Config.Effects.CutSoundId).
- Line control uses a RopeConstraint winch to an anchored, server-moved spool part. That keeps the kite
  out of the character's client-owned assembly, so the server owns the kite's physics.
- Let-out pays out line only while the line is taut AND kite elevation ≥ `Config.Line.MinLetOutElevationDeg` (25°).
  Without this, an offline simulation showed the kite going slack and gliding into the ground at wind 18–26.
  With it, the kite is stable from 18 to 40 studs/s and settles at about 58° once the line is fully out.
- Aero values in Config are accelerations (multiplied by AssemblyMass on the server), so kite size and density don't change how it flies.
- Wind replicates to clients only as attributes on ReplicatedStorage (`WindDirection`, `WindSpeed`,
  `WindTargetDirection`, `WindTargetSpeed`, `WindNextChange`), for the HUD.
- Player attributes: `KiteState` (Idle / Flying / Crashed / NotInZone) and `KiteLineLength`.

## Tooling used offline
- Rojo 7.4.4 (`rojo build`, `rojo sourcemap`)
- luau-lsp 1.70.1 `analyze` with Roblox `globalTypes.d.luau`: clean
- `luau tests/run.luau`: 13 unit tests for Geometry and PechRules, all passing
