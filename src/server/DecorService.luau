--!strict
-- E6-2 rooftop decor. Players buy items (coins), place them on their roof's grid, rotate or remove them,
-- and show off kites from their collection on Kite Stands. Placements save with the player's data and are
-- rebuilt on their rooftop each time they join (and if they move roofs, e.g. VIP Rooftop).
-- Requests come through the DecorRequest RemoteFunction:
--   ("Buy", item) ("Place", item, cx, cz) ("Remove", cx, cz) ("Rotate", cx, cz) ("Display", cx, cz)
-- Every request is checked here; the client only shows what the server allows.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DecorGrid = require(Shared:WaitForChild("DecorGrid"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local RooftopService = require(script.Parent:WaitForChild("RooftopService"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local D = Config.Decor

local DecorService = {}

type Result = { ok: boolean, message: string }

local folders: { [Player]: Folder } = {}
local lastRequest: { [Player]: number } = {}

--------------------------------------------------------------------------------
-- Building the models (simple parts, so it all stays editable and cheap)
--------------------------------------------------------------------------------

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = true
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- cylinders run along X; this stands them up

local function kiteColor(kiteId: string?): Color3
	local kite = kiteId and Config.Kites.List[kiteId]
	return if kite then kite.Color else Color3.fromRGB(240, 240, 240)
end

-- base: CFrame on the roof surface at the cell centre, facing the placement's rotation.
local function buildItem(model: Model, item: string, base: CFrame, kiteId: string?)
	local color = D.Items[item].Color
	local wood = Color3.fromRGB(120, 85, 55)
	if item == "Plant" then
		block(model, "Pot", Vector3.new(1.6, 1.6, 1.6), base * CFrame.new(0, 0.8, 0) * UPRIGHT, Color3.fromRGB(170, 90, 50), Enum.Material.Slate, Enum.PartType.Cylinder)
		block(model, "Leaves", Vector3.new(2.2, 2.2, 2.2), base * CFrame.new(0, 2.4, 0), color, Enum.Material.Grass, Enum.PartType.Ball)
	elseif item == "Lantern" then
		block(model, "Post", Vector3.new(0.3, 4, 0.3), base * CFrame.new(0, 2, 0), wood, Enum.Material.Wood)
		local lamp = block(model, "Lamp", Vector3.new(1, 1.2, 1), base * CFrame.new(0, 4.4, 0), color, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 14
		light.Brightness = 1.5
		light.Parent = lamp
	elseif item == "Flag" then
		block(model, "Pole", Vector3.new(0.25, 8, 0.25), base * CFrame.new(0, 4, 0), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		block(model, "Cloth", Vector3.new(0.1, 1.8, 2.8), base * CFrame.new(0, 7, 1.5), color, Enum.Material.Fabric)
	elseif item == "KiteStand" then
		block(model, "LegL", Vector3.new(0.3, 4, 0.3), base * CFrame.new(-1.3, 2, 0), wood, Enum.Material.Wood)
		block(model, "LegR", Vector3.new(0.3, 4, 0.3), base * CFrame.new(1.3, 2, 0), wood, Enum.Material.Wood)
		block(model, "Bar", Vector3.new(3, 0.3, 0.3), base * CFrame.new(0, 4, 0), wood, Enum.Material.Wood)
		local kite = block(model, "Kite", Vector3.new(2.2, 2.2, 0.12), base * CFrame.new(0, 4.6, 0) * CFrame.Angles(0, 0, math.rad(45)), kiteColor(kiteId))
		kite.CanCollide = false
		local def = kiteId and Config.Kites.List[kiteId]
		if def then
			local rarity = Config.Rarities.List[def.Rarity]
			if rarity and rarity.Glow then
				kite.Material = Enum.Material.Neon
			end
			local sign = Instance.new("BillboardGui")
			sign.Size = UDim2.fromOffset(140, 26)
			sign.StudsOffset = Vector3.new(0, 2.2, 0)
			sign.MaxDistance = 60
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Font = Enum.Font.GothamBold
			label.TextScaled = true
			label.TextColor3 = if rarity then rarity.Color else Color3.new(1, 1, 1)
			label.TextStrokeTransparency = 0.4
			label.Text = def.DisplayName
			label.Parent = sign
			sign.Parent = kite
		end
	elseif item == "Charpai" then
		block(model, "Bed", Vector3.new(3.4, 0.4, 2), base * CFrame.new(0, 1.4, 0), color, Enum.Material.Fabric)
		for _, x in { -1.5, 1.5 } do
			for _, z in { -0.8, 0.8 } do
				block(model, "Leg", Vector3.new(0.3, 1.2, 0.3), base * CFrame.new(x, 0.6, z), wood, Enum.Material.Wood)
			end
		end
	elseif item == "Speaker" then
		block(model, "Box", Vector3.new(1.8, 2.6, 1.4), base * CFrame.new(0, 1.3, 0), color, Enum.Material.SmoothPlastic)
		block(model, "Cone", Vector3.new(0.2, 1.2, 1.2), base * CFrame.new(0, 1.6, -0.72) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(20, 20, 24), Enum.Material.Fabric, Enum.PartType.Cylinder)
	elseif item == "Canopy" then
		for _, x in { -1.8, 1.8 } do
			for _, z in { -1.8, 1.8 } do
				block(model, "Post", Vector3.new(0.25, 5, 0.25), base * CFrame.new(x, 2.5, z), wood, Enum.Material.Wood)
			end
		end
		local top = block(model, "Top", Vector3.new(4, 0.2, 4), base * CFrame.new(0, 5.1, 0), color, Enum.Material.Fabric)
		top.CanCollide = false
	end
end

-- A Kite Stand shows its kite only while the player still owns it (a kite can be cut, lost or gifted).
local function shownKite(player: Player, p: DataService.Placement): string?
	local kite = p.Kite
	return if kite and DataService.OwnsKite(player, kite) then kite else nil
end

-- What the stands currently show, so a KiteCounts change only rebuilds when a stand must change.
local shown: { [Player]: string } = {}
local function standSignature(player: Player): string
	local _, placed = DataService.GetDecor(player)
	local parts = {}
	local list: { DataService.Placement } = placed or {}
	for _, p in list do
		if p.Item == "KiteStand" then
			table.insert(parts, tostring(shownKite(player, p)))
		end
	end
	return table.concat(parts, ",")
end

local function rebuild(player: Player)
	shown[player] = standSignature(player)
	if folders[player] then
		folders[player]:Destroy()
		folders[player] = nil
	end
	local roof = RooftopService.GetRoof(player)
	local _, placed = DataService.GetDecor(player)
	if not roof or not placed then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Decor"
	local surface = roof.CFrame * CFrame.new(0, roof.Size.Y / 2, 0)
	for _, p in placed do
		local x, z = DecorGrid.Offset(D, p.X, p.Z)
		local model = Instance.new("Model")
		model.Name = p.Item
		model:SetAttribute("Cell", DecorGrid.Key(p.X, p.Z))
		buildItem(model, p.Item, surface * CFrame.new(x, 0, z) * CFrame.Angles(0, p.R * math.pi / 2, 0), shownKite(player, p))
		model.Parent = folder
	end
	folder.Parent = roof.Parent or roof
	folders[player] = folder
end

--------------------------------------------------------------------------------
-- Requests
--------------------------------------------------------------------------------

local function fail(message: string): Result
	return { ok = false, message = message }
end

local function findAt(placed: { DataService.Placement }, cx: unknown, cz: unknown): (number?, DataService.Placement?)
	for i, p in placed do
		if p.X == cx and p.Z == cz then
			return i, p
		end
	end
	return nil, nil
end

local function placedCount(placed: { DataService.Placement }, item: string): number
	local n = 0
	for _, p in placed do
		if p.Item == item then
			n += 1
		end
	end
	return n
end

-- Kites the player owns, in catalogue order (for cycling on a Kite Stand).
local function ownedKites(player: Player): { string }
	local list = {}
	for _, id in Config.Kites.Order do
		if DataService.OwnsKite(player, id) then
			table.insert(list, id)
		end
	end
	return list
end

local function changed(player: Player)
	DataService.DecorChanged(player)
	rebuild(player)
end

local function onRequest(player: Player, action: unknown, a: unknown, b: unknown, c: unknown): Result
	local now = os.clock()
	if now - (lastRequest[player] or 0) < Config.Shop.RequestCooldown then
		return fail("Slow down")
	end
	lastRequest[player] = now
	local owned, placed = DataService.GetDecor(player)
	if not owned or not placed then
		return fail("Your data is still loading")
	end

	if action == "Buy" then
		local item = if typeof(a) == "string" then D.Items[a] else nil
		if not item then
			return fail("Unknown item")
		end
		local id = a :: string
		if not DataService.TrySpend(player, item.Price, "Decor_" .. id) then
			return fail("Not enough coins")
		end
		owned[id] = (owned[id] or 0) + 1
		changed(player)
		Analytics.Custom(player, "DecorBought_" .. id)
		return { ok = true, message = item.DisplayName .. " bought! Tap PLACE to put it on your roof." }
	elseif action == "Place" then
		local id = if typeof(a) == "string" and D.Items[a] then a else nil
		if not id then
			return fail("Unknown item")
		end
		if placedCount(placed, id) >= (owned[id] or 0) then
			return fail("Buy another one first")
		end
		if #placed >= D.MaxPlaced then
			return fail("Your roof is full (" .. D.MaxPlaced .. " items)")
		end
		if not DecorGrid.IsValidCell(D, b, c) then
			return fail("Can't place there (keep the pad, ladder and zip line clear)")
		end
		if findAt(placed, b, c) then
			return fail("Something is already there")
		end
		local placement: DataService.Placement = { Item = id, X = b :: number, Z = c :: number, R = 0 }
		if id == "KiteStand" then
			placement.Kite = DataService.GetEquippedKite(player)
		end
		table.insert(placed, placement)
		changed(player)
		return { ok = true, message = "Placed!" }
	elseif action == "Remove" or action == "Rotate" or action == "Display" then
		local index, p = findAt(placed, a, b)
		if not index or not p then
			return fail("Nothing there")
		end
		if action == "Remove" then
			table.remove(placed, index)
			changed(player)
			return { ok = true, message = "Removed (it's back in your decor)" }
		elseif action == "Rotate" then
			p.R = (p.R + 1) % 4
			changed(player)
			return { ok = true, message = "Rotated" }
		else
			if p.Item ~= "KiteStand" then
				return fail("Only Kite Stands show kites")
			end
			local kites = ownedKites(player)
			if #kites == 0 then
				return fail("You have no kites to show")
			end
			local at = if p.Kite then table.find(kites, p.Kite) else nil
			p.Kite = kites[((at or 0) % #kites) + 1]
			changed(player)
			local def = Config.Kites.List[p.Kite :: string]
			return { ok = true, message = "Showing " .. (if def then def.DisplayName else "kite") }
		end
	end
	return fail("Bad request")
end

function DecorService.Start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DecorRequest") :: RemoteFunction
	remote.OnServerInvoke = onRequest
	local function watch(player: Player)
		player:GetAttributeChangedSignal("RooftopId"):Connect(function()
			rebuild(player)
		end)
		player:GetAttributeChangedSignal("DataLoaded"):Connect(function()
			rebuild(player)
		end)
		player:GetAttributeChangedSignal("KiteCounts"):Connect(function()
			if folders[player] and standSignature(player) ~= shown[player] then
				rebuild(player)
			end
		end)
		if player:GetAttribute("DataLoaded") then
			rebuild(player)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		if folders[player] then
			folders[player]:Destroy()
			folders[player] = nil
		end
		lastRequest[player] = nil
		shown[player] = nil
	end)
end

return DecorService
