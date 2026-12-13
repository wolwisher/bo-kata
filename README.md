# Bo Kata!

A Roblox kite-fighting game ("Cut. Chase. Collect."). The full game plan is in [docs/PLAN.md](docs/PLAN.md).
This repo is a [Rojo](https://rojo.space) project. `BoKata.rbxlx` is a ready-built place file you can open in Studio directly.

## Layout (follows PLAN.md "Building it in Roblox Studio")

| Studio location | Source | What it is |
|---|---|---|
| `ServerScriptService.Server.Main` | `src/server/Main.server.luau` | Starts the services |
| `ServerScriptService.Server.WindService` | `src/server/WindService.luau` | Server wind: new direction/speed every 2–4 min |
| `ServerScriptService.Server.KiteService` | `src/server/KiteService.luau` | Launch, string, lift, line control, steering, cut/loose kites |
| `ServerScriptService.Server.PechService` | `src/server/PechService.luau` | String-crossing checks and fights |
| `ServerScriptService.Server.PechRules` | `src/server/PechRules.luau` | Pure fight rules (unit-tested) |
| `ServerScriptService.Server.RooftopService` | `src/server/RooftopService.luau` | Gives each player a rooftop, spawns them on it |
| `ServerScriptService.Server.InventoryService` | `src/server/InventoryService.luau` | Kites a player owns (in memory until E4-3 saving) |
| `ReplicatedStorage.Shared.Config` | `src/shared/Config.luau` | Every tunable number |
| `ReplicatedStorage.Shared.Geometry` | `src/shared/Geometry.luau` | Segment-to-segment distance (unit-tested) |
| `ReplicatedStorage.Remotes.KiteInput` | project file | RemoteEvent, client → server: intent only |
| `ReplicatedStorage.Remotes.KiteEvents` | project file | RemoteEvent, server → clients: pech start/end, cuts |
| `ReplicatedStorage.KiteModels.Diamond` | `src/kites/Diamond.model.json` | Kite template the server clones |
| `StarterPlayer.StarterPlayerScripts.Client.KiteInput` | `src/client/KiteInput.client.luau` | Phone / PC / gamepad input |
| `StarterPlayer.StarterPlayerScripts.Client.Hud` | `src/client/Hud.client.luau` | Wind arrow, status line |
| `StarterPlayer.StarterPlayerScripts.Client.Effects` | `src/client/Effects.client.luau` | Tension bars, "Bo kata!" banner, sound, camera shake, loot messages |
| `StarterPlayer.StarterPlayerScripts.Client.ZipLines` | `src/client/ZipLines.client.luau` | Rides zip lines |
| `StarterGui.HUD` | `src/gui/HUD.model.json` | HUD layout (edit in Studio or in the JSON) |
| `ServerStorage.Debug.ForceWindChange` | project file | BindableEvent to force a wind change while testing |
| `Workspace.City` | `src/map/City.model.json` (made by `tools/gen_city.py`) | 20 rooftops with launch pads, ladders and zip lines, streets |

## Controls

| | Phone | PC | Gamepad |
|---|---|---|---|
| Launch / land | LAUNCH button | E | X |
| Pull (khech), release to let out (dheel) | hold PULL | hold left mouse or F | hold R2 |
| Steer | drag sideways on PULL | Z / C, or drag with left mouse held | L1 / R1 |
| Grab a loose kite / ride a zip line | tap the prompt | E / Q | prompt button |

## Stories done

- **E1-1** Launch from the rooftop pad with one tap; the line starts taut with a 3 s lift boost so it rises in under 3 s.
- **E1-2** Hold to pull: speed burst and climb; release: line pays out while the kite flies high.
- **E1-3** Server wind changes every 2–4 min; the HUD arrow and countdown show it.
- **E1-4** Same loop on phone (buttons ≥ 44 px), PC and gamepad.
- **E2-1** Server checks every pair of strings every 0.1 s (segment-to-segment distance). Crossed strings start a pech; both players see tension bars.
- **E2-2** Winner from string stats (Sharpness, Health) plus timing: pulling drains grip, letting out restores it, so short timed pulls win.
- **E2-3** Winner sees "Bo kata!" with sound and camera shake; the cut kite drifts down slowly, glowing, with a marker everyone sees.
- **E2-4** The loser can launch a spare kite 3 s after the cut.
- **E3-1** Cut kites fall slowly (7 studs/s), drift with the wind, glow, show a marker to everyone, and land on roofs or streets.
- **E3-2** "Grab kite" ProximityPrompt; the server checks distance and only the first claim counts.
- **E3-3** Every rooftop has a ladder and a zip line down to the street (2 fast ways down).
- **E6-1** Each player gets a free rooftop with their name on a sign, spawns on its pad, and launches from it.

## Server authority

The server owns every kite. Clients cannot set wind, forces, line length, steering amount beyond -1..1, fight results or positions. Input is type-checked and rate-limited.

## Building and testing offline

```bash
rojo build default.project.json -o BoKata.rbxlx
```

```bash
luau tests/run.luau
```

```bash
python3 tools/gen_city.py
```

Or run `rojo serve` and connect with the Rojo Studio plugin for live sync.
