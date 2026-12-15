--!strict
-- Bo Kata! — every tunable number lives here. Server and client both read this module,
-- but only the server uses the physics values; the client uses UI and input values.
-- Units: studs, seconds, studs/s, studs/s² (accelerations are per unit of kite mass,
-- so changing the kite's size or density does not change how it flies).

local Config = {}

Config.Wind = {
	-- How often the wind picks a new direction and speed (E1-3: every 2–4 minutes).
	MinChangeInterval = 60, -- shifts every 1-2 minutes (was 2-4) so steering matters more
	MaxChangeInterval = 120,

	-- Base wind speed range at rooftop height.
	MinSpeed = 18,
	MaxSpeed = 40,
	StartSpeed = 26,

	-- The new direction is within this many degrees of the old one, so changes feel natural.
	MaxDirectionChangeDeg = 135,

	-- Seconds to blend from the old wind to the new one.
	TransitionTime = 8,

	-- Small gusts on top of the base wind: ±fraction of speed, and how fast they wobble (Hz).
	GustAmplitude = 0.12,
	GustFrequency = 0.15,

	-- Wind gets stronger with height above ReferenceHeight: +fraction per 100 studs.
	ReferenceHeight = 41,
	HeightGainPer100Studs = 0.25,
	MaxHeightMultiplier = 1.6,

	-- How often (seconds) the server writes the current wind into attributes for clients' UI.
	ReplicateInterval = 0.25,
}

-- Aandhi (storm) rounds, E9-1: sometimes a wind change brings a storm with double rewards.
Config.Storm = {
	ChancePerWindChange = 0.15,
	Duration = 75, -- seconds
	SpeedMultiplier = 1.5,
	GustMultiplier = 3,
	RewardMultiplier = 2, -- coins and XP during the storm
	SkyTint = Color3.fromRGB(120, 95, 70), -- clients tint the sky toward this
}

Config.Kite = {
	-- Template in ReplicatedStorage.KiteModels. Its shape, attachments and tail come from the model.
	-- The face must point along LookVector (thin along Z).
	ModelName = "Diamond",
	Density = 0.08,
	Friction = 0.3,
	Elasticity = 0.2,

	-- Aerodynamics (accelerations, multiplied by kite mass on the server).
	LiftCoefficient = 0.7, -- lift accel = Cl * relativeWindSpeed²
	DragCoefficient = 0.15, -- drag accel = Cd * relativeWindSpeed²
	PullLiftBonus = 1.8, -- lift multiplier while the player is pulling (khech)
	MaxAeroAccel = 700, -- cap on total aero acceleration
	MinRelativeWind = 1, -- below this relative wind speed, no aero force

	-- Wind window: full lift up to FullLiftElevationDeg above the player, falling to zero
	-- at WindowEdgeElevationDeg, so the kite settles at an angle instead of straight overhead.
	FullLiftElevationDeg = 40,
	WindowEdgeElevationDeg = 78,
	-- While pulling, the window edge widens so a pull visibly climbs the kite (E1-2).
	WindowEdgeWhilePullingDeg = 88,

	-- Orientation: the face points into the wind, pitched back by the angle of attack.
	AngleOfAttackDeg = 22,
	DiamondRollDeg = 45,
	AlignMaxTorque = 200,
	AlignResponsiveness = 18,

	-- Below this world height the kite counts as crashed.
	CrashHeight = 2,
	-- Seconds the crashed kite stays visible before it is removed.
	CrashCleanupDelay = 2,
}

Config.Line = {
	MinLength = 6,
	MaxLength = 260,
	ReelInSpeed = 6, -- studs/s while holding pull (slow, so a pull climbs instead of just shortening)
	LetOutSpeed = 12, -- studs/s while released (only while the line is taut, see below)
	-- Released line pays out only while it is taut (within TautTolerance studs of its length)
	-- and the kite is at least MinLetOutElevationDeg above the hand. A sinking kite stops
	-- getting line, so it climbs back on a taut string instead of drifting slack to the ground.
	TautTolerance = 0.5,
	MinLetOutElevationDeg = 25,
	WinchForce = 4000,
	WinchResponsiveness = 45,

	-- Beam look.
	Width = 0.07,
	Color = Color3.fromRGB(245, 245, 235),
	Segments = 12,
}

Config.Launch = {
	ZoneTag = "LaunchZone",
	-- How far outside the zone's footprint (studs) still counts as inside.
	ZoneMargin = 1,
	-- How high above the zone surface the player may be and still launch.
	MaxHeightAboveZone = 8,
	-- Spawn point relative to the player's hand.
	SpawnHeight = 4,
	SpawnDownwind = 3,
	-- Launch toss.
	UpSpeed = 22,
	DownwindSpeed = 6,
	-- The line starts taut, and lift is boosted for the first BoostTime seconds (like a tug),
	-- so the kite rises from the roof within 3 s even in the weakest wind (E1-1).
	BoostTime = 3,
	BoostLiftMultiplier = 1.8,
	-- Seconds after a kite is removed before the same player can launch again.
	Cooldown = 1.5,
	-- Seconds the "stand on the pad" message stays up after a launch outside the zone.
	NotInZoneMessageTime = 2,
}

-- Steering (sideways across the wind). Input is -1..1 from the client; the server applies it.
Config.Steer = {
	MaxAccel = 140, -- studs/s² sideways at full steer
	Deadzone = 0.05,
	BankDeg = 25, -- how far the kite rolls into a turn (looks only)
}

-- Strings (dor). Made-up names only, never real glass or metal string.
-- Sharpness multiplies the damage you deal in a pech; Health is how much your string can take.
Config.Strings = {
	Default = "PlainDor",
	List = {
		PlainDor = { DisplayName = "Plain Dor", Sharpness = 1.0, Health = 100, Color = Color3.fromRGB(245, 245, 235), Price = 0, Level = 1 },
		MangoDor = { DisplayName = "Mango Dor", Sharpness = 1.15, Health = 110, Color = Color3.fromRGB(255, 190, 40), Price = 400, Level = 3 },
		ThunderDor = { DisplayName = "Thunder Dor", Sharpness = 1.3, Health = 125, Color = Color3.fromRGB(120, 170, 255), Price = 1200, Level = 6 },
		-- One-round string from the Instant Relaunch developer product; never sold for coins.
		StormDor = { DisplayName = "Storm Dor", Sharpness = 1.5, Health = 140, Color = Color3.fromRGB(170, 120, 255), Price = 0, Level = 1, NotForSale = true },
	} :: { [string]: { DisplayName: string, Sharpness: number, Health: number, Color: Color3, Price: number, Level: number, NotForSale: boolean? } },
	Order = { "PlainDor", "MangoDor", "ThunderDor" },
}

-- E4-5 kite tails (dum): a cosmetic ribbon behind every kite you fly. Colors run from the kite to the tip;
-- "Default" uses the kite's own accent colour. Glow makes the tail shine. Bought and equipped in the shop.
Config.Tails = {
	Default = "Default",
	Order = { "Default", "Saffron", "Tricolour", "Peacock", "Firefly" },
	List = {
		Default = { DisplayName = "Kite Colour Tail", Price = 0, Level = 1, Colors = {} },
		Saffron = { DisplayName = "Saffron Tail", Price = 250, Level = 2, Colors = { Color3.fromRGB(255, 140, 30), Color3.fromRGB(255, 215, 90) } },
		Tricolour = { DisplayName = "Tricolour Tail", Price = 600, Level = 5,
			Colors = { Color3.fromRGB(255, 153, 51), Color3.fromRGB(255, 255, 255), Color3.fromRGB(19, 136, 8) } },
		Peacock = { DisplayName = "Peacock Tail", Price = 1000, Level = 8,
			Colors = { Color3.fromRGB(20, 90, 160), Color3.fromRGB(20, 160, 150), Color3.fromRGB(120, 200, 70) } },
		Firefly = { DisplayName = "Firefly Tail", Price = 1800, Level = 12, Glow = true,
			Colors = { Color3.fromRGB(230, 255, 120), Color3.fromRGB(255, 240, 160) } },
	} :: { [string]: { DisplayName: string, Price: number, Level: number, Colors: { Color3 }, Glow: boolean? } },
}

-- Rarity tiers, E5-1. Each tier adds its own look to kites of that tier (see KiteService.applyRarity).
Config.Rarities = {
	Order = { "Common", "Rare", "Epic", "Legendary", "Mythic" },
	List = {
		Common = { Color = Color3.fromRGB(200, 200, 200), TailLifetime = 0.6 },
		Rare = { Color = Color3.fromRGB(80, 160, 255), TailLifetime = 1.0 },
		Epic = { Color = Color3.fromRGB(190, 90, 255), TailLifetime = 1.2, Glow = true },
		Legendary = { Color = Color3.fromRGB(255, 190, 40), TailLifetime = 1.4, Glow = true, Sparkles = true },
		Mythic = { Color = Color3.fromRGB(255, 70, 110), TailLifetime = 1.8, Glow = true, Sparkles = true, Rainbow = true, Flame = true },
	} :: { [string]: { Color: Color3, TailLifetime: number, Glow: boolean?, Sparkles: boolean?, Rainbow: boolean?, Flame: boolean? } },
}

-- Kite catalogue, E5-1 / E5-2. Price = coins in the shop; nil = not sold (loot or later capsules only).
-- The starter kite is unlimited, so a player always has a spare (E2-4).
Config.Kites = {
	Starter = "PlainPatang",
	Order = {
		"PlainPatang", "MangoGuddi", "SkyTukkal",
		"RoseChand", "ParrotPatang", "NightTara",
		"PeacockGuddi", "SunsetShera",
		"GoldenBasant", "ThunderBaaz",
		"AandhiDragon", "PhoenixBasant",
		"MeghMalhar",
		"NeonChakri", "MehndiPatang", "GalaxyGuddi", "ShahiTaj",
	},
	List = {
		PlainPatang = { DisplayName = "Plain Patang", Rarity = "Common", Color = Color3.fromRGB(235, 64, 52), Accent = Color3.fromRGB(255, 255, 255), Price = 0 },
		MangoGuddi = { DisplayName = "Mango Guddi", Rarity = "Common", Color = Color3.fromRGB(255, 196, 0), Accent = Color3.fromRGB(46, 160, 67), Price = 150 },
		SkyTukkal = { DisplayName = "Sky Tukkal", Rarity = "Common", Color = Color3.fromRGB(80, 180, 255), Accent = Color3.fromRGB(255, 255, 255), Price = 150 },
		RoseChand = { DisplayName = "Rose Chand", Rarity = "Rare", Color = Color3.fromRGB(255, 105, 160), Accent = Color3.fromRGB(255, 240, 200), Price = 450 },
		ParrotPatang = { DisplayName = "Parrot Patang", Rarity = "Rare", Color = Color3.fromRGB(40, 200, 90), Accent = Color3.fromRGB(255, 60, 60), Price = 450 },
		NightTara = { DisplayName = "Night Tara", Rarity = "Rare", Color = Color3.fromRGB(30, 40, 110), Accent = Color3.fromRGB(255, 240, 120), Price = nil },
		PeacockGuddi = { DisplayName = "Peacock Guddi", Rarity = "Epic", Color = Color3.fromRGB(0, 140, 160), Accent = Color3.fromRGB(120, 60, 200), Price = 1500 },
		SunsetShera = { DisplayName = "Sunset Shera", Rarity = "Epic", Color = Color3.fromRGB(255, 120, 40), Accent = Color3.fromRGB(150, 30, 120), Price = nil },
		GoldenBasant = { DisplayName = "Golden Basant", Rarity = "Legendary", Color = Color3.fromRGB(255, 205, 50), Accent = Color3.fromRGB(255, 255, 220), Price = 5000 },
		ThunderBaaz = { DisplayName = "Thunder Baaz", Rarity = "Legendary", Color = Color3.fromRGB(70, 90, 220), Accent = Color3.fromRGB(180, 230, 255), Price = nil },
		AandhiDragon = { DisplayName = "Aandhi Dragon", Rarity = "Mythic", Color = Color3.fromRGB(120, 20, 40), Accent = Color3.fromRGB(255, 120, 30), Price = nil },
		PhoenixBasant = { DisplayName = "Phoenix Basant", Rarity = "Mythic", Color = Color3.fromRGB(255, 80, 20), Accent = Color3.fromRGB(255, 220, 60), Price = nil },
		-- E14-6 Patang Pass reward: not in the shop, capsules or collection sets
		MeghMalhar = { DisplayName = "Megh Malhar", Rarity = "Epic", Color = Color3.fromRGB(70, 90, 140), Accent = Color3.fromRGB(170, 220, 255), Price = nil, PassOnly = true },
		-- New designs (December update)
		NeonChakri = { DisplayName = "Neon Chakri", Rarity = "Rare", Color = Color3.fromRGB(20, 240, 200), Accent = Color3.fromRGB(255, 40, 160), Price = 600 },
		MehndiPatang = { DisplayName = "Mehndi Patang", Rarity = "Epic", Color = Color3.fromRGB(150, 70, 30), Accent = Color3.fromRGB(255, 170, 60), Price = 1800 },
		GalaxyGuddi = { DisplayName = "Galaxy Guddi", Rarity = "Epic", Color = Color3.fromRGB(60, 20, 120), Accent = Color3.fromRGB(120, 220, 255), Price = nil },
		ShahiTaj = { DisplayName = "Shahi Taj", Rarity = "Legendary", Color = Color3.fromRGB(250, 245, 235), Accent = Color3.fromRGB(230, 170, 30), Price = 6000 },
	} :: { [string]: { DisplayName: string, Rarity: string, Color: Color3, Accent: Color3, Price: number?, PassOnly: boolean? } },
}

-- Coins, E4-1. Every payout lives here.
Config.Economy = {
	StartingCoins = 100,
	CutReward = 25, -- for cutting a rival's kite
	LootReward = 15, -- for grabbing a loose kite
	FlightReward = 5, -- every FlightRewardEverySeconds of flying
	FlightRewardEverySeconds = 60,
	-- A cut kite is lost by its owner; if nobody loots it before it disappears, it goes back to them.
	LooseReturnsToOwner = true,
}

-- Levels, E8-1. XP needed to go from level n to n+1 = BaseXP + PerLevelXP * (n - 1).
-- Strings unlock at the Level set in Config.Strings.
Config.Levels = {
	BaseXP = 100,
	PerLevelXP = 60,
	MaxLevel = 50,
	CutXP = 40,
	LootXP = 25,
	FlightXP = 10, -- every Config.Economy.FlightRewardEverySeconds of flying
	LaunchXP = 2,
}

-- Daily quests, E8-2. Three per player per UTC day, reset at 00:00 UTC.
-- Stat names match what the server counts: Cuts, Loots, FlightMinutes, Pechs, Launches.
Config.Quests = {
	PerDay = 3,
	CheckInterval = 30, -- seconds between "has the UTC day changed?" checks
	Pool = {
		{ Id = "Cut2", Text = "Cut 2 kites", Stat = "Cuts", Goal = 2, Coins = 60, XP = 60 },
		{ Id = "Cut5", Text = "Cut 5 kites", Stat = "Cuts", Goal = 5, Coins = 150, XP = 150 },
		{ Id = "Loot2", Text = "Loot 2 kites", Stat = "Loots", Goal = 2, Coins = 50, XP = 50 },
		{ Id = "Loot4", Text = "Loot 4 kites", Stat = "Loots", Goal = 4, Coins = 110, XP = 110 },
		{ Id = "Fly5", Text = "Fly for 5 minutes", Stat = "FlightMinutes", Goal = 5, Coins = 40, XP = 40 },
		{ Id = "Fly15", Text = "Fly for 15 minutes", Stat = "FlightMinutes", Goal = 15, Coins = 100, XP = 100 },
		{ Id = "Pech3", Text = "Start 3 pechs", Stat = "Pechs", Goal = 3, Coins = 45, XP = 45 },
		{ Id = "Launch5", Text = "Launch 5 times", Stat = "Launches", Goal = 5, Coins = 30, XP = 30 },
	} :: { { Id: string, Text: string, Stat: string, Goal: number, Coins: number, XP: number } },
}

-- Capsules, E5-3: free from daily quests. Odds are shown before opening.
-- Weights are per rarity tier; the kite inside is picked evenly from that tier.
Config.Capsules = {
	PerQuest = 1, -- capsules for each completed daily quest
	Odds = { Common = 60, Rare = 25, Epic = 10, Legendary = 4, Mythic = 1 } :: { [string]: number },
	OpenCooldown = 1,
}

-- Tutorial, E11-1: a ~60 s guided first flight with a skip button. Reward paid once.
Config.Tutorial = {
	RewardCoins = 50,
	InfoStepSeconds = 7, -- how long the read-only steps stay up
	PullSecondsNeeded = 1.5,
}

-- Monetization, E10-1 / E10-2. Create the passes and products in Creator Hub → Monetization,
-- then paste their IDs here. Anything with Id = 0 is switched off and hidden.
Config.Monetization = {
	Passes = {
		DoubleCoins = { Id = 0, DisplayName = "2x Coins", Robux = 199, Description = "Double coins from flying, cuts, loots and quests" },
		VIPRooftop = { Id = 0, DisplayName = "VIP Rooftop", Robux = 299, Description = "The tallest rooftop and a gold string" },
		-- Kites are unlimited for now, so this pass has nothing to unlock yet. Keep Id = 0 until slots exist.
		ExtraKiteSlots = { Id = 0, DisplayName = "Extra Kite Slots", Robux = 99, Description = "More kite slots" },
	} :: { [string]: { Id: number, DisplayName: string, Robux: number, Description: string } },
	PassOrder = { "DoubleCoins", "VIPRooftop", "ExtraKiteSlots" },
	Products = {
		CoinsSmall = { Id = 0, DisplayName = "Coin Pouch", Robux = 49, Coins = 500 },
		CoinsMedium = { Id = 0, DisplayName = "Coin Bag", Robux = 199, Coins = 2500 },
		CoinsLarge = { Id = 0, DisplayName = "Coin Chest", Robux = 499, Coins = 7000 },
		InstantRelaunch = { Id = 0, DisplayName = "Instant Relaunch + Storm Dor", Robux = 25, Coins = 0 },
	} :: { [string]: { Id: number, DisplayName: string, Robux: number, Coins: number } },
	ProductOrder = { "CoinsSmall", "CoinsMedium", "CoinsLarge", "InstantRelaunch" },
	CoinMultiplier = 2, -- for DoubleCoins (gameplay coins only, not purchased coins)
	VIPStringColor = Color3.fromRGB(255, 205, 50),
	OneRoundString = "StormDor",
	ReceiptHistory = 50, -- purchase ids remembered per player to never grant twice
	SaveWaitSeconds = 10, -- how long ProcessReceipt waits for the save before retrying later
	-- E10-3: an optional rewarded video ad gives a kite capsule, a few times a day. Roblox pays the reward
	-- through a developer product (ProcessReceipt). Make a free/cheap product for it and put its id here.
	RewardedAd = { ProductId = 0, DailyCap = 3, Capsules = 1 },
	-- E10-4: monthly Festival Pass subscription. While active: a daily gift (coins + capsule, once per UTC day)
	-- and a festival tag on your rooftop sign. Create the subscription in Creator Hub and paste its id ("EXP-...").
	FestivalPass = {
		SubscriptionId = "",
		DisplayName = "Festival Pass",
		Description = "Monthly: daily gift of 150 coins + a kite capsule",
		PriceText = "Monthly",
		DailyCoins = 150,
		DailyCapsules = 1,
		RecheckSeconds = 60, -- how often subscribers are checked for a new UTC day
	},
}

-- Saving, E4-3 (ProfileStore). Saves on leave and every AutoSaveSeconds.
Config.Data = {
	StoreName = "BoKataPlayerData_v1",
	AutoSaveSeconds = 120,
	KeyPrefix = "Player_",
}

-- Shop requests, E4-2.
-- E8-3: the player list shows Cuts and Level (server board). A weekly global board of most cuts
-- stands at the south edge of the city. Weeks start Monday 00:00 UTC.
Config.Leaderboard = {
	StoreName = "BoKataWeeklyCuts_v1", -- one OrderedDataStore per week: StoreName .. "_W" .. week number
	FlushSeconds = 60, -- cuts are added to the global store in batches this often
	RefreshSeconds = 120, -- how often the board re-reads the top rows
	Rows = 10,
	BoardName = "CutsBoard", -- Part inside Workspace.City
}

-- E9-2: Basant night, once a week. Night sky, glowing kites and fireworks. Every cut and loot in a server fills a
-- shared goal bar; when it fills, everyone in that server gets the reward (once per player per week).
Config.Basant = {
	WeekDay = 5, -- days after Monday (5 = Saturday)
	StartHourUtc = 15, -- 15:00 UTC = 20:30 in India, 20:00 in Pakistan
	DurationMinutes = 60,
	Goal = 40, -- cuts + loots by everyone in the server
	CutPoints = 1,
	LootPoints = 1,
	RewardCoins = 300,
	RewardCapsules = 1,
	ClockTime = 20.5, -- night lighting while the event runs
	KiteLightRange = 14,
	KiteLightBrightness = 2,
	FireworkEverySeconds = 2.5, -- client-only effect
	FireworkHeight = { 70, 120 },
	FireworkSpread = 160,
	DebugDurationMinutes = 5, -- length when started with ServerStorage.Debug.ForceBasant
}

-- E7-1: friends in the same server team up automatically and can't cut each other.
Config.Teams = {
	Enabled = true,
	MaxSize = 4,
}

-- E7-2: 1v1 duels. Invite from the DUEL menu; if accepted, both players go to the duel ring and the first
-- cut wins. Duel cuts don't take the kite, and don't count for quests or the leaderboard.
Config.Duel = {
	Seconds = 90,
	InviteSeconds = 15,
	ChallengeCooldown = 10, -- per challenger
	WinCoins = 60,
	WinXP = 50,
	PadFolder = "DuelRing", -- Workspace.City.DuelRing.DuelPad1 / DuelPad2
	SpawnHeightAbovePad = 4,
	FallLossDepth = 10, -- studs below your pad = you fell off and lose
	RematchSeconds = 12, -- E7-4: after a duel both players can ask for a rematch; both must say yes
}

-- E6-2: decor on your rooftop. The roof is a Grid x Grid board of Cell-stud cells around its centre;
-- cells near the launch pad, the ladder top and the zip-line post are kept clear. Placements save with your data.
Config.Decor = {
	Cell = 4,
	Grid = 7, -- cells per side (cell coordinates 1..Grid)
	PadClear = 8, -- cells whose centre is closer than this (studs, on both axes) to the roof centre are blocked
	BlockedCells = { "2,1", "3,1", "7,7" }, -- ladder top (-Z edge, x = -6) and zip-line post (+X/+Z corner)
	MaxPlaced = 16,
	Items = {
		Plant = { DisplayName = "Tulsi Pot", Price = 80, Color = Color3.fromRGB(70, 160, 70) },
		Lantern = { DisplayName = "Lantern", Price = 120, Color = Color3.fromRGB(255, 190, 80) },
		Flag = { DisplayName = "Rooftop Flag", Price = 200, Color = Color3.fromRGB(255, 120, 60) },
		KiteStand = { DisplayName = "Kite Stand", Price = 250, Color = Color3.fromRGB(150, 110, 70) },
		Charpai = { DisplayName = "Charpai", Price = 300, Color = Color3.fromRGB(190, 150, 100) },
		Speaker = { DisplayName = "Dhol Speaker", Price = 350, Color = Color3.fromRGB(60, 60, 70) },
		Canopy = { DisplayName = "Shamiana Canopy", Price = 500, Color = Color3.fromRGB(220, 60, 90) },
	} :: { [string]: { DisplayName: string, Price: number, Color: Color3 } },
	Order = { "Plant", "Lantern", "Flag", "KiteStand", "Charpai", "Speaker", "Canopy" },
}

Config.Shop = {
	RequestCooldown = 0.25, -- seconds between requests per player
	FeaturedDiscount = 0.25, -- E4-4 kite of the day: this much off one shop kite each UTC day
}

-- Pech (string fight), E2-1 and E2-2.
-- Pulling (khech) deals PullDamage per second scaled by your grip; grip drains while you pull
-- and recovers while you let out (dheel), which still deals LetOutDamage. Short, well-timed
-- pulls beat holding the button. Damage is multiplied by your string's Sharpness.
Config.Pech = {
	CheckInterval = 0.1, -- seconds between string-crossing checks
	CrossDistance = 1.2, -- strings closer than this (studs) are crossed
	MinDistanceFromHand = 8, -- ignore crossings this close to either player's hand
	PullDamage = 40,
	LetOutDamage = 10,
	GripDrainPerSecond = 0.6,
	GripRecoverPerSecond = 0.45,
	MaxDuration = 12, -- then the string with less health left is cut; a tie ends with no cut
	PairCooldown = 3, -- seconds before the same two players can start another pech
	AttributeInterval = 0.1, -- how often fight bars are written to attributes
}

-- Cut kites, E2-3 (drift) and the start of E3-1 (slow fall with a marker everyone sees).
Config.Loose = {
	FallSpeed = 7, -- studs/s downward
	WindDriftFraction = 0.35, -- fraction of the wind it drifts with
	Responsiveness = 2, -- how quickly it settles into that drift (1/s)
	TumbleSpeed = 1.5, -- rad/s spin when cut
	Lifetime = 120, -- seconds before an unclaimed loose kite is removed (it can fall from ~260 studs)
	LandRayLength = 2, -- it lands on the first roof or street within this distance below it
	MarkerMaxDistance = 1500,
}

-- Looting, E3-2: first claim wins, checked on the server.
Config.Loot = {
	PromptDistance = 10, -- ProximityPrompt range (studs)
	HoldDuration = 0.2,
	ServerDistanceSlack = 4, -- extra studs the server allows, for lag
	-- Not E / ButtonX: those launch and land.
	KeyboardKey = Enum.KeyCode.G,
	GamepadKey = Enum.KeyCode.ButtonY,
}

-- Rooftops, E6-1: every player gets a free rooftop on join and launches from its pad.
Config.Rooftop = {
	Tag = "Rooftop", -- roof parts, with a RooftopId attribute
	LaunchFromOwnRoofOnly = true,
	SpawnHeightAboveRoof = 4,
	SignHeight = 9, -- owner name sign above the pad
}

-- Zip lines, E3-3 (parts tagged ZipLine with Start/End attributes; ridden on the client).
Config.ZipLine = {
	Tag = "ZipLine",
	Speed = 50, -- studs/s
	DropAtEnd = 3, -- studs below the cable end where the rider is released
}

Config.Respawn = {
	-- Seconds after your kite is cut before you can launch a spare (E2-4: within 5 s).
	AfterCut = 3,
}

Config.Effects = {
	CutSoundId = "rbxasset://sounds/swordslash.wav", -- swap for a Creator Store sound when you have one
	CutSoundVolume = 1,
	BannerTime = 2.5,
	ShakeTime = 0.6,
	ShakeMagnitude = 0.6,
}

-- E11-3 settings, saved per player. Defaults are all on. Music plays Config.Music.Id (0 = no music yet).
Config.Settings = {
	Order = { "Music", "Sounds", "Shake", "Effects" },
	Defaults = { Music = true, Sounds = true, Shake = true, Effects = true } :: { [string]: boolean },
	Labels = {
		Music = "Music",
		Sounds = "Sound effects",
		Shake = "Camera shake",
		Effects = "Kite trails and glow",
	} :: { [string]: string },
}
-- E14-1 daily login streak: coins grow each day of a 7-day week; day 7 also gives a capsule.
-- Missing a UTC day starts the streak again at day 1. Paid on join and at 00:00 UTC for players online.
Config.Daily = {
	BaseCoins = 50, -- day 1
	PerDay = 25, -- extra coins for each later day of the week (day 7 = 200)
	WeekDays = 7,
	CapsuleDay = 7, -- this day of each week also gives capsules
	Capsules = 1,
	ShowSeconds = 12, -- the calendar closes itself after this long
}

-- E15-1 sky charms: glowing pickups that appear near flying kites. Fly your kite through one (any kite can
-- take it: race!) for coins, XP or, rarely, a capsule.
Config.Charms = {
	Every = 10, -- seconds between spawns while someone is flying
	Max = 4, -- at once
	Lifetime = 25,
	Radius = 8, -- kite centre within this many studs collects it
	Distance = { Min = 18, Max = 40 }, -- from the kite it spawns near, sideways
	Height = { Min = -8, Max = 14 }, -- from that kite's height
	MinY = 30, -- never lower than this (above the rooftops)
	Order = { "Coins", "XP", "Capsule" },
	Weights = { Coins = 60, XP = 35, Capsule = 5 } :: { [string]: number },
	Kinds = {
		Coins = { Icon = "💰", Color = Color3.fromRGB(255, 205, 60), Coins = 15, XP = 0, Capsules = 0 },
		XP = { Icon = "⭐", Color = Color3.fromRGB(110, 190, 255), Coins = 0, XP = 30, Capsules = 0 },
		Capsule = { Icon = "🎁", Color = Color3.fromRGB(255, 120, 200), Coins = 0, XP = 0, Capsules = 1 },
	} :: { [string]: { Icon: string, Color: Color3, Coins: number, XP: number, Capsules: number } },
}

-- E15-3 pigeon flocks: every Every (+ up to EveryJitter) seconds while someone flies, Birds pigeons cross the
-- sky through a flying kite's height at Speed. A kite within Radius of the flock wobbles for WobbleSeconds.
Config.Flocks = {
	Every = 35,
	EveryJitter = 20,
	Birds = 7,
	Speed = 28,
	Distance = 140, -- the flock starts this far from its target kite and flies twice as far
	HeightJitter = 6,
	MinY = 30,
	Radius = 9,
	WobbleSeconds = 2.5,
	WobbleAccel = 70,
}

-- E14-6 Patang Pass: a 4-week season (starts Monday 00:00 UTC). All XP you earn also fills 20 tiers that pay
-- at once. The last tier is a kite you can't get anywhere else (coins instead if you already have one).
Config.Pass = {
	Weeks = 4,
	TierXP = 200,
	DuplicateCoins = 1000,
	Tiers = {
		{ Coins = 50 }, { Coins = 60 }, { Coins = 70 }, { Coins = 80 }, { Capsules = 1 },
		{ Coins = 90 }, { Coins = 100 }, { Coins = 110 }, { Coins = 120 }, { Capsules = 2 },
		{ Coins = 130 }, { Coins = 140 }, { Coins = 150 }, { Coins = 160 }, { Capsules = 2 },
		{ Coins = 180 }, { Coins = 200 }, { Coins = 220 }, { Coins = 250 }, { Kite = "MeghMalhar" },
	} :: { { Coins: number?, Capsules: number?, Kite: string? } },
}

-- E7-3 (first step) kite gifts: give a copy of a kite you own to another player on the server.
-- Not the starter kite. Limits stop alt accounts from funnelling kites.
Config.Gifts = {
	PerDay = 5, -- gifts a player can send per UTC day
	MinLevel = 3, -- both giver and receiver
	Cooldown = 3, -- seconds between gifts
}

-- E6-3 roof likes: a ❤ prompt on every owned rooftop. Each player can like a rooftop once per UTC day and
-- PerDay rooftops a day; the owner gets Coins per like (up to CoinsPerDay) and the count shows on their sign.
Config.Likes = {
	PerDay = 10,
	Coins = 5,
	CoinsPerDay = 50,
	PromptDistance = 22,
	KeyboardKey = Enum.KeyCode.H,
	HoldSeconds = 0.3,
}

-- E14-5 collection sets: own every kite of a rarity (all at the same time) for a one-time reward.
-- Losing a kite later doesn't take the reward back.
Config.Collections = {
	Rewards = {
		Common = { Coins = 200, Capsules = 0 },
		Rare = { Coins = 600, Capsules = 1 },
		Epic = { Coins = 1500, Capsules = 1 },
		Legendary = { Coins = 4000, Capsules = 2 },
		Mythic = { Coins = 10000, Capsules = 3 },
	} :: { [string]: { Coins: number, Capsules: number } },
}

-- E14-4 cut streaks: cuts in a row without being cut. From the 2nd cut each one pays bonus coins; from
-- AnnounceFrom the whole server hears about it and the rooftop sign shows 🔥N. Getting cut ends it.
-- Duel cuts don't count.
Config.CutStreak = {
	From = 2, -- first streak cut that pays a bonus
	PerCut = 10, -- bonus grows by this per cut
	MaxBonus = 60,
	AnnounceFrom = 3,
}

-- E15-2 kite tricks: LOOP spins the kite for Seconds and cuts its lift to LiftFactor, so a loop too
-- low can crash it. A loop that ends safely pays coins; loops within ComboWindow of the last one build a
-- combo. Coins per minute are capped so loops can't out-earn fighting.
-- Pull combo (khech combo): quick tugs on PULL in a row. A tug is a press held MinTug..MaxTug seconds;
-- the next tug must come within Window seconds. Each step adds LiftPerStep extra lift, up to MaxCombo.
-- No coins, so it cannot be farmed; it just makes the kite climb and dive faster in fights.
Config.PullCombo = {
	MinTug = 0.08,
	MaxTug = 0.6,
	Window = 1.0,
	MaxCombo = 5,
	LiftPerStep = 0.12,
}

Config.Tricks = {
	Seconds = 1.1,
	Cooldown = 2.5,
	MinHeight = 18, -- studs the kite must be above your hand to start a loop
	LiftFactor = 0.45,
	Coins = 2,
	PerCombo = 1,
	MaxCoins = 8,
	ComboWindow = 6,
	MaxCoinsPerMinute = 40,
	ComboAnnounceFrom = 5, -- tell the server about long combos
}

-- E14-2 achievements: one-time rewards for lifetime milestones. Stat is a key of the saved Stats
-- (Cuts, Loots, Launches, Pechs, FlightSeconds, BestCutStreak, Charms, Tricks, BestCombo, Likes) or LoginStreak (the daily streak, E14-1).
Config.Achievements = {
	Order = {
		"FirstCut", "SkySniper", "Ustaad",
		"KiteCatcher", "RooftopRaider",
		"UpAndAway", "SkyRegular",
		"Tangled", "PechMaster",
		"Breezy", "CloudWalker", "SkyLegend",
		"Regular", "OnFire", "CharmChaser",
		"LoopTheLoop", "Acrobat", "Showboat",
		"CrowdPleaser",
	},
	List = {
		FirstCut = { Name = "Bo Kata!", Text = "Cut your first kite", Stat = "Cuts", Goal = 1, Coins = 50, Capsules = 0 },
		SkySniper = { Name = "Sky Sniper", Text = "Cut 25 kites", Stat = "Cuts", Goal = 25, Coins = 250, Capsules = 0 },
		Ustaad = { Name = "Ustaad", Text = "Cut 100 kites", Stat = "Cuts", Goal = 100, Coins = 1000, Capsules = 1 },
		KiteCatcher = { Name = "Kite Catcher", Text = "Loot a loose kite", Stat = "Loots", Goal = 1, Coins = 50, Capsules = 0 },
		RooftopRaider = { Name = "Rooftop Raider", Text = "Loot 25 kites", Stat = "Loots", Goal = 25, Coins = 300, Capsules = 0 },
		UpAndAway = { Name = "Up and Away", Text = "Launch 10 times", Stat = "Launches", Goal = 10, Coins = 100, Capsules = 0 },
		SkyRegular = { Name = "Sky Regular", Text = "Launch 100 times", Stat = "Launches", Goal = 100, Coins = 500, Capsules = 0 },
		Tangled = { Name = "Tangled", Text = "Start 10 pech fights", Stat = "Pechs", Goal = 10, Coins = 100, Capsules = 0 },
		PechMaster = { Name = "Pech Master", Text = "Start 100 pech fights", Stat = "Pechs", Goal = 100, Coins = 600, Capsules = 0 },
		Breezy = { Name = "Breezy", Text = "Fly for 10 minutes", Stat = "FlightSeconds", Goal = 600, Coins = 100, Capsules = 0 },
		CloudWalker = { Name = "Cloud Walker", Text = "Fly for 1 hour", Stat = "FlightSeconds", Goal = 3600, Coins = 500, Capsules = 0 },
		SkyLegend = { Name = "Sky Legend", Text = "Fly for 10 hours", Stat = "FlightSeconds", Goal = 36000, Coins = 2000, Capsules = 1 },
		Regular = { Name = "Regular", Text = "Reach a 7-day streak", Stat = "LoginStreak", Goal = 7, Coins = 300, Capsules = 0 },
		OnFire = { Name = "On Fire", Text = "Cut 5 kites in a row", Stat = "BestCutStreak", Goal = 5, Coins = 400, Capsules = 1 },
		CharmChaser = { Name = "Charm Chaser", Text = "Catch 50 sky charms", Stat = "Charms", Goal = 50, Coins = 300, Capsules = 1 },
		LoopTheLoop = { Name = "Loop the Loop", Text = "Land your first kite loop", Stat = "Tricks", Goal = 1, Coins = 50, Capsules = 0 },
		Acrobat = { Name = "Acrobat", Text = "Land 250 kite loops", Stat = "Tricks", Goal = 250, Coins = 400, Capsules = 0 },
		CrowdPleaser = { Name = "Crowd Pleaser", Text = "Get 25 likes on your rooftop", Stat = "Likes", Goal = 25, Coins = 300, Capsules = 1 },
		Showboat = { Name = "Showboat", Text = "Reach a x10 loop combo", Stat = "BestCombo", Goal = 10, Coins = 300, Capsules = 1 },
	},
}

Config.Music = { Id = 0, Volume = 0.3 } -- paste a Creator Store audio id (number) for background music

Config.Network = {
	-- Token bucket for client input: refill rate per second and burst size.
	InputRatePerSecond = 30,
	InputBurst = 20,
}

Config.UI = {
	-- Layout lives in StarterGui.HUD (edit it in Studio). Buttons must stay at least 44 px (E11-2).
	PullPressedScale = 0.94,
	PullKeys = { Enum.KeyCode.F, Enum.KeyCode.ButtonR2 },
	PullMouseButton = Enum.UserInputType.MouseButton1,
	LaunchKeys = { Enum.KeyCode.E, Enum.KeyCode.ButtonX },
	TrickKeys = { Enum.KeyCode.R, Enum.KeyCode.DPadUp }, -- E15-2 loop
	SteerLeftKeys = { Enum.KeyCode.Z, Enum.KeyCode.ButtonL1 },
	SteerRightKeys = { Enum.KeyCode.C, Enum.KeyCode.ButtonR1 },
	-- Dragging this many pixels sideways (on the PULL button, or with the mouse held) is full steer.
	DragSteerPixels = 70,
	-- Only send a new steer value when it changes by at least this much.
	SteerSendStep = 0.1,
}

Config.Debug = {
	-- In Studio only: shorten the wind-change interval to this many seconds (nil = off).
	StudioWindIntervalOverride = nil :: number?,
	-- Print wind changes to the output.
	LogWindChanges = true,
}

-- Playtime gifts (PlaytimeService): coins after this many minutes in one visit, plus one favourite reminder.
Config.PlaytimeGifts = {
	Steps = {
		{ Minutes = 5, Coins = 25 },
		{ Minutes = 10, Coins = 40 },
		{ Minutes = 20, Coins = 60 },
		{ Minutes = 30, Coins = 90 },
		{ Minutes = 45, Coins = 120 },
		{ Minutes = 60, Coins = 200 },
	},
	FavouriteReminderMinutes = 8,
}

return Config
