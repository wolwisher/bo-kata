--!strict
-- E6-2 rooftop decor on the client: the DECOR menu (buy / place), and roof editing (tap a cell to place,
-- or switch to ROTATE / REMOVE / KITE and tap an item). A see-through square shows the cell under the
-- pointer: green = free, red = blocked or taken. The server checks every request (DecorService).

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DecorGrid = require(Shared:WaitForChild("DecorGrid"))
local D = Config.Decor

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("HUD")
local decorGui = playerGui:WaitForChild("Decor") :: ScreenGui
local decorHud = playerGui:WaitForChild("DecorHud") :: ScreenGui
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DecorRequest") :: RemoteFunction

local panel = decorGui:WaitForChild("Panel") :: Frame
local list = panel:WaitForChild("List") :: ScrollingFrame
local template = panel:WaitForChild("Template") :: Frame
local message = panel:WaitForChild("Message") :: TextLabel
local close = panel:WaitForChild("Close") :: TextButton

local bar = decorHud:WaitForChild("Bar") :: Frame
local hint = bar:WaitForChild("Hint") :: TextLabel
local rotateButton = bar:WaitForChild("Rotate") :: TextButton
local removeButton = bar:WaitForChild("Remove") :: TextButton
local showButton = bar:WaitForChild("Show") :: TextButton
local doneButton = bar:WaitForChild("Done") :: TextButton

type Mode = "Place" | "Rotate" | "Remove" | "Display"
local editing = false
local mode: Mode = "Place"
local placingItem: string? = nil

local function decode(name: string): any
	local raw = player:GetAttribute(name)
	if typeof(raw) ~= "string" then
		return {}
	end
	local ok, value = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(value) == "table" then value else {}
end

local function placedCount(item: string): number
	local n = 0
	for _, p in decode("Decor") do
		if p.Item == item then
			n += 1
		end
	end
	return n
end

local function occupied(cx: number, cz: number): any
	for _, p in decode("Decor") do
		if p.X == cx and p.Z == cz then
			return p
		end
	end
	return nil
end

local function request(...: any): (boolean, string)
	local ok, result = pcall(remote.InvokeServer, remote, ...)
	if ok and typeof(result) == "table" then
		return result.ok == true, tostring(result.message)
	end
	return false, "Try again"
end

local function say(text: string, good: boolean)
	message.Text = text
	message.TextColor3 = if good then Color3.fromRGB(130, 230, 130) else Color3.fromRGB(255, 140, 120)
	if editing then
		hint.Text = text
	end
end

--------------------------------------------------------------------------------
-- Editing the roof
--------------------------------------------------------------------------------

local function setKiteButtonsVisible(visible: boolean)
	for _, name in { "Pull", "Launch" } do
		local b = hud:FindFirstChild(name)
		if b and b:IsA("GuiObject") then
			b.Visible = visible
		end
	end
end

local HINTS: { [Mode]: string } = {
	Place = "Tap your roof to place",
	Rotate = "Tap an item to turn it",
	Remove = "Tap an item to put it away",
	Display = "Tap a Kite Stand to change its kite",
}

local function setMode(newMode: Mode)
	mode = newMode
	local item = placingItem and D.Items[placingItem]
	hint.Text = if newMode == "Place" and item then "Tap your roof to place: " .. item.DisplayName else HINTS[newMode]
	for button, m in { [rotateButton] = "Rotate", [removeButton] = "Remove", [showButton] = "Display" } :: { [TextButton]: Mode } do
		button.BackgroundTransparency = if mode == m then 0 else 0.35
	end
end

local ghost = Instance.new("Part")
ghost.Name = "DecorGhost"
ghost.Anchored = true
ghost.CanCollide = false
ghost.CanQuery = false
ghost.CanTouch = false
ghost.CastShadow = false
ghost.Material = Enum.Material.Neon
ghost.Transparency = 0.6
ghost.Size = Vector3.new(D.Cell - 0.4, 0.2, D.Cell - 0.4)

local function startEditing(item: string?)
	placingItem = item
	editing = true
	player:SetAttribute("EditingDecor", true)
	decorGui.Enabled = false
	bar.Visible = true
	setKiteButtonsVisible(false)
	setMode(if item then "Place" else "Rotate")
	ghost.Parent = workspace
end

local function stopEditing()
	if not editing then
		return
	end
	editing = false
	placingItem = nil
	player:SetAttribute("EditingDecor", nil)
	bar.Visible = false
	ghost.Parent = nil
	setKiteButtonsVisible(true)
end

local function myRoof(): BasePart?
	local id = player:GetAttribute("RooftopId")
	for _, roof in CollectionService:GetTagged(Config.Rooftop.Tag) do
		if roof:GetAttribute("RooftopId") == id and roof:IsA("BasePart") then
			return roof
		end
	end
	return nil
end

-- The cell under a screen point, on the player's own roof.
-- viewport = true for GetMouseLocation (includes the top bar inset); false for InputObject positions.
local function cellAtScreen(position: Vector2, viewport: boolean): (number?, number?, BasePart?)
	local roof = myRoof()
	local camera = workspace.CurrentCamera
	if not roof or not camera then
		return nil, nil, nil
	end
	local ray = if viewport
		then camera:ViewportPointToRay(position.X, position.Y)
		else camera:ScreenPointToRay(position.X, position.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { roof.Parent or roof }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	if not hit then
		return nil, nil, roof
	end
	local localPoint = roof.CFrame:PointToObjectSpace(hit.Position)
	local cx, cz = DecorGrid.CellAt(D, localPoint.X, localPoint.Z)
	return cx, cz, roof
end

local function tapAt(position: Vector2)
	local cx, cz = cellAtScreen(position, false)
	if not cx or not cz then
		say("Tap on your own roof", false)
		return
	end
	if mode == "Place" then
		if not placingItem then
			return
		end
		local ok, text = request("Place", placingItem, cx, cz)
		say(text, ok)
		if ok and placedCount(placingItem) >= (decode("DecorOwned")[placingItem] or 0) then
			placingItem = nil -- placed all of them; keep editing in rotate mode
			setMode("Rotate")
		end
	else
		local ok, text = request(mode, cx, cz)
		say(text, ok)
	end
end

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if not editing or gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		tapAt(Vector2.new(input.Position.X, input.Position.Y))
	end
end)

RunService.RenderStepped:Connect(function()
	if not editing then
		return
	end
	local cx, cz, roof = cellAtScreen(UserInputService:GetMouseLocation(), true)
	if not cx or not cz or not roof then
		ghost.Transparency = 1
		return
	end
	local x, z = DecorGrid.Offset(D, cx, cz)
	ghost.CFrame = roof.CFrame * CFrame.new(x, roof.Size.Y / 2 + 0.1, z)
	local free = DecorGrid.IsValidCell(D, cx, cz) and not occupied(cx, cz)
	local good = if mode == "Place" then free else occupied(cx, cz) ~= nil
	ghost.Color = if good then Color3.fromRGB(90, 230, 110) else Color3.fromRGB(240, 80, 70)
	ghost.Transparency = 0.6
end)

rotateButton.Activated:Connect(function()
	setMode("Rotate")
end)
removeButton.Activated:Connect(function()
	setMode("Remove")
end)
showButton.Activated:Connect(function()
	setMode("Display")
end)
doneButton.Activated:Connect(stopEditing)

--------------------------------------------------------------------------------
-- DECOR menu
--------------------------------------------------------------------------------

local function rebuild()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local owned = decode("DecorOwned")
	for index, id in D.Order do
		local item = D.Items[id]
		local row = template:Clone()
		row.Name = id
		row.LayoutOrder = index
		row.Visible = true
		;(row:WaitForChild("Swatch") :: Frame).BackgroundColor3 = item.Color
		;(row:WaitForChild("ItemName") :: TextLabel).Text = item.DisplayName
		local have, used = owned[id] or 0, placedCount(id)
		;(row:WaitForChild("Detail") :: TextLabel).Text = string.format("Owned %d (on roof %d)", have, used)
		local buy = row:WaitForChild("Action") :: TextButton
		buy.Text = tostring(item.Price) .. " coins"
		buy.Activated:Connect(function()
			local ok, text = request("Buy", id)
			say(text, ok)
		end)
		local place = row:WaitForChild("Place") :: TextButton
		place.Visible = have > used
		place.Activated:Connect(function()
			startEditing(id)
		end)
		row.Parent = list
	end
end

(hud:WaitForChild("DecorButton") :: TextButton).Activated:Connect(function()
	if editing then
		stopEditing()
		return
	end
	decorGui.Enabled = not decorGui.Enabled
	if decorGui.Enabled then
		message.Text = "Buy decor, then PLACE it on your rooftop. Placed items save."
		message.TextColor3 = Color3.fromRGB(255, 217, 102)
		rebuild()
		for _, name in { "Shop", "KiteBook", "Capsule", "Duel" } do
			local gui = playerGui:FindFirstChild(name)
			if gui and gui:IsA("ScreenGui") then
				gui.Enabled = false
			end
		end
	end
end)
close.Activated:Connect(function()
	decorGui.Enabled = false
end)
for _, name in { "DecorOwned", "Decor" } do
	player:GetAttributeChangedSignal(name):Connect(function()
		if decorGui.Enabled then
			rebuild()
		end
	end)
end
-- Leave edit mode if the roof changes or a duel starts (the player is moved away).
player:GetAttributeChangedSignal("RooftopId"):Connect(stopEditing)
player:GetAttributeChangedSignal("DuelPad"):Connect(stopEditing)
