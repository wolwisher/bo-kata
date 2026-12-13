# Bo Kata!

A Roblox kite-fighting game. This repo is a [Rojo](https://rojo.space) project.
`BoKata.rbxlx` is a ready-built place file you can open in Studio directly.

## Layout

| Studio location | Source | What it is |
|---|---|---|
| `ReplicatedStorage.Shared.Config` | `src/shared/Config.luau` | Every tunable number (wind, kite, line, launch, input, UI) |
| `ReplicatedStorage.Remotes.KiteInput` | project file | RemoteEvent: client → server intent only |
| `ServerScriptService.Server.Main` | `src/server/Main.server.luau` | Starts the services |
| `ServerScriptService.Server.WindService` | `src/server/WindService.luau` | Server wind: new direction/speed every 2–4 min |
| `ServerScriptService.Server.KiteService` | `src/server/KiteService.luau` | Launch, string, lift, line control (all server physics) |
| `ServerStorage.Debug.ForceWindChange` | project file | BindableEvent to force a wind change while testing |
| `StarterPlayer.StarterPlayerScripts.Client.KiteControls` | `src/client/KiteControls.client.luau` | Phone/PC/gamepad controls and HUD |
| `Workspace.Map` | project file | Ground, launch building, rooftop, yellow `LaunchZone` pad (tagged), roof spawn |

## Stories done

- **E1-1 Launch from a rooftop:** stand on the yellow pad on the roof and press Launch. The server checks you are on a part tagged `LaunchZone` before it spawns your kite.
- **E1-2 String:** a `Beam` from your right hand to the kite. It is visual only. The real line is a hidden `RopeConstraint` from an anchored server "spool" that follows your hand.
- **E1-3 Lift:** a `VectorForce` recomputed every server frame from the server's wind minus the kite's velocity. Lift is perpendicular to the airflow and drag is along it. A "wind window" fades lift out near overhead. Wind changes every 2–4 minutes, blends over 12 s, has small gusts and gets stronger with height.
- **E1-4 Controls:** hold to pull (reel in), release to let out. The client only sends `Pull true/false`, `Launch`, `Land`. Input is rate-limited on the server.

## Server authority

The kite part's network owner is the server. Clients cannot set wind, forces, line length or position. Lift, drag, line length and crash checks all run on the server.

## Building

```bash
rojo build default.project.json -o BoKata.rbxlx
```

Or run `rojo serve` and connect with the Rojo Studio plugin for live sync.
