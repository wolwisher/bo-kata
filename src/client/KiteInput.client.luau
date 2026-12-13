--!strict
-- Bo Kata! input (E1-2, E1-4, steering). Sends intent only: "Launch", "Land",
-- "Pull" true/false and "Steer" -1..1. The server decides what that does to the kite.
-- Phone: hold PULL, drag sideways on it to steer; tap LAUNCH.
-- PC: hold left mouse (drag sideways to steer) or F to pull, Z/C to steer, E to launch/land.
-- Gamepad: hold R2 to pull, L1/R1 to steer, X to launch/land.
-- E15-2: 🌀 LOOP (R, gamepad D-pad up) asks for a kite loop while flying.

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
local trickButton = hud:WaitForChild("Trick") :: TextButton
local pressScale = pullButton:WaitForChild("PressScale") :: UIScale
local pullColor = pullButton.BackgroundColor3
local pullHeldColor = pullColor:Lerp(Color3.new(0, 0, 0), 0.35)

local MOUSE = "mouse"

local function kiteState(): string
	local s = player:GetAttribute("KiteState")
	return if typeof(s) == "string" then s else "Idle"
end

--------------------------------------------------------------------------------
-- Pull
--------------------------------------------------------------------------------

-- Every input currently holding "pull" (a key, the mouse, a finger on the button).
-- Pulling is on while at least one is held, so mixing inputs never gets stuck.
local pullSources: { [any]: boolean } = {}
local sentPulling = false

local function refreshPull()
	local pulling = next(pullSources) ~= nil
	pullButton.BackgroundColor3 = if pulling then pullHeldColor else pullColor
	pressScale.Scale = if pulling then UI.PullPressedScale else 1
	player:SetAttribute("LocalPulling", pulling) -- local only, read by the tutorial
	if pulling ~= sentPulling then
		sentPulling = pulling
		kiteInput:FireServer("Pull", pulling)
	end
end

local function setPullSource(source: any, held: boolean)
	if held then
		pullSources[source] = true
	else
		pullSources[source] = nil
	end
	refreshPull()
end

--------------------------------------------------------------------------------
-- Steer
--------------------------------------------------------------------------------

local steerKeysHeld: { [Enum.KeyCode]: number } = {}
local dragSource: any = nil -- the touch InputObject or MOUSE doing a drag-steer
local dragStartX = 0
local dragSteer = 0
local sentSteer = 0

local function refreshSteer()
	local keySteer = 0
	for _, direction in steerKeysHeld do
		keySteer += direction
	end
	local steer = math.clamp(keySteer + dragSteer, -1, 1)
	player:SetAttribute("LocalSteer", steer) -- local only, read by the tutorial
	local changedEnough = math.abs(steer - sentSteer) >= UI.SteerSendStep
	local toRest = steer == 0 and sentSteer ~= 0
	local toFull = math.abs(steer) == 1 and steer ~= sentSteer
	if changedEnough or toRest or toFull then
		sentSteer = steer
		kiteInput:FireServer("Steer", steer)
	end
end

local function beginDrag(source: any, x: number)
	if dragSource == nil then
		dragSource = source
		dragStartX = x
		dragSteer = 0
	end
end

local function endDrag(source: any)
	if dragSource == source then
		dragSource = nil
		dragSteer = 0
		refreshSteer()
	end
end

local function updateDrag(x: number)
	dragSteer = math.clamp((x - dragStartX) / UI.DragSteerPixels, -1, 1)
	refreshSteer()
end

--------------------------------------------------------------------------------
-- Shared
--------------------------------------------------------------------------------

local function clearAll()
	table.clear(pullSources)
	table.clear(steerKeysHeld)
	dragSource = nil
	dragSteer = 0
	refreshPull()
	refreshSteer()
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
-- The mouse always uses the MOUSE source, so releasing it anywhere ends the pull.
pullButton.InputBegan:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.Touch then
		setPullSource(input, true)
		beginDrag(input, input.Position.X)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		setPullSource(MOUSE, true)
		beginDrag(MOUSE, input.Position.X)
	end
end)

launchButton.Activated:Connect(toggleLaunch)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.UserInputType == UI.PullMouseButton then
		if player:GetAttribute("EditingDecor") == true then
			return -- E6-2: clicks place decor while editing the roof
		end
		setPullSource(MOUSE, true)
		beginDrag(MOUSE, input.Position.X)
	elseif table.find(UI.PullKeys, input.KeyCode) then
		setPullSource(input.KeyCode, true)
	elseif table.find(UI.SteerLeftKeys, input.KeyCode) then
		steerKeysHeld[input.KeyCode] = -1
		refreshSteer()
	elseif table.find(UI.SteerRightKeys, input.KeyCode) then
		steerKeysHeld[input.KeyCode] = 1
		refreshSteer()
	elseif table.find(UI.LaunchKeys, input.KeyCode) then
		toggleLaunch()
	elseif table.find(UI.TrickKeys, input.KeyCode) and kiteState() == "Flying" then
		kiteInput:FireServer("Trick")
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject)
	if dragSource == MOUSE and input.UserInputType == Enum.UserInputType.MouseMovement then
		updateDrag(input.Position.X)
	elseif dragSource ~= nil and input == dragSource then
		updateDrag(input.Position.X)
	end
end)

-- Ends are handled even when the GUI ate the event, so a release is never missed.
UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == UI.PullMouseButton then
		setPullSource(MOUSE, false)
		endDrag(MOUSE)
	elseif table.find(UI.PullKeys, input.KeyCode) then
		setPullSource(input.KeyCode, false)
	elseif steerKeysHeld[input.KeyCode] then
		steerKeysHeld[input.KeyCode] = nil
		refreshSteer()
	elseif input.UserInputType == Enum.UserInputType.Touch then
		setPullSource(input, false)
		endDrag(input)
	end
end)

UserInputService.WindowFocusReleased:Connect(clearAll)
UserInputService.TextBoxFocused:Connect(clearAll)

-- A kite that is not flying cannot be pulled or steered.
local function refreshTrick()
	trickButton.Visible = kiteState() == "Flying"
end
trickButton.Activated:Connect(function()
	if kiteState() == "Flying" then
		kiteInput:FireServer("Trick")
	end
end)
refreshTrick()

player:GetAttributeChangedSignal("KiteState"):Connect(function()
	refreshTrick()
	if kiteState() ~= "Flying" then
		clearAll()
	end
end)
