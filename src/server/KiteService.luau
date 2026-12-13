--!strict
-- Server-authoritative kites (E1-1, E1-2, E1-3 lift, E1-4 line control).
--
-- Physics ownership:
--   * The kite part is owned by the server (SetNetworkOwner(nil)), so clients cannot move it.
--   * The line length is a RopeConstraint winch between the kite and an anchored, invisible
--     "spool" part that the server moves to the player's hand each frame. The spool is anchored,
--     so the rope never joins the kite to the character's (client-owned) assembly.
--   * Lift and drag come from a VectorForce the server recomputes every Heartbeat from the
--     server's wind and the kite's real velocity.
--   * The visible string is a Beam from the player's hand to the kite: visual only.
-- The client only sends intent: "Launch", "Land", and "Pull" true/false.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local WindService = require(script.Parent:WaitForChild("WindService"))

local K = Config.Kite
local L = Config.Line
local LA = Config.Launch

local KiteService = {}

type KiteState = {
	kite: BasePart,
	spool: Part,
	grip: Attachment,
	rope: RopeConstraint,
	force: VectorForce,
	align: AlignOrientation,
	pulling: boolean,
	launchedAt: number,
	crashed: boolean,
	lastLength: number,
	connections: { RBXScriptConnection },
}

type InputBucket = { tokens: number, last: number }

local kites: { [Player]: KiteState } = {}
local buckets: { [Player]: InputBucket } = {}
local cooldownUntil: { [Player]: number } = {}

local kitesFolder = Instance.new("Folder")
kitesFolder.Name = "Kites"
kitesFolder.Parent = workspace

local rng = Random.new()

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

local function isInLaunchZone(position: Vector3): boolean
	for _, zone in CollectionService:GetTagged(LA.ZoneTag) do
		if zone:IsA("BasePart") and zone:IsDescendantOf(workspace) then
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

--------------------------------------------------------------------------------
-- Build / remove
--------------------------------------------------------------------------------

local function buildKite(player: Player, spawnCFrame: CFrame): (BasePart, Attachment)
	local models = ReplicatedStorage:WaitForChild("KiteModels")
	local template = models:FindFirstChild(K.ModelName)
	assert(template and template:IsA("BasePart"), "Missing kite model ReplicatedStorage.KiteModels." .. K.ModelName)

	local kite = template:Clone()
	kite.Name = player.Name .. "_Kite"
	kite.CFrame = spawnCFrame
	kite.Anchored = false
	kite.Color = K.Colors[rng:NextInteger(1, #K.Colors)]
	kite.CustomPhysicalProperties = PhysicalProperties.new(K.Density, K.Friction, K.Elasticity)
	kite:SetAttribute("OwnerUserId", player.UserId)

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
		tail.Color = ColorSequence.new(kite.Color)
		tail.Transparency = NumberSequence.new(0, 1)
	end

	return kite, bridle :: Attachment
end

local function removeKite(player: Player, reason: string?)
	local state = kites[player]
	if not state then
		return
	end
	kites[player] = nil
	for _, connection in state.connections do
		connection:Disconnect()
	end
	state.kite:Destroy()
	state.spool:Destroy()
	cooldownUntil[player] = os.clock() + LA.Cooldown
	if player.Parent then
		setPlayerState(player, reason or "Idle")
		player:SetAttribute("KiteLineLength", nil)
		task.delay(LA.Cooldown, function()
			if player.Parent and not kites[player] and player:GetAttribute("KiteState") == reason then
				setPlayerState(player, "Idle")
			end
		end)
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
	if not isInLaunchZone(root.Position) then
		setPlayerState(player, "NotInZone")
		task.delay(LA.NotInZoneMessageTime, function()
			if player.Parent and player:GetAttribute("KiteState") == "NotInZone" then
				setPlayerState(player, "Idle")
			end
		end)
		return
	end

	local grip = getGripAttachment(character, root)
	local gripPos = grip.WorldPosition
	local windDir = WindService.GetDirection()
	local spawnPos = gripPos + Vector3.yAxis * LA.SpawnHeight + windDir * LA.SpawnDownwind
	local kite, bridle = buildKite(player, CFrame.lookAt(spawnPos, spawnPos - windDir))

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
	rope.Length = math.max(L.MinLength, (spawnPos - gripPos).Magnitude)
	rope.WinchEnabled = true
	rope.WinchTarget = L.MaxLength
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
	beam.Color = ColorSequence.new(L.Color)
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
		force = force,
		align = align,
		pulling = false,
		launchedAt = os.clock(),
		crashed = false,
		lastLength = -1,
		connections = {},
	}
	kites[player] = state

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

	-- E1-4: hold to pull (reel in), release to let out.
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
			if os.clock() - state.launchedAt < LA.BoostTime then
				lift *= LA.BoostLiftMultiplier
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

	state.force.Force = accel * kite.AssemblyMass
	-- Face upwind, pitched back by the angle of attack, rolled into a diamond.
	state.align.CFrame = CFrame.lookAt(pos, pos - faceDir) * AOA * ROLL

	local length = math.floor(rope.Length + 0.5)
	if length ~= state.lastLength then
		state.lastLength = length
		player:SetAttribute("KiteLineLength", length)
	end
end

local function onHeartbeat()
	for player, state in kites do
		stepKite(player, state)
	end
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
		if state then
			state.pulling = value
		end
	elseif action == "Launch" then
		launch(player)
	elseif action == "Land" then
		removeKite(player, "Idle")
	end
end

function KiteService.Start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local kiteInput = remotes:WaitForChild("KiteInput") :: RemoteEvent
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
		removeKite(player, "Idle")
		buckets[player] = nil
		cooldownUntil[player] = nil
	end)

	RunService.Heartbeat:Connect(onHeartbeat)
end

return KiteService
