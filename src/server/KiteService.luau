--!strict
-- Server-authoritative kites: launch (E1-1), string (Beam + RopeConstraint), lift from the
-- server's wind (E1-3), hold/release line control (E1-2), steering, and cut kites (E2-3).
--
-- Physics ownership:
--   * The kite part is owned by the server (SetNetworkOwner(nil)), so clients cannot move it.
--   * The line length is a RopeConstraint winch between the kite and an anchored, invisible
--     "spool" part that the server moves to the player's hand each frame. The spool is anchored,
--     so the rope never joins the kite to the character's (client-owned) assembly.
--   * Lift, drag and steering come from a VectorForce the server recomputes every Heartbeat.
--   * The visible string is a Beam from the player's hand to the kite: visual only.
-- The client only sends intent: "Launch", "Land", "Pull" true/false, "Steer" -1..1.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local WindService = require(script.Parent:WaitForChild("WindService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local Progression = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"))

local K = Config.Kite
local L = Config.Line
local LA = Config.Launch
local LO = Config.Loose

local KiteService = {}

type KiteState = {
	kite: BasePart,
	spool: Part,
	grip: Attachment,
	rope: RopeConstraint,
	beam: Beam,
	force: VectorForce,
	align: AlignOrientation,
	kiteId: string,
	usesTempString: boolean,
	flightTime: number,
	pulling: boolean,
	steer: number,
	launchedAt: number,
	crashed: boolean,
	lastLength: number,
	connections: { RBXScriptConnection },
	trickStart: number?, -- E15-2 a loop in progress
	spookUntil: number?, -- E15-3 pigeons: wobble until
	pullStartedAt: number?, -- pull combo: when the current pull began
	lastTugAt: number?, -- pull combo: when the last short tug ended
	pullCombo: number, -- pull combo: 0, or 1..MaxCombo short tugs in a row
}

type LooseKite = {
	kite: BasePart,
	force: VectorForce,
	expiresAt: number,
	landed: boolean,
	claimed: boolean,
	fromUserId: number,
	owner: Player,
	kiteId: string,
}

type InputBucket = { tokens: number, last: number }

export type Line = { player: Player, hand: Vector3, kite: Vector3 }

local kites: { [Player]: KiteState } = {}
local looseKites: { LooseKite } = {}
local buckets: { [Player]: InputBucket } = {}
local cooldownUntil: { [Player]: number } = {}
-- E15-2 tricks: per player combo and the coins they earned this minute (survives relaunches)
type TrickInfo = { combo: number, lastEnd: number, nextAllowed: number, minuteStart: number, minuteCoins: number }
local tricks: { [Player]: TrickInfo } = {}

local kitesFolder = Instance.new("Folder")
kitesFolder.Name = "Kites"
kitesFolder.Parent = workspace

local looseFolder = Instance.new("Folder")
looseFolder.Name = "LooseKites"
looseFolder.Parent = workspace

local rng = Random.new()
local kiteEvents: RemoteEvent? = nil

-- Loose kites land on roofs and streets, not on kites or characters.
local landParams = RaycastParams.new()
landParams.FilterType = Enum.RaycastFilterType.Exclude
landParams.FilterDescendantsInstances = { kitesFolder, looseFolder }

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

local function getAliveCharacter(player: Player): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid and humanoid.Health > 0) then
		return nil, nil, nil
	end
	return character, root, humanoid
end

-- On a launch pad, and (when Config.Rooftop.LaunchFromOwnRoofOnly) the pad of the player's own rooftop.
local function isInLaunchZone(player: Player, position: Vector3): boolean
	local ownRoof = player:GetAttribute("RooftopId")
	local duelPad = player:GetAttribute("DuelPad") -- E7-2: in a duel, only your duel pad
	for _, zone in CollectionService:GetTagged(LA.ZoneTag) do
		local zoneRoof = zone:GetAttribute("RooftopId")
		local zoneDuel = zone:GetAttribute("DuelPad")
		local allowed
		if duelPad ~= nil or zoneDuel ~= nil then
			allowed = duelPad == zoneDuel
		else
			allowed = not Config.Rooftop.LaunchFromOwnRoofOnly or ownRoof == nil or zoneRoof == ownRoof
		end
		if allowed and zone:IsA("BasePart") and zone:IsDescendantOf(workspace) then
			local rel = zone.CFrame:PointToObjectSpace(position)
			local half = zone.Size / 2
			if
				math.abs(rel.X) <= half.X + LA.ZoneMargin
				and math.abs(rel.Z) <= half.Z + LA.ZoneMargin
				and rel.Y >= -half.Y - 1
				and rel.Y <= half.Y + LA.MaxHeightAboveZone
			then
				return true
			end
		end
	end
	return false
end

-- Attachment on the player's right hand that the string is drawn from.
local function getGripAttachment(character: Model, root: BasePart): Attachment
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	local holder: BasePart = if hand and hand:IsA("BasePart") then hand else root
	local existing = holder:FindFirstChild("KiteGrip")
	if existing and existing:IsA("Attachment") then
		return existing
	end
	local grip = Instance.new("Attachment")
	grip.Name = "KiteGrip"
	local gripRef = holder:FindFirstChild("RightGripAttachment")
	if gripRef and gripRef:IsA("Attachment") then
		grip.CFrame = gripRef.CFrame
	elseif holder == root then
		grip.Position = Vector3.new(1, 0.5, 0)
	end
	grip.Parent = holder
	return grip
end

local function setPlayerState(player: Player, state: string)
	player:SetAttribute("KiteState", state)
end

-- Reset a temporary state back to Idle after a delay, unless something else happened since.
local function resetStateLater(player: Player, state: string, delay: number)
	task.delay(delay, function()
		if player.Parent and not kites[player] and player:GetAttribute("KiteState") == state then
			setPlayerState(player, "Idle")
		end
	end)
end

local function allowInput(player: Player): boolean
	local now = os.clock()
	local bucket = buckets[player]
	if not bucket then
		bucket = { tokens = Config.Network.InputBurst, last = now }
		buckets[player] = bucket
	end
	bucket.tokens = math.min(Config.Network.InputBurst, bucket.tokens + (now - bucket.last) * Config.Network.InputRatePerSecond)
	bucket.last = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

local function stringStatsFor(player: Player)
	-- A one-round string (Instant Relaunch product) beats the equipped one.
	local temp = player:GetAttribute("TempString")
	if typeof(temp) == "string" and Config.Strings.List[temp] then
		return Config.Strings.List[temp]
	end
	local id = player:GetAttribute("StringId")
	local list = Config.Strings.List
	return (if typeof(id) == "string" then list[id] else nil) or list[Config.Strings.Default]
end

--------------------------------------------------------------------------------
-- Build / remove
--------------------------------------------------------------------------------

-- E5-1: each rarity tier adds its own look.
local function applyRarity(kite: BasePart, kiteType, tail: Trail?)
	local tier = Config.Rarities.List[kiteType.Rarity] or Config.Rarities.List.Common
	if tail then
		tail.Lifetime = tier.TailLifetime
		if tier.Rainbow then
			tail.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 60)),
				ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 200, 40)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(60, 220, 90)),
				ColorSequenceKeypoint.new(0.75, Color3.fromRGB(60, 140, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 70, 255)),
			})
			tail.LightEmission = 1
		end
	end
	if tier.Glow then
		local light = Instance.new("PointLight")
		light.Name = "RarityGlow"
		light.Color = kiteType.Color
		light.Brightness = 1.5
		light.Range = 10
		light.Parent = kite
	end
	if tier.Sparkles then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = kiteType.Accent
		sparkles.Parent = kite
	end
	if tier.Flame then
		local flame = Instance.new("Fire")
		flame.Size = 3
		flame.Heat = 2
		flame.Color = kiteType.Accent
		flame.SecondaryColor = kiteType.Color
		flame.Parent = kite
	end
end

local function buildKite(player: Player, kiteId: string, spawnCFrame: CFrame): (BasePart, Attachment)
	local models = ReplicatedStorage:WaitForChild("KiteModels")
	local template = models:FindFirstChild(K.ModelName)
	assert(template and template:IsA("BasePart"), "Missing kite model ReplicatedStorage.KiteModels." .. K.ModelName)
	local kiteType = Config.Kites.List[kiteId] or Config.Kites.List[Config.Kites.Starter]

	local kite = template:Clone()
	kite.Name = player.Name .. "_Kite"
	kite.CFrame = spawnCFrame
	kite.Anchored = false
	kite.Color = kiteType.Color
	kite.CustomPhysicalProperties = PhysicalProperties.new(K.Density, K.Friction, K.Elasticity)
	kite:SetAttribute("OwnerUserId", player.UserId)
	kite:SetAttribute("KiteTypeId", kiteId)

	local bridle = kite:FindFirstChild("Bridle")
	if not (bridle and bridle:IsA("Attachment")) then
		bridle = Instance.new("Attachment")
		bridle.Name = "Bridle"
		bridle.Parent = kite
	end

	local tail = kite:FindFirstChildOfClass("Trail")
	local tailTop = kite:FindFirstChild("TailTop")
	local tailBottom = kite:FindFirstChild("TailBottom")
	if tail and tailTop and tailTop:IsA("Attachment") and tailBottom and tailBottom:IsA("Attachment") then
		tail.Attachment0 = tailTop
		tail.Attachment1 = tailBottom
		tail.Color = ColorSequence.new(kiteType.Accent)
		tail.Transparency = NumberSequence.new(0, 1)
	end
	applyRarity(kite, kiteType, tail)
	-- E4-5 the player's equipped tail colours (after rarity, so a bought tail wins over the default look)
	local tailId = player:GetAttribute("Tail")
	local tailDef = if typeof(tailId) == "string" then Config.Tails.List[tailId] else nil
	if tail and tailDef and #tailDef.Colors > 0 then
		local keys = {}
		local n = #tailDef.Colors
		for i, c in tailDef.Colors do
			table.insert(keys, ColorSequenceKeypoint.new(if n == 1 then 0 else (i - 1) / (n - 1), c))
		end
		if n == 1 then
			table.insert(keys, ColorSequenceKeypoint.new(1, tailDef.Colors[1]))
		end
		tail.Color = ColorSequence.new(keys)
		tail.LightEmission = if tailDef.Glow then 1 else tail.LightEmission
	end

	return kite, bridle :: Attachment
end

-- Stop tracking a player's kite and clean up its parts. Pass keepKite to leave the kite
-- part in the world (a cut kite becomes loose).
local function detach(player: Player, keepKite: boolean): KiteState?
	local state = kites[player]
	if not state then
		return nil
	end
	kites[player] = nil
	for _, connection in state.connections do
		connection:Disconnect()
	end
	state.spool:Destroy()
	-- The one-round string lasts for the kite it was launched with.
	if state.usesTempString and player.Parent then
		player:SetAttribute("TempString", nil)
	end
	if not keepKite then
		state.kite:Destroy()
	end
	if player.Parent then
		player:SetAttribute("KiteLineLength", nil)
	end
	return state
end

local function removeKite(player: Player, reason: string?)
	if not detach(player, false) then
		return
	end
	local state = reason or "Idle"
	cooldownUntil[player] = os.clock() + LA.Cooldown
	if player.Parent then
		setPlayerState(player, state)
		resetStateLater(player, state, LA.Cooldown)
	end
end

local function crashKite(player: Player)
	local state = kites[player]
	if not state or state.crashed then
		return
	end
	state.crashed = true
	state.force.Enabled = false
	state.align.Enabled = false
	state.rope.Enabled = false
	setPlayerState(player, "Crashed")
	task.delay(K.CrashCleanupDelay, function()
		if kites[player] == state then
			removeKite(player, "Crashed")
		end
	end)
end

local function addMarker(kite: BasePart)
	local marker = Instance.new("BillboardGui")
	marker.Name = "LooseMarker"
	marker.AlwaysOnTop = true
	marker.Size = UDim2.fromOffset(44, 44)
	marker.StudsOffset = Vector3.new(0, 3, 0)
	marker.MaxDistance = LO.MarkerMaxDistance
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "▼"
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.fromRGB(255, 230, 80)
	label.TextStrokeTransparency = 0.2
	label.Parent = marker
	marker.Parent = kite

	local glow = Instance.new("PointLight")
	glow.Name = "LooseGlow"
	glow.Color = kite.Color
	glow.Brightness = 2
	glow.Range = 12
	glow.Parent = kite
end

--------------------------------------------------------------------------------
-- Launch
--------------------------------------------------------------------------------

local function launch(player: Player)
	if kites[player] then
		return
	end
	if os.clock() < (cooldownUntil[player] or 0) then
		return
	end
	local character, root = getAliveCharacter(player)
	if not character or not root then
		return
	end
	if not isInLaunchZone(player, root.Position) then
		setPlayerState(player, "NotInZone")
		resetStateLater(player, "NotInZone", LA.NotInZoneMessageTime)
		return
	end

	local grip = getGripAttachment(character, root)
	local gripPos = grip.WorldPosition
	local windDir = WindService.GetDirection()
	local spawnPos = gripPos + Vector3.yAxis * LA.SpawnHeight + windDir * LA.SpawnDownwind
	local kiteId = DataService.GetEquippedKite(player)
	local kite, bridle = buildKite(player, kiteId, CFrame.lookAt(spawnPos, spawnPos - windDir))

	-- Anchored spool that follows the hand on the server.
	local spool = Instance.new("Part")
	spool.Name = player.Name .. "_Spool"
	spool.Size = Vector3.one * 0.2
	spool.Transparency = 1
	spool.Anchored = true
	spool.CanCollide = false
	spool.CanTouch = false
	spool.CanQuery = false
	spool.CFrame = CFrame.new(gripPos)
	local spoolAttachment = Instance.new("Attachment")
	spoolAttachment.Name = "SpoolAttachment"
	spoolAttachment.Parent = spool

	local rope = Instance.new("RopeConstraint")
	rope.Name = "Line"
	rope.Attachment0 = spoolAttachment
	rope.Attachment1 = bridle
	rope.Visible = false
	-- Start taut so the kite climbs on the line straight away (E1-1).
	rope.Length = math.max(L.MinLength, (spawnPos - gripPos).Magnitude)
	rope.WinchEnabled = true
	rope.WinchTarget = rope.Length
	rope.WinchSpeed = L.LetOutSpeed
	rope.WinchForce = L.WinchForce
	rope.WinchResponsiveness = L.WinchResponsiveness
	rope.Parent = kite

	local force = Instance.new("VectorForce")
	force.Name = "Aero"
	force.Attachment0 = bridle
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.zero
	force.Parent = kite

	local align = Instance.new("AlignOrientation")
	align.Name = "FaceWind"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = bridle
	align.MaxTorque = K.AlignMaxTorque
	align.Responsiveness = K.AlignResponsiveness
	align.CFrame = kite.CFrame
	align.Parent = kite

	local beam = Instance.new("Beam")
	beam.Name = "String"
	beam.Attachment0 = grip
	beam.Attachment1 = bridle
	beam.Width0 = L.Width
	beam.Width1 = L.Width
	local usesTempString = typeof(player:GetAttribute("TempString")) == "string"
	local stringColor = stringStatsFor(player).Color
	if not usesTempString and player:GetAttribute("Pass_VIPRooftop") == true then
		stringColor = Config.Monetization.VIPStringColor -- VIP gold string
	end
	beam.Color = ColorSequence.new(stringColor)
	beam.FaceCamera = true
	beam.Segments = L.Segments
	beam.LightInfluence = 1
	beam.Parent = kite

	spool.Parent = kitesFolder
	kite.Parent = kitesFolder
	kite:SetNetworkOwner(nil)
	kite.AssemblyLinearVelocity = Vector3.yAxis * LA.UpSpeed + windDir * LA.DownwindSpeed

	local state: KiteState = {
		kite = kite,
		spool = spool,
		grip = grip,
		rope = rope,
		beam = beam,
		force = force,
		align = align,
		kiteId = kiteId,
		usesTempString = usesTempString,
		flightTime = 0,
		pulling = false,
		steer = 0,
		launchedAt = os.clock(),
		crashed = false,
		lastLength = -1,
		connections = {},
		pullCombo = 0,
	}
	kites[player] = state
	player:SetAttribute("PullCombo", 0)

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		table.insert(
			state.connections,
			humanoid.Died:Connect(function()
				removeKite(player, "Idle")
			end)
		)
	end
	table.insert(
		state.connections,
		kite.AncestryChanged:Connect(function()
			if not kite:IsDescendantOf(workspace) then
				removeKite(player, "Idle")
			end
		end)
	)

	setPlayerState(player, "Flying")
	DataService.Record(player, "Launch")
end

--------------------------------------------------------------------------------
-- Per-frame physics (server only)
--------------------------------------------------------------------------------

local UP = Vector3.yAxis
local AOA = CFrame.Angles(math.rad(K.AngleOfAttackDeg), 0, 0)
local ROLL = CFrame.Angles(0, 0, math.rad(K.DiamondRollDeg))

local function windowFactor(elevationDeg: number, pulling: boolean): number
	local full = K.FullLiftElevationDeg
	local edge = if pulling then K.WindowEdgeWhilePullingDeg else K.WindowEdgeElevationDeg
	return math.clamp((edge - elevationDeg) / (edge - full), 0, 1)
end

-- E15-2 kite tricks.
local function trickInfo(player: Player): TrickInfo
	local info = tricks[player]
	if not info then
		info = { combo = 0, lastEnd = -math.huge, nextAllowed = 0, minuteStart = os.clock(), minuteCoins = 0 }
		tricks[player] = info
	end
	return info
end

local function finishTrick(player: Player)
	local T = Config.Tricks
	local info = trickInfo(player)
	local now = os.clock()
	info.combo = if now - info.lastEnd <= T.ComboWindow then info.combo + 1 else 1
	info.lastEnd = now
	if now - info.minuteStart >= 60 then
		info.minuteStart, info.minuteCoins = now, 0
	end
	local coins = Progression.TrickCoins(info.combo, T.Coins, T.PerCombo, T.MaxCoins, info.minuteCoins, T.MaxCoinsPerMinute)
	info.minuteCoins += coins
	DataService.Trick(player, coins, info.combo)
	if kiteEvents then
		kiteEvents:FireClient(player, "Trick", info.combo, coins)
		if info.combo >= T.ComboAnnounceFrom and info.combo % T.ComboAnnounceFrom == 0 then
			kiteEvents:FireAllClients("TrickCombo", player.UserId, info.combo)
		end
	end
end

local function startTrick(player: Player)
	local state = kites[player]
	local T = Config.Tricks
	if not state or state.crashed or state.trickStart then
		return
	end
	local info = trickInfo(player)
	local now = os.clock()
	if now < info.nextAllowed then
		return
	end
	if state.kite.Position.Y - state.grip.WorldPosition.Y < T.MinHeight then
		if kiteEvents then
			kiteEvents:FireClient(player, "TrickLow")
		end
		return
	end
	info.nextAllowed = now + T.Cooldown
	state.trickStart = now
end

local function stepKite(player: Player, state: KiteState)
	if state.crashed then
		return
	end
	if not state.grip:IsDescendantOf(workspace) then
		removeKite(player, "Idle")
		return
	end

	local kite = state.kite
	local spoolPos = state.grip.WorldPosition
	state.spool.CFrame = CFrame.new(spoolPos)

	local pos = kite.Position
	if pos.Y < K.CrashHeight then
		crashKite(player)
		return
	end

	local offset = pos - spoolPos
	local distance = offset.Magnitude
	local elevation = if distance > 1e-3 then math.deg(math.asin(math.clamp(offset.Y / distance, -1, 1))) else 0

	-- E1-2: hold to pull (reel in), release to let out.
	local rope = state.rope
	if state.pulling then
		rope.WinchTarget = L.MinLength
		rope.WinchSpeed = L.ReelInSpeed
	elseif distance >= rope.Length - L.TautTolerance and elevation >= L.MinLetOutElevationDeg then
		rope.WinchTarget = L.MaxLength
		rope.WinchSpeed = L.LetOutSpeed
	else
		rope.WinchTarget = rope.Length -- hold the line until the kite climbs again
	end

	-- E1-3: lift and drag from the server's wind and the kite's actual velocity.
	local wind = WindService.GetWindAt(pos)
	local relative = wind - kite.AssemblyLinearVelocity
	local speed = relative.Magnitude
	local accel = Vector3.zero
	local faceDir = WindService.GetDirection()

	if speed > K.MinRelativeWind then
		local flow = relative / speed
		local liftDir = UP - flow * UP:Dot(flow)
		local q = speed * speed

		if liftDir.Magnitude > 1e-3 then
			local lift = K.LiftCoefficient * q * windowFactor(elevation, state.pulling)
			if state.pulling then
				lift *= K.PullLiftBonus
			end
			-- Pull combo: quick tugs in a row give extra lift while the combo is alive
			local PC = Config.PullCombo
			if state.pullCombo > 0 then
				if state.lastTugAt and os.clock() - state.lastTugAt > PC.Window then
					state.pullCombo = 0
					player:SetAttribute("PullCombo", 0)
				else
					lift *= 1 + PC.LiftPerStep * state.pullCombo
				end
			end
			if os.clock() - state.launchedAt < LA.BoostTime then
				lift *= LA.BoostLiftMultiplier
			end
			if state.trickStart then
				lift *= Config.Tricks.LiftFactor -- E15-2 a loop costs lift
			end
			accel += liftDir.Unit * lift
		end
		accel += flow * (K.DragCoefficient * q)

		if accel.Magnitude > K.MaxAeroAccel then
			accel = accel.Unit * K.MaxAeroAccel
		end
		local flat = Vector3.new(flow.X, 0, flow.Z)
		if flat.Magnitude > 1e-3 then
			faceDir = flat.Unit
		end
	end

	-- Steering: sideways across the wind (right of the wind direction is positive).
	if math.abs(state.steer) > Config.Steer.Deadzone then
		local right = Vector3.new(-faceDir.Z, 0, faceDir.X)
		accel += right * (state.steer * Config.Steer.MaxAccel)
	end

	-- E15-3 spooked by pigeons: a smooth random sideways shove.
	local spook = state.spookUntil
	if spook then
		if os.clock() >= spook then
			state.spookUntil = nil
		else
			local t = os.clock() * 3
			local seed = player.UserId % 1000
			local shove = Vector3.new(math.noise(t, seed, 0.5), math.noise(t, seed, 7.3) * 0.5, math.noise(t, seed, 13.1))
			accel += shove * (Config.Flocks.WobbleAccel * 2)
		end
	end

	state.force.Force = accel * kite.AssemblyMass
	-- Face upwind, pitched back by the angle of attack, banked when steering, rolled into a diamond.
	local bank = CFrame.Angles(0, 0, -state.steer * math.rad(Config.Steer.BankDeg))
	local spin = CFrame.identity
	local started = state.trickStart
	if started then -- E15-2: one full loop over Config.Tricks.Seconds
		local t = (os.clock() - started) / Config.Tricks.Seconds
		if t >= 1 then
			state.trickStart = nil
			finishTrick(player)
		else
			spin = CFrame.Angles(-t * 2 * math.pi, 0, 0)
		end
	end
	state.align.CFrame = CFrame.lookAt(pos, pos - faceDir) * spin * AOA * bank * ROLL

	local length = math.floor(rope.Length + 0.5)
	if length ~= state.lastLength then
		state.lastLength = length
		player:SetAttribute("KiteLineLength", length)
	end
end

-- E4-1: coins for flight time.
local function payFlightTime(player: Player, state: KiteState, dt: number)
	if state.crashed then
		return
	end
	state.flightTime += dt
	local every = Config.Economy.FlightRewardEverySeconds
	if state.flightTime >= every then
		state.flightTime -= every
		DataService.Record(player, "FlightMinute")
	end
end

local function stepLoose(loose: LooseKite, now: number): boolean
	local kite = loose.kite
	if now >= loose.expiresAt or not kite:IsDescendantOf(workspace) then
		kite:Destroy()
		-- Nobody looted it: it goes back to its owner.
		if Config.Economy.LooseReturnsToOwner and not loose.claimed and loose.owner.Parent then
			DataService.AddKite(loose.owner, loose.kiteId)
		end
		return false
	end
	if loose.landed then
		return true
	end
	local below = workspace:Raycast(kite.Position, Vector3.new(0, -LO.LandRayLength, 0), landParams)
	if below or kite.Position.Y < K.CrashHeight then
		-- On a roof or the street: stop it so it waits to be looted.
		loose.landed = true
		loose.force.Enabled = false
		kite.AssemblyLinearVelocity = Vector3.zero
		kite.AssemblyAngularVelocity = Vector3.zero
		kite.Anchored = true
		return true
	end
	-- Slow fall that drifts with the wind: steer the velocity toward a target, cancel gravity.
	local target = WindService.GetWindAt(kite.Position) * LO.WindDriftFraction - UP * LO.FallSpeed
	local correction = (target - kite.AssemblyLinearVelocity) * LO.Responsiveness
	loose.force.Force = (UP * workspace.Gravity + correction) * kite.AssemblyMass
	return true
end

local function onHeartbeat(dt: number)
	for player, state in kites do
		stepKite(player, state)
		if kites[player] == state then
			payFlightTime(player, state, dt)
		end
	end
	local now = os.clock()
	local i = 1
	while i <= #looseKites do
		if stepLoose(looseKites[i], now) then
			i += 1
		else
			table.remove(looseKites, i)
		end
	end
end

--------------------------------------------------------------------------------
-- Public API (used by PechService)
--------------------------------------------------------------------------------

-- Every flying, uncrashed kite's string as a segment from hand to kite.
function KiteService.GetLines(): { Line }
	local lines: { Line } = {}
	for player, state in kites do
		if not state.crashed then
			table.insert(lines, { player = player, hand = state.grip.WorldPosition, kite = state.kite.Position })
		end
	end
	return lines
end

-- E15-3: make a flying kite wobble for a while.
function KiteService.Spook(player: Player, seconds: number)
	local state = kites[player]
	if state and not state.crashed then
		state.spookUntil = os.clock() + seconds
	end
end

function KiteService.IsFlying(player: Player): boolean
	local state = kites[player]
	return state ~= nil and not state.crashed
end

function KiteService.IsPulling(player: Player): boolean
	local state = kites[player]
	return state ~= nil and state.pulling
end

-- Instant Relaunch product: launch again right away.
function KiteService.ClearCooldown(player: Player)
	cooldownUntil[player] = nil
	local state = player:GetAttribute("KiteState")
	if not kites[player] and (state == "Cut" or state == "Crashed") then
		player:SetAttribute("KiteState", "Idle")
	end
end

function KiteService.GetStringStats(player: Player)
	return stringStatsFor(player)
end

-- E3-2: the first player to trigger the prompt keeps the kite. Checked on the server.
local function claim(loose: LooseKite, player: Player)
	if loose.claimed or not loose.kite:IsDescendantOf(workspace) then
		return
	end
	local _, root = getAliveCharacter(player)
	if not root then
		return
	end
	local maxDistance = Config.Loot.PromptDistance + Config.Loot.ServerDistanceSlack
	if (root.Position - loose.kite.Position).Magnitude > maxDistance then
		return
	end
	loose.claimed = true
	local index = table.find(looseKites, loose)
	if index then
		table.remove(looseKites, index)
	end
	DataService.AddKite(player, loose.kiteId)
	DataService.Record(player, "Loot")
	local position = loose.kite.Position
	loose.kite:Destroy()
	if kiteEvents then
		kiteEvents:FireAllClients("Loot", player.UserId, loose.fromUserId, position)
	end
end

local function addLootPrompt(loose: LooseKite)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LootPrompt"
	prompt.ActionText = "Grab kite"
	prompt.ObjectText = "Loose kite"
	prompt.MaxActivationDistance = Config.Loot.PromptDistance
	prompt.HoldDuration = Config.Loot.HoldDuration
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Config.Loot.KeyboardKey
	prompt.GamepadKeyCode = Config.Loot.GamepadKey
	prompt.Parent = loose.kite
	prompt.Triggered:Connect(function(player: Player)
		claim(loose, player)
	end)
end

-- E2-3: cut a player's string. The kite drifts loose, glowing, with a marker for everyone.
-- Returns the loose kite's position, or nil if the player had no kite.
-- Bring the player's kite down (no loss, normal cooldown).
function KiteService.Land(player: Player)
	removeKite(player, "Idle")
end

-- duel = true (E7-2): the kite drops out of the sky and stays the player's; no loose kite to loot.
function KiteService.Cut(player: Player, duel: boolean?): Vector3?
	if duel then
		local state = kites[player]
		if not state then
			return nil
		end
		local position = state.kite.Position
		removeKite(player, "Cut")
		return position
	end
	local state = detach(player, true)
	if not state then
		return nil
	end
	local kite = state.kite
	state.rope:Destroy()
	state.beam:Destroy()
	state.align:Destroy()
	kite.Name = "LooseKite"
	kite:SetAttribute("CutFromUserId", player.UserId)
	kite.Parent = looseFolder
	local spin = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
	if spin.Magnitude > 1e-3 then
		kite.AssemblyAngularVelocity = spin.Unit * LO.TumbleSpeed
	end
	addMarker(kite)
	local loose: LooseKite = {
		kite = kite,
		force = state.force,
		expiresAt = os.clock() + LO.Lifetime,
		landed = false,
		claimed = false,
		fromUserId = player.UserId,
		owner = player,
		kiteId = state.kiteId,
	}
	-- The owner loses this kite now; it is the loose one (the starter kite is unlimited).
	DataService.RemoveKite(player, state.kiteId)
	table.insert(looseKites, loose)
	addLootPrompt(loose)

	-- E2-4: a spare kite is ready after Config.Respawn.AfterCut seconds.
	cooldownUntil[player] = os.clock() + Config.Respawn.AfterCut
	if player.Parent then
		setPlayerState(player, "Cut")
		resetStateLater(player, "Cut", Config.Respawn.AfterCut)
	end
	return kite.Position
end

--------------------------------------------------------------------------------
-- Input
--------------------------------------------------------------------------------

local function onInput(player: Player, action: unknown, value: unknown)
	if typeof(action) ~= "string" then
		return
	end
	if not allowInput(player) then
		return
	end
	if action == "Pull" then
		if typeof(value) ~= "boolean" then
			return
		end
		local state = kites[player]
		if state and state.pulling ~= value then
			state.pulling = value
			-- Pull combo: a short tug (press and release quickly) soon after the last one adds a step
			local PC = Config.PullCombo
			local now = os.clock()
			if value then
				state.pullStartedAt = now
			elseif state.pullStartedAt then
				local held = now - state.pullStartedAt
				state.pullStartedAt = nil
				if held >= PC.MinTug and held <= PC.MaxTug then
					local chained = state.lastTugAt ~= nil and now - state.lastTugAt <= PC.Window
					state.pullCombo = if chained then math.min(PC.MaxCombo, state.pullCombo + 1) else 1
					state.lastTugAt = now
				else
					state.pullCombo = 0
				end
				player:SetAttribute("PullCombo", state.pullCombo)
			end
		end
	elseif action == "Steer" then
		if typeof(value) ~= "number" or value ~= value then -- reject NaN
			return
		end
		local state = kites[player]
		if state then
			state.steer = math.clamp(value, -1, 1)
		end
	elseif action == "Launch" then
		launch(player)
	elseif action == "Land" then
		removeKite(player, "Idle")
	elseif action == "Trick" then
		startTrick(player)
	end
end

function KiteService.Start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local kiteInput = remotes:WaitForChild("KiteInput") :: RemoteEvent
	kiteEvents = remotes:WaitForChild("KiteEvents") :: RemoteEvent
	kiteInput.OnServerEvent:Connect(onInput)

	local function onPlayerAdded(player: Player)
		setPlayerState(player, "Idle")
		player.CharacterRemoving:Connect(function()
			removeKite(player, "Idle")
		end)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		tricks[player] = nil
		removeKite(player, "Idle")
		buckets[player] = nil
		cooldownUntil[player] = nil
	end)

	RunService.Heartbeat:Connect(onHeartbeat)
end

return KiteService
