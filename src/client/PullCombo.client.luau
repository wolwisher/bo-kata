--!strict
-- Pull combo display: "TUG x3!" above the PULL button while quick tugs are chained (the server
-- counts them and sets the PullCombo attribute; see Config.PullCombo).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "PullComboGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4
gui.Parent = playerGui

local label = Instance.new("TextLabel")
label.Name = "Combo"
label.AnchorPoint = Vector2.new(1, 1)
label.Position = UDim2.new(1, -24, 1, -210) -- just above the PULL button (bottom right)
label.Size = UDim2.fromOffset(170, 48)
label.BackgroundTransparency = 1
label.Font = Enum.Font.GothamBlack
label.TextScaled = true
label.TextColor3 = Color3.fromRGB(255, 220, 70)
label.TextStrokeTransparency = 0.2
label.Text = ""
label.Visible = false
label.Parent = gui

local scale = Instance.new("UIScale")
scale.Parent = label

local COLORS = {
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(255, 230, 90),
	Color3.fromRGB(255, 170, 60),
	Color3.fromRGB(255, 100, 60),
	Color3.fromRGB(255, 60, 140),
}

player:GetAttributeChangedSignal("PullCombo"):Connect(function()
	local n = player:GetAttribute("PullCombo")
	if typeof(n) ~= "number" or n < 2 then
		label.Visible = false
		return
	end
	label.Text = (if n >= 5 then "MAX TUG x" else "TUG x") .. n .. "!"
	label.TextColor3 = COLORS[math.clamp(n, 1, #COLORS)]
	label.Visible = true
	scale.Scale = 1.4
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end)
