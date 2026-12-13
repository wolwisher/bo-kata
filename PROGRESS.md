# Progress and project memory

## Status (2026-12-13)
- Done: project layout, E1-1 to E1-4.
- Not yet verified in a live Studio play session (built and type-checked offline only).

## Open items
- PLAN.md was not available in the build session. The layout here is a standard Rojo layout,
  not necessarily the one in PLAN.md's "Building it in Roblox Studio" section. Re-align it when PLAN.md is shared.
- No Roblox Studio MCP connection was available. Files were built as a Rojo project and `BoKata.rbxlx` instead.
- Kites have `CanCollide = false` (they pass through buildings). Revisit when fighting and string-cutting arrive.

## Decisions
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
