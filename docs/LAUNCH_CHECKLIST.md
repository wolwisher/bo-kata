# Launch checklist (owner's tasks)

These steps need your Roblox account, so code can't do them. Each says where the result goes.

## Before testing with friends
- [ ] Turn on 2-Step Verification (Roblox Settings → Security) and finish ID verification.
- [ ] File → Publish to Roblox. Keep it **Private** while testing.
- [ ] Game Settings → Security → **Enable Studio Access to API Services**, so saving works in Studio.
  (Without it, ProfileStore uses a test copy that's wiped when you stop.)
- [ ] Creator Hub → your game → Places → set **Max players to 20** (one per rooftop).

## Monetization (E10)
Create each item in Creator Hub → your game → Monetization, then paste its ID into
`src/shared/Config.luau` → `Config.Monetization`. Items with `Id = 0` stay hidden.

| Config key | Type | Suggested price |
|---|---|---|
| `Passes.DoubleCoins` | Game pass | 199 |
| `Passes.VIPRooftop` | Game pass | 299 |
| `Passes.ExtraKiteSlots` | Game pass | 99 (leave at 0 until kite slots exist) |
| `Products.CoinsSmall` | Developer product | 49 |
| `Products.CoinsMedium` | Developer product | 199 |
| `Products.CoinsLarge` | Developer product | 499 |
| `Products.InstantRelaunch` | Developer product | 25 |
| `RewardedAd.ProductId` | Developer product used as the ad reward (E10-3) | lowest price; it is given free after a watched ad. Rewarded ads also need the game to be eligible for ads in Creator Hub (Monetization → Ads) |
| `FestivalPass.SubscriptionId` | Subscription (E10-4), id looks like `EXP-...` | monthly price of your choice; perks: daily 150 coins + capsule |

Then rebuild (`rojo build default.project.json -o BoKata.rbxlx`) or re-sync with the Rojo plugin, and publish.

## Leaderboard and data in Studio
Turn on Game Settings → Security → Enable Studio Access to API Services, or saving and the weekly board won't work in Studio.

## Store page (E13-1)
- [ ] 512×512 icon, three 1920×1080 thumbnails, a 30 s trailer.
- [ ] Title, description with keywords (kite, kite fight, Basant, collect), genre, devices (phone, tablet, PC, console).
- [ ] Search Roblox for "Bo Kata" first. If it's taken, use Patang Wars or Kite Kingdom.

## Audience
- [ ] Creator Dashboard → Audience → Maturity & Compliance questionnaire (aim: Minimal or Mild).
- [ ] Optional: all-ages access (Creator Hub → Audience Reach).

## Sounds
- [ ] `Config.Effects.CutSoundId` uses a built-in placeholder. Swap in a Creator Store "Bo kata!" shout or cheer.

## Soft launch
- [ ] Test with Start Server + 3–4 players (fights, looting), and the phone emulator.
- [ ] Private test with 10–20 friends, then go Public and watch retention for 3–5 days.
