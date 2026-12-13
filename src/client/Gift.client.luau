--!strict
-- E7-3 (first step) kite gifts on the client. 🎁 GIFT in the Kite Book turns gift mode on: tapping an owned
-- kite (not the starter) opens the Gift picker; SEND asks the server (GiftRequest), which checks everything.
-- Menus.client sets LocalGiftKite when a card is tapped in gift mode (LocalGifting).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local G = Config.Gifts

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local bookGui = playerGui:WaitForChild("KiteBook") :: ScreenGui
local bookPanel = bookGui:WaitForChild("Panel") :: Frame
local bookMessage = bookPanel:WaitForChild("Message") :: TextLabel
local giftButton = bookPanel:WaitForChild("GiftButton") :: TextButton
local gui = playerGui:WaitForChild("Gift") :: ScreenGui
local panel = gui:WaitForChild("Panel") :: Frame
local title = panel:WaitForChild("Title") :: TextLabel
local message = panel:WaitForChild("Message") :: TextLabel
local list = panel:WaitForChild("List") :: ScrollingFrame
local template = panel:WaitForChild("Template") :: Frame
local close = panel:WaitForChild("Close") :: TextButton
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GiftRequest") :: RemoteFunction

local chosen: string? = nil
local busy = false

local function giftsLeft(): number
	local n = player:GetAttribute("GiftsLeft")
	return if typeof(n) == "number" then n else 0
end

local function setMode(on: boolean)
	player:SetAttribute("LocalGifting", on)
	giftButton.Text = if on then "CANCEL" else "🎁 GIFT"
	giftButton.BackgroundColor3 = if on then Color3.fromRGB(150, 155, 170) else Color3.fromRGB(255, 153, 191)
	if on then
		bookMessage.Text = string.format("Tap a kite to gift it (%d left today)", giftsLeft())
		bookMessage.TextColor3 = Color3.fromRGB(255, 180, 210)
	elseif bookMessage.Text:sub(1, 13) == "Tap a kite to" then
		bookMessage.Text = ""
	end
end

local function rebuild()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local kite = if chosen then Config.Kites.List[chosen] else nil
	title.Text = "Gift " .. (if kite then kite.DisplayName else "a kite")
	local others = 0
	for _, other in Players:GetPlayers() do
		if other ~= player then
			others += 1
			local row = template:Clone()
			row.Name = tostring(other.UserId)
			row.Visible = true
			local level = other:GetAttribute("Level")
			local lv = if typeof(level) == "number" then level else 1
			local nameLabel = row:WaitForChild("ItemName") :: TextLabel
			nameLabel.Text = other.DisplayName
			local detail = row:WaitForChild("Detail") :: TextLabel
			detail.Text = "Lv " .. lv .. (if lv < G.MinLevel then " - needs Lv " .. G.MinLevel else "")
			local action = row:WaitForChild("Action") :: TextButton
			local userId = other.UserId
			action.Activated:Connect(function()
				if busy or not chosen then
					return
				end
				busy = true
				local ok, res = pcall(function()
					return remote:InvokeServer(userId, chosen)
				end)
				busy = false
				local good = ok and typeof(res) == "table" and res.ok == true
				message.Text = if ok and typeof(res) == "table" then tostring(res.message) else "Try again"
				message.TextColor3 = if good then Color3.fromRGB(130, 230, 130) else Color3.fromRGB(255, 140, 120)
				if good then
					task.delay(1.2, function()
						gui.Enabled = false
					end)
				end
			end)
			row.Parent = list
		end
	end
	if others == 0 then
		message.Text = "Nobody else is here yet. Invite a friend!"
	end
end

giftButton.Activated:Connect(function()
	setMode(player:GetAttribute("LocalGifting") ~= true)
end)

player:GetAttributeChangedSignal("LocalGiftKite"):Connect(function()
	local id = player:GetAttribute("LocalGiftKite")
	player:SetAttribute("LocalGiftKite", nil)
	if typeof(id) ~= "string" then
		return
	end
	if id == Config.Kites.Starter then
		bookMessage.Text = "The starter kite can't be gifted"
		return
	end
	if giftsLeft() <= 0 then
		bookMessage.Text = "No gifts left today. Back tomorrow!"
		return
	end
	chosen = id
	message.Text = string.format("Pick who gets it (%d gifts left today)", giftsLeft())
	message.TextColor3 = Color3.fromRGB(255, 217, 102)
	rebuild()
	setMode(false)
	bookGui.Enabled = false
	gui.Enabled = true
end)

close.Activated:Connect(function()
	gui.Enabled = false
end)
bookGui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if not bookGui.Enabled then
		setMode(false)
	end
end)
Players.PlayerAdded:Connect(function()
	if gui.Enabled then
		rebuild()
	end
end)
Players.PlayerRemoving:Connect(function(left)
	if gui.Enabled then
		task.defer(function()
			if left.Parent == nil then
				rebuild()
			end
		end)
	end
end)
setMode(false)
