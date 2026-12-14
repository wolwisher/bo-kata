# Bo Kata - Roblox game plan

Dec 13, 2026 · @cheema

## Bo Kata! concept

Players fly kites from rooftops in a colourful old-city neighbourhood, cut each other's strings, then race through the streets to grab the falling kites.

Pitch: "Cut. Chase. Collect." Every server is one festival sky with up to 20 players on their own rooftops.

Core loop (repeats every 2-3 minutes):

1. Pick a kite and string, then launch from your rooftop.
2. Steer into a rival's string to start a pech (string fight). Pull (khech) or let out (dheel) at the right moment.
3. Win, and the screen shouts "Bo kata!" as the rival kite drifts loose.
4. Everyone, including the loser, races down to loot the falling kite. Whoever grabs it keeps it.
5. Spend coins on better strings, rarer kites and rooftop decor, then fly again.

Hooks that keep players coming back:

- Wind changes every few minutes, and a rare Aandhi (storm) round doubles rewards.
- Kites come in rarity tiers (Common to Mythic). Rare kites glow and leave trails, so everyone sees them in the sky.
- A weekly Basant Festival event brings night flying with lit kites, fireworks and a server-wide goal.
- Your rooftop is your base. Decorate it so visitors can see what you've collected.

Controls: one button or tap. Hold to pull, release to let out, and steer with the stick or by dragging. This works the same on phone, PC and console.

Audience and rating: ages 9+, cartoon style, no blood, aiming for a Minimal or Mild maturity label. Strings are made-up (Thunder Dor, Mango Dor), never real glass or metal string, so the game doesn't glorify the dangerous real kind.

Name check: search Roblox for "Bo Kata" before you publish. If the name is taken, use something like Patang Wars or Kite Kingdom.

## Epics and user stories

Thirteen epics, 38 stories. Build every MVP story before launch. v1.1 stories ship in the first month of updates.

| ID | Epic | User story | Done when | Release |
|---|---|---|---|---|
| E1-1 | Kite flight | As a player, I want to launch my kite from my rooftop with one tap so I'm flying within seconds | Kite rises from the rooftop in under 3 s | MVP |
| E1-2 | Kite flight | As a player, I want to hold to pull and release to let out so I control height and speed | Hold and release change the kite's climb and speed visibly | MVP |
| E1-3 | Kite flight | As a player, I want wind that changes direction so every round feels different | Server changes the wind every 2-4 min and the HUD arrow shows it | MVP |
| E1-4 | Kite flight | As a mobile player, I want touch controls as easy as PC controls | Full loop playable on a phone in Studio's device emulator | MVP |
| E2-1 | Kite fighting | As a player, I want a pech to start when my string crosses a rival's so fights happen naturally | Server detects strings crossing and both players see a tension bar | MVP |
| E2-2 | Kite fighting | As a player, I want string strength and timing to decide the winner so skill and upgrades both count | Winner set on the server from string stats plus pull/release timing | MVP |
| E2-3 | Kite fighting | As a winner, I want a big "Bo kata!" moment so cutting a kite feels great | Banner, sound and camera shake play, and the cut kite drifts loose | MVP |
| E2-4 | Kite fighting | As a loser, I want to relaunch quickly so I don't get bored | Spare kite ready within 5 s | MVP |
| E3-1 | Looting | As a player, I want cut kites to drift down into the streets so I can chase them | Loose kite falls slowly with a marker visible to everyone | MVP |
| E3-2 | Looting | As a player, I want to grab a fallen kite first so I keep it | Proximity prompt, and only the first claim counts (checked on the server) | MVP |
| E3-3 | Looting | As a player, I want ladders and zip lines between roofs so the chase is fun | Each rooftop has at least 2 fast ways down | MVP |
| E4-1 | Economy | As a player, I want coins for cuts, loots and flight time so I earn while playing | Payouts set in one config file | MVP |
| E4-2 | Economy | As a player, I want a shop for kites, strings and decor so I have goals | Shop UI buys items, checked on the server | MVP |
| E4-3 | Economy | As a player, I want my progress saved so I never lose kites or coins | Data saves on leave and every 2 min, and reloads on join | MVP |
| E4-4 | Economy | As a player, I want a daily deal so the shop feels fresh | One shop kite per UTC day at 25% off, the same for everyone, priced on the server | v1.1 |
| E4-5 | Economy | As a player, I want to style my kite beyond its rarity | 4 buyable tails, level-gated, equip in the shop; applied on launch; saved | v1.1 |
| E5-1 | Collection | As a collector, I want rarity tiers with trails and glow so rare kites stand out | 5 tiers, each with its own effect | MVP |
| E5-2 | Collection | As a collector, I want a Kite Book showing what I own and what's missing so I want to finish it | Book UI with locked silhouettes | MVP |
| E5-3 | Collection | As a player, I want free capsules from quests with odds shown so random rewards feel fair | Capsule shows its drop odds before opening | v1.1 |
| E6-1 | Rooftop base | As a player, I want my own rooftop when I join so I have a home spot | Server gives each player a free rooftop | MVP |
| E6-2 | Rooftop base | As a player, I want to place decor and display kites so friends see my collection | Placement grid saves with my data | v1.1 |
| E6-3 | Rooftops | As a decorator, I want others to appreciate my rooftop | ❤ Like prompt on owned roofs; 1 per roof per day, 10 a day; owner gets coins (capped) and a count on the sign | v1.1 |
| E7-1 | Social | As a player, I want to see friends' rooftops and team up so we fight rivals together | Friends get rooftops side by side, and teammates can't cut each other | v1.1 |
| E7-2 | Social | As a player, I want 1v1 duel challenges so I can settle scores | Challenge invite, then a duel ring with a timer | v1.1 |
| E7-4 | Social | As a dueller, I want a quick rematch so a close fight can go again | Both tap REMATCH within 12 s; pads swap; series score on the timer | v1.1 |
| E7-3 | Social | As a player, I want to trade kites so I can complete my set | Two-sided trade window with a confirm step, checked on the server | Later |
| E8-1 | Progression | As a player, I want levels that unlock new strings so I keep progressing | XP bar, unlock list | MVP |
| E8-2 | Progression | As a player, I want daily quests so I have a reason to come back | 3 dailies, reset at 00:00 UTC | MVP |
| E8-3 | Progression | As a competitor, I want server and global leaderboards for most cuts so I can show off | In-game board plus a weekly global board | v1.1 |
| E9-1 | Live events | As a player, I want Aandhi storm rounds so there's sudden excitement | Random storm round with double rewards | v1.1 |
| E9-2 | Live events | As a player, I want a weekly Basant night with lit kites and a shared goal | Event timer, server-wide progress bar, reward | v1.1 |
| E10-1 | Monetization | As a payer, I want game passes like 2x Coins and VIP Rooftop so I get lasting perks | Passes checked on join and granted | MVP |
| E10-2 | Monetization | As a payer, I want coin packs and instant relaunch so I can skip waiting | Developer products handled safely on the server | MVP |
| E10-3 | Monetization | As a player, I want to watch an optional rewarded ad for a bonus so I can earn without paying | Rewarded video gives a capsule, capped per day | v1.1 |
| E10-4 | Monetization | As a superfan, I want a monthly Festival Pass subscription with daily rewards | Subscription perks granted while active | Later |
| E11-1 | Onboarding and UI | As a new player, I want a 60-second tutorial so I learn to fly, fight and loot | Tutorial completion is tracked, with a skip button | MVP |
| E11-2 | Onboarding and UI | As a player, I want clear, big UI on small phones | All buttons at least 44 px and tested on phone emulators | MVP |
| E11-3 | Onboarding and UI | As a player, I want settings for music, SFX and graphics | Settings saved per player | v1.1 |
| E12-1 | Data and safety | As the developer, I want all rewards and purchases checked on the server so exploiters can't cheat | No coins or kites change on the client | MVP |
| E12-2 | Data and safety | As the developer, I want analytics events (tutorial done, first cut, first purchase) so I know where players drop off | Custom events show in Creator Hub analytics | MVP |
| E13-1 | Launch and growth | As the developer, I want a strong icon, thumbnails and a trailer so the game gets clicks | Icon, 3 thumbnails and a 30 s trailer ready | MVP |
| E13-2 | Launch and growth | As the developer, I want a short-video plan for TikTok, Shorts and Reels so I get players for free | 20 clips recorded before launch, 1 posted per day | MVP |
| E14-1 | Retention | As a player, I want a daily streak reward so I come back every day | 7-day calendar; streak resets after a missed UTC day; day 7 gives a capsule | v1.1 |
| E14-2 | Retention | As a player, I want achievements for big milestones so I have long-term goals | 13 achievements with progress; each pays once | v1.1 |
| E14-3 | Retention | As a player, I want to show off an achievement as a title so others see what I've done | WEAR on an unlocked achievement; title on the rooftop sign | v1.1 |
| E14-4 | Retention | As a player, I want cut streaks so a hot run feels special | Bonus coins per streak cut; server-wide callouts; 🔥 on the sign; ended by being cut | v1.1 |
| E14-5 | Retention | As a collector, I want a reward for completing a rarity set | Set progress in the Kite Book; one-time coins and capsules per rarity | v1.1 |
| E14-6 | Retention | As a player, I want a season track with a kite I can't get anywhere else | 20 tiers over 4 weeks from XP; exclusive kite at tier 20 | v1.1 |
| E15-1 | Flying | As a flyer, I want things to steer for while I wait for a fight | Charms spawn near kites; first kite through takes it; server-checked | v1.1 |
| E15-2 | Flying | As a flyer, I want tricks that show skill and reward risk | LOOP spins the kite with less lift; combos pay more; per-minute coin cap; server-timed | v1.1 |
| E15-3 | Flying | As a flyer, I want the sky to feel alive and a little unpredictable | Pigeon flocks cross at kite height; a kite they pass through wobbles; server-checked | v1.1 |

## Building it in Roblox Studio

Build a playable fly, fight and loot prototype in week 1-2, then add everything else around it.

1. Set up your tools. Install Roblox Studio. Optionally add VS Code with Rojo so your scripts live in Git on GitHub.
2. Learn the basics in 3-4 days (Creator Hub tutorials on scripting, client vs server, RemoteEvents and DataStores).
3. Lay out the project.
   - ServerScriptService: game rules, fights, rewards, saving (the server decides everything that matters)
   - ReplicatedStorage: shared config (kite stats, prices), RemoteEvents, kite models
   - StarterPlayerScripts: input, camera, UI, effects
   - StarterGui: HUD, shop, Kite Book, tutorial
4. Prototype the kite. A kite is a small part tied to the player's hand with a RopeConstraint, drawn with a Beam for the string. Lift comes from a VectorForce based on the server's wind. Hold/release on the client sends the input through a RemoteEvent, and the server applies it.
5. Build the pech (string fight). Every 0.1 s the server checks whether two strings cross (a segment-to-segment distance check). When they do, it starts a fight timer, compares string strength plus each player's pull/release timing, then cuts the loser by removing their rope.
6. Build looting. The cut kite becomes a free-falling part with slow drift and a glowing marker. Add a ProximityPrompt. The first player to trigger it gets the kite, and the server locks it so only one claim counts.
7. Build the city. Make 20 rooftops around open streets with ladders, zip lines and jump pads. Use free Creator Store models only where the licence allows, and keep the art style simple and bright so it runs well on phones.
8. Add saving. Use DataStoreService through a proven module such as ProfileStore for coins, kites, level and quests. Save on leave and every 2 minutes.
9. Add the shop, Kite Book, levels and daily quests. Keep every price and payout in one config module.
10. Add monetization. Check passes with MarketplaceService:UserOwnsGamePassAsync on join, and grant developer products only inside MarketplaceService.ProcessReceipt on the server.
11. Add the tutorial and analytics. A 60-second guided first flight. Log custom analytics events for tutorial done, first cut, first loot and first purchase.
12. Test properly. Studio Play for solo, Start Server with 3-4 players for fights and looting, and the device emulator for phones. Then a private test with 10-20 friends.
13. Polish for clips. Bright trails, a loud "Bo kata!" banner, a slow-motion camera on cuts and a crowd cheer.

## Store items (starting prices, Robux)

| Item | Type | Price |
|---|---|---|
| 2x Coins | Game pass | 199 |
| VIP Rooftop (tallest roof, gold string trail) | Game pass | 299 |
| Extra kite slots | Game pass | 99 |
| Coin packs (small / medium / large) | Developer product | 49 / 199 / 499 |
| Instant relaunch + Storm Dor for one round | Developer product | 25 |
| Private server | Private server | 100 per month |

## 8-week plan

- Week 1: Account set-up (2FA, ID verification), Luau basics, project layout, Git and Rojo.
- Week 2: Kite flight, wind and controls (E1). Playable in Studio.
- Week 3: Pech fighting and "Bo kata!" cuts (E2).
- Week 4: Looting, the rooftop city, ladders and zip lines (E3, E6-1).
- Week 5: Saving, coins, shop, rarity tiers, Kite Book (E4, E5).
- Week 6: Levels, daily quests, tutorial, mobile UI, analytics (E8, E11, E12).
- Week 7: Game passes and products, icon, thumbnails, trailer, 20 clips, private test (E10, E13).
- Week 8: Maturity questionnaire, go public, daily clips, bug fixes. Start v1.1.

(The market research, publishing, DevEx and growth sections of the original plan are kept in the conversation; this file keeps the parts the code depends on.)
