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
| `ServerScriptService.Server.DataService` | `src/server/DataService.luau` | Saving with ProfileStore: coins, kites, strings, stats |
| `ServerScriptService.Server.ShopService` | `src/server/ShopService.luau` | Server-checked buying and equipping |
| `ServerScriptService.Server.TutorialService` | `src/server/TutorialService.luau` | Records tutorial funnel steps and completion |
| `ServerScriptService.Server.Analytics` | `src/server/Analytics.luau` | Creator Hub analytics events (funnel, custom, economy) |
| `ServerScriptService.Server.MonetizationService` | `src/server/MonetizationService.luau` | Game passes and developer products (ProcessReceipt) |
| `ServerScriptService.Server.Vendor.ProfileStore` | `src/server/Vendor/ProfileStore.luau` | ProfileStore (Apache 2.0, see `third_party/`) |
| `ReplicatedStorage.Shared.Config` | `src/shared/Config.luau` | Every tunable number |
| `ReplicatedStorage.Shared.Geometry` | `src/shared/Geometry.luau` | Segment-to-segment distance (unit-tested) |
| `ReplicatedStorage.Shared.Progression` | `src/shared/Progression.luau` | Level curve, daily quest pick, UTC day (unit-tested) |
| `ReplicatedStorage.Remotes.KiteInput` | project file | RemoteEvent, client → server: intent only |
| `ReplicatedStorage.Remotes.KiteEvents` | project file | RemoteEvent, server → clients: pech start/end, cuts, loot, coins |
| `ReplicatedStorage.Remotes.ShopRequest` | project file | RemoteFunction: buy / equip requests |
| `ReplicatedStorage.Remotes.TutorialEvent` | project file | RemoteEvent: tutorial step / finish reports |
| `ReplicatedStorage.KiteModels.Diamond` | `src/kites/Diamond.model.json` | Kite template the server clones |
| `StarterPlayer.StarterPlayerScripts.Client.KiteInput` | `src/client/KiteInput.client.luau` | Phone / PC / gamepad input |
| `StarterPlayer.StarterPlayerScripts.Client.Hud` | `src/client/Hud.client.luau` | Wind arrow, status line |
| `StarterPlayer.StarterPlayerScripts.Client.Effects` | `src/client/Effects.client.luau` | Tension bars, "Bo kata!" banner, sound, camera shake, loot messages |
| `StarterPlayer.StarterPlayerScripts.Client.ZipLines` | `src/client/ZipLines.client.luau` | Rides zip lines |
| `StarterPlayer.StarterPlayerScripts.Client.Menus` | `src/client/Menus.client.luau` | Shop, Kite Book, coin counter |
| `StarterGui.HUD` | `src/gui/HUD.model.json` | HUD layout (edit in Studio or in the JSON) |
| `StarterPlayer.StarterPlayerScripts.Client.Tutorial` | `src/client/Tutorial.client.luau` | Guided first flight |
| `StarterGui.Shop` / `KiteBook` / `Capsule` / `Duel` / `DuelHud` / `Decor` / `DecorHud` / `Settings` | `src/gui/*.model.json` (made by `tools/gen_menus.py`) | Menu layouts with row/card templates |
| `StarterGui.Tutorial` | `src/gui/Tutorial.model.json` | Tutorial panel with Skip / Next |
| `ServerStorage.Debug.ForceWindChange` | project file | BindableEvent to force a wind change while testing |
| `Workspace.City` | `src/map/City.model.json` (made by `tools/gen_city.py`) | 20 rooftops with launch pads, ladders and zip lines, streets |

## Controls

| | Phone | PC | Gamepad |
|---|---|---|---|
| Launch / land | LAUNCH button | E | X |
| Pull (khech), release to let out (dheel) | hold PULL | hold left mouse or F | hold R2 |
| Steer | drag sideways on PULL | Z / C, or drag with left mouse held | L1 / R1 |
| Kite loop (E15-2) | 🌀 LOOP button while flying | R | D-pad up |
| Grab a loose kite / ride a zip line | tap the prompt | G / Q | Y |
| Shop / Kite Book | SHOP / KITE BOOK buttons | same | same |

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
- **E4-1** Coins for cuts (25), loots (15) and every minute of flying (5). All payouts in `Config.Economy`.
- **E4-2** Shop for strings (Mango Dor, Thunder Dor) and kites; every purchase checked on the server. (Decor waits for E6-2 placement.)
- **E4-4** Kite of the day: each UTC day one shop kite is ⭐ featured at the top of the shop at 25% off. It's the same kite for everyone, and the server charges the sale price.
- **E4-5** Kite tails (dum): buy and equip a tail in the shop: Saffron, Tricolour, Peacock or a glowing Firefly tail (level-gated, 250–1800 coins). Every kite you fly trails your tail's colours, even over a rarity's rainbow. Saved like strings.
- **E4-3** ProfileStore saves coins, kites, strings and stats on leave and every 2 minutes, and reloads on join.
- **E5-1** 12 kites in 5 tiers. Common: plain tail; Rare: longer tail; Epic: glow; Legendary: glow + sparkles; Mythic: rainbow tail + flame.
- **E5-2** Kite Book shows every kite: owned ones in colour (tap to equip), missing ones as dark "???" silhouettes.
- **E8-1** Levels from XP (cuts 40, loots 25, flight minute 10, launches 2, quests). XP bar on the HUD. Mango Dor unlocks at level 3, Thunder Dor at 6.
- **E8-2** 3 daily quests per player from a pool of 8, the same all day, new ones at 00:00 UTC. Rewards paid automatically.
- **E11-1** 5-step guided first flight (launch, pull, steer, pech, loot) with SKIP. Completion is saved; the 50-coin reward needs a real launch seen by the server.
- **E11-2** `tools/check_ui.py` checks every button is at least 44 px on a 667×375 phone screen.
- **E12-1** Coins, kites, XP and quests only change on the server; clients send intent and read attributes.
- **E12-2** Analytics: onboarding funnel (tutorial steps), custom events (TutorialDone, TutorialSkipped, FirstCut, FirstLoot, FirstPurchase, LevelUp), coin economy sources/sinks.
- **E10-1** Game passes checked on join and when bought: 2x Coins (gameplay coins), VIP Rooftop (tallest free roof, gold string). Extra Kite Slots waits for a slot system.
- **E10-2** Developer products granted only in `ProcessReceipt`, once per purchase id, and confirmed only after the save: coin packs and Instant Relaunch + Storm Dor for one round.
- **E9-1** Aandhi storm rounds: a 15% chance at each wind change. Stronger wind and gusts, a darker sky and double coins and XP for 75 s.
- **E5-3** Kite capsules: one per completed daily quest. The odds are shown before opening (Common 60%, Rare 25%, Epic 10%, Legendary 4%, Mythic 1%) and the server makes the roll.
- **E8-3** Leaderboards: the player list shows Cuts and Level. The weekly global board of most cuts (OrderedDataStore, resets Monday 00:00 UTC) stands at the south edge of the city.
- **E9-2** Basant night: every Saturday 15:00–16:00 UTC. Night sky, glowing kites and fireworks. Cuts and loots fill a server-wide goal bar, and when it fills everyone in the server gets 300 coins and a capsule (once per week). The HUD shows a countdown to the next one. Test it with `game.ServerStorage.Debug.ForceBasant:Fire()`.
- **E7-1** Friend teams: friends in the same server team up automatically (up to 4) and get rooftops side by side. Teammates' strings pass through each other, so they can't cut each other.
- **E7-2** 1v1 duels: tap DUEL, pick a player, and they get an invite (Accept / No thanks). Both players go to the duel ring towers east of the city, where the first cut wins within 90 s. Falling off, leaving or GIVE UP loses. Duel cuts don't take kites or count for the board.
- **E7-4** Rematches: when a duel ends, both players get REMATCH / DONE for 12 s. If both tap REMATCH the duel starts again with the towers swapped, and the timer shows the series score (for example 2-1).
- **E10-3** Rewarded ads: an optional FREE (WATCH AD) button in the capsule panel gives a capsule, 3 times a day. It is granted through ProcessReceipt and hidden until `Config.Monetization.RewardedAd.ProductId` is set.
- **E6-2** Rooftop decor: DECOR menu with 7 items (Tulsi Pot … Shamiana Canopy). PLACE, then tap a cell on your roof (green = free). ROTATE, REMOVE and KITE (Kite Stands show kites from your collection). Placements save with your data, and the pad, ladder and zip line stay clear. A stand whose kite was cut, lost or gifted goes empty straight away and shows it again if you get that kite back.
- **E6-3** Roof likes: walk onto someone's rooftop and hold ❤ Like (H on PC). You can like each rooftop once a day, and up to 10 rooftops a day. The owner gets +5 coins per like (up to 50 a day) and a ❤ count on their sign. The Crowd Pleaser achievement unlocks at 25 likes.
- **E10-4** Festival Pass (monthly subscription): while active, a daily gift of 150 coins and a capsule, plus a Festival tag on your rooftop sign. Shown in the shop once `Config.Monetization.FestivalPass.SubscriptionId` is set.
- **E11-3** Settings (⚙ on the HUD): music, sound effects, camera shake, and kite trails/glow (off helps slower phones). Saved with your data. Background music plays `Config.Music.Id` once you paste an audio id.
- **E14-1** Daily streak: log in on following UTC days for a growing reward (50 coins on day 1, up to 200 on day 7 plus a capsule), shown on a 7-day calendar. Missing a day starts again at day 1. Daily coins aren't doubled by storms or passes. Tune it in `Config.Daily`.
- **E14-2** Achievements (🏆 on the HUD): 13 lifetime milestones (cuts, loots, launches, pech fights, flight time, daily streak) with progress bars. Each pays coins once, the big ones a capsule too. Players who already passed a goal get it on their next join. List in `Config.Achievements`.
- **E14-3** Titles: tap WEAR on any unlocked achievement to show its name under yours on your rooftop sign (« Sky Sniper »). Checked on the server: only unlocked ones.
- **E14-4** Cut streaks: cut kites in a row without being cut for bonus coins (+10 on the 2nd, up to +60). From 3 the whole server hears about it and your rooftop sign shows 🔥N; whoever cuts you ends it. New achievement: On Fire (5 in a row). Duel cuts don't count. Tune in `Config.CutStreak`.
- **E14-5** Collection sets: own every kite of a rarity at once for a one-time reward (Common 200 coins … Mythic 10,000 coins and 3 capsules). The Kite Book shows each set's progress. Rewards in `Config.Collections`.
- **E7-3 (first step)** Kite gifts: in the Kite Book tap 🎁 GIFT, pick a kite, then SEND it to anyone on the server. Up to 5 a day; both players need level 3; not the starter kite. All checked on the server. (A two-sided trade window is still to come.)
- **E14-6** Patang Pass (🎫 on the HUD): a 4-week season. All XP you earn also fills 20 tiers that pay at once (coins, capsules on tiers 5/10/15) and tier 20 gives the Megh Malhar kite, which isn't in the shop, capsules or sets. Tune in `Config.Pass`.
- **E15-1** Sky charms: glowing 🪙 / ⭐ / 🎁 pickups appear beside flying kites. Steer your kite through one first to take it (coins, XP, or rarely a capsule). The server checks kite positions. New achievement: Charm Chaser (50 charms). Tune in `Config.Charms`.
- **E15-2** Kite loops: tap 🌀 LOOP while flying (R on PC) and your kite does a full loop. A loop that ends safely pays coins, and loops within 6 s of each other build a combo (x2, x3, ...) for more. A loop costs lift, so looping too low can crash you. Coins are capped per minute, and long combos are called out to the server. Three new achievements: Loop the Loop, Acrobat and Showboat.
- **E15-3** Pigeon flocks: every 35–55 s while someone is flying, a V of pigeons crosses the sky at kite height (🕊 warning in the feed). A kite the flock flies through wobbles for 2.5 s, which is dangerous mid-pech. Steer clear, or lure the flock into a rival's kite. Checked on the server.
- Pass and product IDs go in `Config.Monetization` (all 0 for now, so hidden). See [docs/LAUNCH_CHECKLIST.md](docs/LAUNCH_CHECKLIST.md).
- A cut kite is lost by its owner and kept by whoever loots it; unlooted kites go back to the owner. The starter kite is unlimited.

## Server authority

The server owns every kite. Clients cannot set wind, forces, line length, steering amount beyond -1..1, fight results or positions. Input is type-checked and rate-limited.

## Testing in Studio

1. Open `BoKata.rbxlx` in Roblox Studio (or `rojo serve` and connect the Rojo plugin).
2. Test → Clients and Servers → 2 players → Start. Use Test → Device to try a phone screen.
3. In the **server** window's command bar, run the self-test. It prints PASS/FAIL lines to the Output:

```lua
game.ServerStorage.Debug.RunSelfTest:Fire()
```

4. Useful debug commands (server command bar):

```lua
game.ServerStorage.Debug.ForceWindChange:Fire()
```

```lua
game.ServerStorage.Debug.ForceStorm:Fire()
```

```lua
game.ServerStorage.Debug.ForceBasant:Fire()
```

5. Try it by hand: E to launch, hold F (or the PULL button) to pull, Z / C to steer. Cross strings with the
   other player to start a pech. Grab a loose kite with G. Open SHOP, BOOK, CAPSULE, DUEL and DECOR.
   Friend teams need two real accounts that are friends, so they can't be tested with Studio's test players.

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

```bash
python3 tools/gen_menus.py
```

```bash
python3 tools/check_ui.py
```

```bash
python3 tools/check_names.py
```

```bash
python3 tools/test_config.py luau
```

Or run everything at once (generators, build, type check, tests, UI and name checks):

```bash
tools/check_all.sh /path/to/folder/with/rojo-luau-luau-lsp
```

Saving in Studio: ProfileStore uses an in-memory mock unless you turn on *Game Settings → Security → Enable Studio Access to API Services* (needs the place published).

Or run `rojo serve` and connect with the Rojo Studio plugin for live sync.

## License
MIT, see [LICENSE](LICENSE). The vendored ProfileStore library (third_party/ProfileStore, src/server/Vendor) keeps its own Apache 2.0 licence.
