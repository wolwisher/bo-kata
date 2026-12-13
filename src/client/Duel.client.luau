--!strict
-- E7-2 duels on the client: the DUEL menu (players to challenge), the invite popup, the duel timer and
-- the GIVE UP button. The server decides everything (DuelService); this only sends requests.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("HUD")
local duelGui = playerGui:WaitForChild("Duel") :: ScreenGui
local duelHud = playerGui:WaitForChild("DuelHud") :: ScreenGui
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DuelRequest") :: RemoteEvent

local panel = duelGui:WaitForChild("Panel") :: Frame
local list = panel:WaitForChild("List") :: ScrollingFrame
local template = panel:WaitForChild("Template") :: Frame
local message = panel:WaitForChild("Message") :: TextLabel
local close = panel:WaitForChild("Close") :: TextButton

local invite = duelHud:WaitForChild("Invite") :: Frame
local inviteText = invite:WaitForChild("Text") :: TextLabel
local accept = invite:WaitForChild("Accept") :: TextButton
local decline = invite:WaitForChild("Decline") :: TextButton
local timer = duelHud:WaitForChild("Timer") :: TextLabel
local forfeit = duelHud:WaitForChild("Forfeit") :: TextButton

local function nameOf(userId: number): string
	local p = Players:GetPlayerByUserId(userId)
	return if p then p.DisplayName else "Someone"
end

local function hudFeed(text: string)
	local feed = hud:FindFirstChild("Feed")
	if feed and feed:IsA("TextLabel") then
		feed.Text = text
	end
	message.Text = text
end

--------------------------------------------------------------------------------
-- Challenge menu
--------------------------------------------------------------------------------

local function rebuild()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local others = 0
	for _, other in Players:GetPlayers() do
		if other ~= player then
			others += 1
			local row = template:Clone()
			row.Name = tostring(other.UserId)
			row.Visible = true
			local level = other:GetAttribute("Level")
			;(row:WaitForChild("ItemName") :: TextLabel).Text = other.DisplayName
			local detail = "Lv " .. (if typeof(level) == "number" then tostring(level) else "1")
			if other:GetAttribute("DuelWith") ~= nil then
				detail ..= " - in a duel"
			elseif typeof(player:GetAttribute("TeamId")) == "number" and other:GetAttribute("TeamId") == player:GetAttribute("TeamId") then
				detail ..= " - teammate"
			end
			;(row:WaitForChild("Detail") :: TextLabel).Text = detail
			local action = row:WaitForChild("Action") :: TextButton
			local userId = other.UserId
			action.Activated:Connect(function()
				remote:FireServer("Challenge", userId)
			end)
			row.Parent = list
		end
	end
	if others == 0 then
		message.Text = "Nobody else is here yet. Invite a friend!"
	end
end

(hud:WaitForChild("DuelButton") :: TextButton).Activated:Connect(function()
	duelGui.Enabled = not duelGui.Enabled
	if duelGui.Enabled then
		message.Text = ""
		rebuild()
		for _, name in { "Shop", "KiteBook", "Capsule" } do
			local gui = playerGui:FindFirstChild(name)
			if gui and gui:IsA("ScreenGui") then
				gui.Enabled = false
			end
		end
	end
end)
close.Activated:Connect(function()
	duelGui.Enabled = false
end)
Players.PlayerAdded:Connect(function()
	if duelGui.Enabled then
		rebuild()
	end
end)
Players.PlayerRemoving:Connect(function()
	if duelGui.Enabled then
		task.defer(rebuild)
	end
end)

--------------------------------------------------------------------------------
-- Invite popup
--------------------------------------------------------------------------------

local inviteFrom: number? = nil
local inviteToken = 0

local function answer(yes: boolean)
	if inviteFrom then
		remote:FireServer("Answer", inviteFrom, yes)
	end
	inviteFrom = nil
	invite.Visible = false
end
accept.Activated:Connect(function()
	answer(true)
end)
decline.Activated:Connect(function()
	answer(false)
end)

--------------------------------------------------------------------------------
-- Duel timer
--------------------------------------------------------------------------------

local duelEnds: number? = nil
local opponentName = ""

forfeit.Activated:Connect(function()
	remote:FireServer("Forfeit")
end)

task.spawn(function()
	while true do
		if duelEnds then
			local left = math.max(0, duelEnds - workspace:GetServerTimeNow())
			timer.Text = string.format("DUEL vs %s  %d:%02d", opponentName, math.floor(left / 60), math.floor(left % 60))
		end
		task.wait(0.25)
	end
end)

remote.OnClientEvent:Connect(function(kind: string, a: any, b: any)
	if kind == "Invite" and typeof(a) == "number" then
		inviteFrom = a
		inviteToken += 1
		local token = inviteToken
		inviteText.Text = nameOf(a) .. " challenges you to a duel!"
		invite.Visible = true
		task.delay(if typeof(b) == "number" then b else 15, function()
			if inviteToken == token then
				inviteFrom = nil
				invite.Visible = false
			end
		end)
	elseif kind == "Info" then
		hudFeed(tostring(a))
	elseif kind == "Start" and typeof(a) == "number" and typeof(b) == "number" then
		duelGui.Enabled = false
		invite.Visible = false
		opponentName = nameOf(a)
		duelEnds = b
		timer.Visible = true
		forfeit.Visible = true
		hudFeed("Duel! Launch from your glowing pad. First cut wins.")
	elseif kind == "End" then
		duelEnds = nil
		timer.Visible = false
		forfeit.Visible = false
		local text = if a == "Won" then "You won the duel!" elseif a == "Lost" then "You lost the duel" else "Duel draw"
		hudFeed(text .. " (" .. tostring(b) .. ")")
	end
end)
