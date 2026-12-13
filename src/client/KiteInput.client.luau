--!strict
-- Bo Kata! input (E1-2, E1-4). Sends intent only: "Launch", "Land", and "Pull" true/false.
-- The server decides what that intent does to the kite.
-- Phone: PULL and LAUNCH buttons in StarterGui.HUD (multi-touch safe).
-- PC: hold left mouse or F to pull, E to launch/land. Gamepad: hold R2 to pull, X to launch/land.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local kiteInput = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("KiteInput") :: RemoteEvent

local UI = Config.UI
local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local pullButton = hud:WaitForChild("Pull") :: TextButton
local launchButton = hud:WaitForChild("Launch") :: TextButton
local pressScale = pullButton:WaitForChild("PressScale") :: UIScale
local pullColor = pullButton.BackgroundColor3
local pullHeldColor = pullColor:Lerp(Color3.new(0, 0, 0), 0.35)

-- Every input currently holding "pull" (a key, the mouse, a finger on the button).
-- Pulling is on while at least one is held, so mixing inputs never gets stuck.
local pullSources: { [any]: boolean } = {}
local sentPulling = false

local function kiteState(): string
	local s = player:GetAttribute("KiteState")
	return if typeof(s) == "string" then s else "Idle"
end

local function refreshPull()
	local pulling = next(pullSources) ~= nil
	pullButton.BackgroundColor3 = if pulling then pullHeldColor else pullColor
	pressScale.Scale = if pulling then UI.PullPressedScale else 1
	if pulling ~= sentPulling then
		sentPulling = pulling
		kiteInput:FireServer("Pull", pulling)
	end
end

local function setSource(source: any, held: boolean)
	if held then
		pullSources[source] = true
	else
		pullSources[source] = nil
	end
	refreshPull()
end

local function clearSources()
	table.clear(pullSources)
	refreshPull()
end

local function toggleLaunch()
	local state = kiteState()
	if state == "Flying" or state == "Crashed" then
		kiteInput:FireServer("Land")
	else
		kiteInput:FireServer("Launch")
	end
end

-- On-screen pull button: each touch is its own source, so two thumbs work.
pullButton.InputBegan:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		setSource(input, true)
	end
end)
pullButton.InputEnded:Connect(function(input: InputObject)
	setSource(input, false)
end)

launchButton.Activated:Connect(toggleLaunch)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.UserInputType == UI.PullMouseButton then
		setSource("mouse", true)
	elseif table.find(UI.PullKeys, input.KeyCode) then
		setSource(input.KeyCode, true)
	elseif table.find(UI.LaunchKeys, input.KeyCode) then
		toggleLaunch()
	end
end)

-- Ends are handled even when the GUI ate the event, so a release is never missed.
UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == UI.PullMouseButton then
		setSource("mouse", false)
	elseif table.find(UI.PullKeys, input.KeyCode) then
		setSource(input.KeyCode, false)
	elseif input.UserInputType == Enum.UserInputType.Touch then
		-- A finger that slid off the button and lifted elsewhere.
		setSource(input, false)
	end
end)

UserInputService.WindowFocusReleased:Connect(clearSources)
UserInputService.TextBoxFocused:Connect(clearSources)

-- A kite that is not flying cannot be pulled.
player:GetAttributeChangedSignal("KiteState"):Connect(function()
	if kiteState() ~= "Flying" then
		clearSources()
	end
end)
