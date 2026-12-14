--!strict
-- Small things that make the game feel better:
--  * Buttons grow a little on hover and squish when pressed.
--  * A playtime gift chip (top centre): "Gift 50 coins in 3:20", and a toast when a gift arrives.
--  * One friendly reminder per visit, after a while, to favourite the game.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

--------------------------------------------------------------------------------
-- Button feel
--------------------------------------------------------------------------------
local QUICK = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local hooked: { [GuiButton]: boolean } = {}

local function hook(button: GuiButton)
	if hooked[button] or button:FindFirstChildOfClass("UIScale") then
		return
	end
	hooked[button] = true
	-- A soft top-to-bottom shine and a dark outline on solid buttons, so they look like buttons.
	if button:IsA("TextButton") and button.BackgroundTransparency < 0.5 then
		if not button:FindFirstChildOfClass("UIGradient") then
			local shine = Instance.new("UIGradient")
			shine.Name = "Shine"
			shine.Rotation = 90
			shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 210))
			shine.Parent = button
		end
		if not button:FindFirstChildOfClass("UIStroke") then
			local outline = Instance.new("UIStroke")
			outline.Name = "Outline"
			outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			outline.Color = Color3.fromRGB(25, 25, 40)
			outline.Thickness = 2
			outline.Transparency = 0.35
			outline.Parent = button
		end
	end
	local scale = Instance.new("UIScale")
	scale.Name = "PressScale"
	scale.Parent = button
	local function to(value: number)
		TweenService:Create(scale, QUICK, { Scale = value }):Play()
	end
	button.MouseEnter:Connect(function()
		to(1.05)
	end)
	button.MouseLeave:Connect(function()
		to(1)
	end)
	button.MouseButton1Down:Connect(function()
		to(0.93)
	end)
	button.MouseButton1Up:Connect(function()
		to(1)
	end)
	button.Destroying:Connect(function()
		hooked[button] = nil
	end)
end

for _, d in playerGui:GetDescendants() do
	if d:IsA("GuiButton") then
		hook(d)
	end
end
playerGui.DescendantAdded:Connect(function(d)
	if d:IsA("GuiButton") then
		hook(d)
	end
end)

--------------------------------------------------------------------------------
-- Playtime gift chip, toasts and the favourite reminder
--------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "PolishGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 3
gui.Parent = playerGui

local chip = Instance.new("TextLabel")
chip.Name = "GiftChip"
chip.AnchorPoint = Vector2.new(0.5, 0)
chip.Position = UDim2.new(0.5, 0, 0, 96) -- top centre, under the round / wind banner (bottom left is the phone thumbstick)
chip.Size = UDim2.fromOffset(180, 26)
chip.BackgroundColor3 = Color3.fromRGB(30, 34, 52)
chip.BackgroundTransparency = 0.2
chip.TextColor3 = Color3.fromRGB(255, 225, 120)
chip.Font = Enum.Font.GothamBold
chip.TextScaled = true
chip.Visible = false
chip.Parent = gui
local chipCorner = Instance.new("UICorner")
chipCorner.CornerRadius = UDim.new(0, 15)
chipCorner.Parent = chip
local chipPad = Instance.new("UIPadding")
chipPad.PaddingLeft = UDim.new(0, 10)
chipPad.PaddingRight = UDim.new(0, 10)
chipPad.PaddingTop = UDim.new(0, 4)
chipPad.PaddingBottom = UDim.new(0, 4)
chipPad.Parent = chip

local toast = Instance.new("TextLabel")
toast.Name = "Toast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, -60)
toast.Size = UDim2.fromOffset(340, 44)
toast.BackgroundColor3 = Color3.fromRGB(255, 200, 60)
toast.TextColor3 = Color3.fromRGB(40, 30, 10)
toast.Font = Enum.Font.GothamBlack
toast.TextScaled = true
toast.Text = ""
toast.Visible = false -- only shown while a toast is on screen
toast.Parent = gui
local toastCorner = Instance.new("UICorner")
toastCorner.CornerRadius = UDim.new(0, 14)
toastCorner.Parent = toast
local toastPad = Instance.new("UIPadding")
toastPad.PaddingLeft = UDim.new(0, 12)
toastPad.PaddingRight = UDim.new(0, 12)
toastPad.PaddingTop = UDim.new(0, 6)
toastPad.PaddingBottom = UDim.new(0, 6)
toastPad.Parent = toast

local toastBusy = false
local function showToast(text: string, seconds: number)
	task.spawn(function()
		while toastBusy do
			task.wait(0.2)
		end
		toastBusy = true
		toast.Text = text
		toast.Visible = true
		local slide = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(toast, slide, { Position = UDim2.new(0.5, 0, 0, 70) }):Play()
		task.wait(seconds)
		TweenService:Create(toast, TweenInfo.new(0.25), { Position = UDim2.new(0.5, 0, 0, -60) }):Play()
		task.wait(0.3)
		toast.Visible = false
		toastBusy = false
	end)
end

player:GetAttributeChangedSignal("PlaytimeGiftClaimed"):Connect(function()
	local coins = player:GetAttribute("PlaytimeGiftClaimed")
	if typeof(coins) == "number" then
		showToast("🎁 Playtime gift: +" .. coins .. " coins!", 3)
	end
end)

task.spawn(function()
	while gui.Parent do
		local at = player:GetAttribute("PlaytimeNextAt")
		local coins = player:GetAttribute("PlaytimeNextCoins")
		if typeof(at) == "number" and typeof(coins) == "number" then
			local left = math.max(0, math.floor(at - workspace:GetServerTimeNow()))
			chip.Text = string.format("🎁 %d coins in %d:%02d", coins, left // 60, left % 60)
			chip.Visible = true
		else
			chip.Visible = false
		end
		task.wait(1)
	end
end)

task.delay(Config.PlaytimeGifts.FavouriteReminderMinutes * 60, function()
	showToast("Enjoying it? Tap ⭐ Favorite on the game page!", 6)
end)
