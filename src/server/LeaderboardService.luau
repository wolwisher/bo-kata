--!strict
-- E8-3 leaderboards.
-- Server board: a leaderstats folder per player (Cuts all-time, Level), mirrored from DataService attributes.
-- Weekly global board: an OrderedDataStore per week of most cuts, shown on a SurfaceGui in the city.
-- Cuts are batched and added every Config.Leaderboard.FlushSeconds to stay inside DataStore budgets.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Progression = require(Shared:WaitForChild("Progression"))

local L = Config.Leaderboard

local LeaderboardService = {}

local pending: { [number]: number } = {} -- UserId -> cuts not yet sent
local names: { [number]: string } = {}
local rows: { TextLabel } = {}
local footer: TextLabel? = nil

local function storeFor(week: number): any
	local ok, store = pcall(function()
		return DataStoreService:GetOrderedDataStore(L.StoreName .. "_W" .. week)
	end)
	return if ok then store else nil
end

--------------------------------------------------------------------------------
-- Server board (leaderstats)
--------------------------------------------------------------------------------

local function mirror(player: Player, folder: Folder, attribute: string)
	local value = Instance.new("IntValue")
	value.Name = attribute
	value.Parent = folder
	local function update()
		local n = player:GetAttribute(attribute)
		value.Value = if typeof(n) == "number" then n else 0
	end
	player:GetAttributeChangedSignal(attribute):Connect(update)
	update()
end

local function addLeaderstats(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	mirror(player, folder, "Cuts")
	mirror(player, folder, "Level")
	folder.Parent = player
end

--------------------------------------------------------------------------------
-- Weekly global board
--------------------------------------------------------------------------------

function LeaderboardService.AddCut(player: Player)
	pending[player.UserId] = (pending[player.UserId] or 0) + 1
end

local function flush(userId: number?)
	local week = Progression.WeekId(os.time())
	local store = storeFor(week)
	if not store then
		return
	end
	local batch: { [number]: number } = pending
	if userId then
		batch = {}
		batch[userId] = pending[userId] or 0
	end
	for id, count in batch do
		if count > 0 then
			pending[id] = nil
			local ok = pcall(function()
				store:IncrementAsync(tostring(id), count)
			end)
			if not ok then
				pending[id] = (pending[id] or 0) + count -- try again next flush
			end
		end
	end
end

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		names[userId] = player.DisplayName
		return player.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	names[userId] = if ok and name then name else "Player"
	return names[userId]
end

local function timeLeft(): string
	local left = math.max(0, Progression.WeekEnds(os.time()) - os.time())
	local d, h = math.floor(left / 86400), math.floor(left % 86400 / 3600)
	return string.format("Resets in %dd %dh (Monday 00:00 UTC)", d, h)
end

local function refresh()
	local store = storeFor(Progression.WeekId(os.time()))
	local entries: { any }? = nil
	if store then
		local ok, result = pcall(function()
			return store:GetSortedAsync(false, L.Rows):GetCurrentPage()
		end)
		if ok then
			entries = result
		end
	end
	for i, label in rows do
		local entry = entries and entries[i]
		if entry then
			local id = tonumber(entry.key) or 0
			label.Text = string.format("%d. %s   %d", i, nameOf(id), entry.value)
		else
			label.Text = string.format("%d. -", i)
		end
	end
	if footer then
		footer.Text = if entries
			then timeLeft()
			else "Board offline (in Studio: Game Settings > Security > Enable Studio Access to API Services)"
	end
end

local function buildBoard()
	local city = workspace:FindFirstChild("City")
	local board = city and city:FindFirstChild(L.BoardName)
	if not board or not board:IsA("BasePart") then
		warn("[Leaderboard] no " .. L.BoardName .. " part in Workspace.City; weekly board not shown")
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Board"
	gui.Face = Enum.NormalId.Back -- the back face looks toward the city
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 4)
	layout.Parent = gui

	local function label(order: number, text: string, height: number, color: Color3): TextLabel
		local t = Instance.new("TextLabel")
		t.LayoutOrder = order
		t.Size = UDim2.new(0.94, 0, 0, height)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.TextColor3 = color
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.Text = text
		t.Parent = gui
		return t
	end

	local title = label(0, "Top cutters this week", 60, Color3.fromRGB(255, 196, 0))
	title.TextXAlignment = Enum.TextXAlignment.Center
	for i = 1, L.Rows do
		table.insert(rows, label(i, i .. ". -", 30, if i <= 3 then Color3.fromRGB(255, 240, 200) else Color3.new(1, 1, 1)))
	end
	footer = label(L.Rows + 1, "", 22, Color3.fromRGB(170, 175, 190))
	gui.Parent = board
end

function LeaderboardService.Start()
	for _, player in Players:GetPlayers() do
		addLeaderstats(player)
	end
	Players.PlayerAdded:Connect(addLeaderstats)
	Players.PlayerRemoving:Connect(function(player)
		local userId = player.UserId
		task.spawn(function()
			flush(userId)
		end)
	end)
	game:BindToClose(function()
		if next(pending) then
			flush(nil)
		end
	end)

	buildBoard()
	task.spawn(function()
		local sinceRefresh = math.huge
		while true do
			if sinceRefresh >= L.RefreshSeconds then
				sinceRefresh = 0
				refresh()
			end
			task.wait(L.FlushSeconds)
			sinceRefresh += L.FlushSeconds
			flush(nil)
		end
	end)
end

return LeaderboardService
