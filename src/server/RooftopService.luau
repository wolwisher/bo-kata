--!strict
-- E6-1: every player gets a free rooftop on join. Their character spawns on it, a sign
-- shows their name, and (with Config.Rooftop.LaunchFromOwnRoofOnly) they launch from its pad.
-- Ownership lives in attributes: Player.RooftopId and Roof.OwnerUserId.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local TeamService = require(script.Parent:WaitForChild("TeamService"))
local R = Config.Rooftop

local RooftopService = {}

local owners: { [number]: Player } = {} -- RooftopId → owner

local function roofsById(): { [number]: BasePart }
	local roofs = {}
	for _, roof in CollectionService:GetTagged(R.Tag) do
		local id = roof:GetAttribute("RooftopId")
		if roof:IsA("BasePart") and typeof(id) == "number" then
			roofs[id] = roof
		end
	end
	return roofs
end

function RooftopService.GetRoof(player: Player): BasePart?
	local id = player:GetAttribute("RooftopId")
	if typeof(id) ~= "number" then
		return nil
	end
	return roofsById()[id]
end

local function setSign(roof: BasePart, player: Player?)
	local sign = roof:FindFirstChild("OwnerSign")
	if not player then
		if sign then
			sign:Destroy()
		end
		return
	end
	if not sign then
		local gui = Instance.new("BillboardGui")
		gui.Name = "OwnerSign"
		gui.Size = UDim2.fromOffset(200, 40)
		gui.StudsOffsetWorldSpace = Vector3.new(0, R.SignHeight, 0)
		gui.MaxDistance = 250
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 0.3
		label.BackgroundColor3 = Color3.fromRGB(25, 30, 45)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Parent = gui
		gui.Parent = roof
		sign = gui
	end
	local label = (sign :: Instance):FindFirstChild("Label")
	if label and label:IsA("TextLabel") then
		local streak = tonumber(player:GetAttribute("CutStreak")) or 0 -- E14-4
		local fire = if streak >= Config.CutStreak.AnnounceFrom then "🔥" .. streak .. " " else ""
		local likes = tonumber(player:GetAttribute("Likes")) or 0 -- E6-3
		local text = fire .. player.DisplayName .. "'s rooftop" .. (if likes > 0 then " ❤" .. likes else "") .. (if player:GetAttribute("Pass_Festival") == true then " - Festival" else "")
		local title = player:GetAttribute("Title") -- E14-3: achievement title on a second line
		local hasTitle = typeof(title) == "string" and title ~= ""
		if hasTitle then
			text ..= "\n« " .. (title :: string) .. " »"
		end
		label.Text = text
		label.TextColor3 = Color3.new(1, 1, 1);
		(sign :: BillboardGui).Size = UDim2.fromOffset(200, if hasTitle then 58 else 40)
	end
end

local function moveToRoof(player: Player, character: Model)
	local roof = RooftopService.GetRoof(player)
	if not roof then
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not root then
		return
	end
	-- Wait until the character is really in the world. Moving it during CharacterAdded is
	-- undone by the player's own spawn (the client owns its physics), which left players
	-- standing on the street in play tests.
	local waited = 0
	while character.Parent ~= workspace and waited < 10 do
		waited += task.wait(0.1)
	end
	if character.Parent ~= workspace then
		return
	end
	local top = roof.Position + Vector3.new(0, roof.Size.Y / 2 + R.SpawnHeightAboveRoof, 0)
	-- Stand on the launch pad (E1-1: one tap to fly), facing the middle of the roof.
	local spot = top + Vector3.new(0, 0, 3)
	local target = CFrame.lookAt(spot, Vector3.new(top.X, spot.Y, top.Z))
	pcall(function()
		player:RequestStreamAroundAsync(spot, 5)
	end)
	-- On a slow first load the client keeps sending its old spawn position for many seconds,
	-- which undoes the move. Keep putting the character back until it has stayed on the
	-- roof for 2 seconds in a row (or 30 seconds pass). Only a character that is below the
	-- roof (still at street level) is moved, so walking around on the roof is never undone.
	local started, stableSince = os.clock(), nil :: number?
	while os.clock() - started < 30 do
		if not character.Parent or player.Character ~= character then
			return
		end
		local onRoof = (root.Position - spot).Magnitude < 20 and root.Position.Y > top.Y - 6
		if onRoof then
			stableSince = stableSince or os.clock()
			if os.clock() - (stableSince :: number) >= 2 then
				return
			end
		else
			stableSince = nil
			if root.Position.Y < top.Y - 6 then
				root.AssemblyLinearVelocity = Vector3.zero
				character:PivotTo(target)
			else
				return -- the player is up high somewhere else on purpose (flying, a zip line)
			end
		end
		task.wait(0.5)
	end
	warn("[Rooftop] Could not move " .. player.Name .. " onto rooftop " .. tostring(roof:GetAttribute("RooftopId")))
end

-- Roof ids sorted by height. Normal players fill the lowest roofs first, so the tallest
-- stay free for VIP Rooftop pass holders (E10-1).
local function idsByHeight(roofs: { [number]: BasePart }, tallestFirst: boolean): { number }
	local ids = {}
	for id in roofs do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		local ha, hb = roofs[a].Position.Y, roofs[b].Position.Y
		if ha == hb then
			return a < b
		end
		return if tallestFirst then ha > hb else ha < hb
	end)
	return ids
end

local function take(player: Player, roofs: { [number]: BasePart }, id: number)
	owners[id] = player
	player:SetAttribute("RooftopId", id)
	roofs[id]:SetAttribute("OwnerUserId", player.UserId)
	setSign(roofs[id], player)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- E7-1: a free roof next to a friend's, or nil if no friend has a roof.
local function roofNearFriends(roofs: { [number]: BasePart }, friends: { Player }): number?
	local friendRoofs = {}
	for id, owner in owners do
		if table.find(friends, owner) and roofs[id] then
			table.insert(friendRoofs, roofs[id].Position)
		end
	end
	if #friendRoofs == 0 then
		return nil
	end
	local best, bestDistance = nil, math.huge
	for _, id in idsByHeight(roofs, false) do
		if not owners[id] then
			for _, position in friendRoofs do
				local d = flatDistance(roofs[id].Position, position)
				if d < bestDistance then
					best, bestDistance = id, d
				end
			end
		end
	end
	return best
end

local function assign(player: Player)
	local friends = TeamService.Join(player) -- yields briefly while Roblox answers friend checks
	if not player.Parent then
		return
	end
	local roofs = roofsById()
	local near = roofNearFriends(roofs, friends)
	if near then
		take(player, roofs, near)
		return
	end
	for _, id in idsByHeight(roofs, false) do
		if not owners[id] then
			take(player, roofs, id)
			return
		end
	end
	warn("[Rooftop] No free rooftop for " .. player.Name)
end

local function release(player: Player)
	for id, owner in owners do
		if owner == player then
			owners[id] = nil
			local roof = roofsById()[id]
			if roof then
				roof:SetAttribute("OwnerUserId", nil)
				setSign(roof, nil)
			end
		end
	end
end

-- Put the player's character back on their own roof (used after a duel).
function RooftopService.SendHome(player: Player)
	if player.Character then
		task.spawn(moveToRoof, player, player.Character)
	end
end

-- VIP Rooftop pass: move to the tallest free roof if it is taller than the current one.
function RooftopService.UpgradeToVIP(player: Player)
	local roofs = roofsById()
	local currentId = player:GetAttribute("RooftopId")
	local current = if typeof(currentId) == "number" then roofs[currentId] else nil
	for _, id in idsByHeight(roofs, true) do
		if not owners[id] then
			if current and roofs[id].Position.Y <= current.Position.Y then
				return
			end
			release(player)
			take(player, roofs, id)
			if player.Character then
				task.spawn(moveToRoof, player, player.Character)
			end
			return
		end
	end
end

function RooftopService.Start()
	local function onPlayerAdded(player: Player)
		-- E10-4: the sign shows Festival Pass holders; E14-3: and the title the player wears.
		for _, attribute in { "Pass_Festival", "Title", "CutStreak", "Likes" } do
			player:GetAttributeChangedSignal(attribute):Connect(function()
				local roof = RooftopService.GetRoof(player)
				if roof then
					setSign(roof, player)
				end
			end)
		end
		assign(player)
		player.CharacterAdded:Connect(function(character)
			task.defer(moveToRoof, player, character)
		end)
		if player.Character then
			task.defer(moveToRoof, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(release)
end

return RooftopService
