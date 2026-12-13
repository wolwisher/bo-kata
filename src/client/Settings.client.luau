--!strict
-- E11-3 settings menu: ⚙ on the HUD opens it; each row toggles a saved setting through SettingsRequest.
-- Current values are the player attributes Set_<key> (published by DataService). This script also does
-- what two of them mean on this client: Music plays Config.Music, and Effects turns kite trails, particles and
-- lights on or off locally (handy on slower phones). Sounds and Shake are read by Effects.client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.Settings

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("HUD")
local gui = playerGui:WaitForChild("Settings") :: ScreenGui
local panel = gui:WaitForChild("Panel") :: Frame
local close = panel:WaitForChild("Close") :: TextButton
local openButton = hud:WaitForChild("SettingsButton") :: TextButton
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SettingsRequest") :: RemoteEvent

local function value(key: string): boolean
	local v = player:GetAttribute("Set_" .. key)
	if typeof(v) == "boolean" then
		return v
	end
	return C.Defaults[key] ~= false
end

local function refresh()
	for i = 1, 4 do
		local row = panel:WaitForChild("Row" .. i) :: Frame
		local key = C.Order[i]
		row.Visible = key ~= nil
		if key then
			(row:WaitForChild("Name") :: TextLabel).Text = C.Labels[key] or key
			local toggle = row:WaitForChild("Toggle") :: TextButton
			local on = value(key)
			toggle.Text = if on then "ON" else "OFF"
			toggle.BackgroundColor3 = if on then Color3.fromRGB(115, 230, 140) else Color3.fromRGB(150, 155, 170)
		end
	end
end

for i = 1, 4 do
	local row = panel:WaitForChild("Row" .. i) :: Frame
	local toggle = row:WaitForChild("Toggle") :: TextButton
	toggle.Activated:Connect(function()
		local key = C.Order[i]
		if key then
			local on = not value(key)
			player:SetAttribute("Set_" .. key, on) -- show it at once; the server saves and confirms
			remote:FireServer(key, on)
			refresh()
		end
	end)
end

openButton.Activated:Connect(function()
	gui.Enabled = not gui.Enabled
	if gui.Enabled then
		for _, name in { "Shop", "KiteBook", "Capsule", "Duel", "Decor" } do -- one menu at a time
			local other = playerGui:FindFirstChild(name)
			if other and other:IsA("ScreenGui") then
				other.Enabled = false
			end
		end
		refresh()
	end
end)
close.Activated:Connect(function()
	gui.Enabled = false
end)
for _, name in { "Shop", "KiteBook", "Capsule", "Duel", "Decor" } do
	local other = playerGui:WaitForChild(name, 10)
	if other and other:IsA("ScreenGui") then
		other:GetPropertyChangedSignal("Enabled"):Connect(function()
			if other.Enabled then
				gui.Enabled = false
			end
		end)
	end
end

-- Music
local music: Sound? = nil
if Config.Music.Id ~= 0 then
	local sound = Instance.new("Sound")
	sound.Name = "BK_Music"
	sound.SoundId = "rbxassetid://" .. tostring(Config.Music.Id)
	sound.Volume = Config.Music.Volume
	sound.Looped = true
	sound.Parent = SoundService
	music = sound
end
local function applyMusic()
	local sound = music
	if sound then
		if value("Music") and not sound.IsPlaying then
			sound:Play()
		elseif not value("Music") and sound.IsPlaying then
			sound:Stop()
		end
	end
end

-- Effects: kite trails, particles and lights (all kites, flying and loose), local only
local turnedOff: { [Instance]: boolean } = {} -- only re-enable what this setting switched off
local function setEffect(inst: Instance, on: boolean)
	if inst:IsA("Trail") or inst:IsA("ParticleEmitter") or inst:IsA("Light") or inst:IsA("Sparkles") then
		local fx = inst :: any
		if not on and fx.Enabled then
			fx.Enabled = false
			turnedOff[inst] = true
		elseif on and turnedOff[inst] then
			fx.Enabled = true
			turnedOff[inst] = nil
		end
	end
end
local function applyEffects()
	local on = value("Effects")
	for inst in turnedOff do -- forget effects whose kite is gone
		if not inst.Parent then
			turnedOff[inst] = nil
		end
	end
	for _, name in { "Kites", "LooseKites" } do
		local folder = workspace:FindFirstChild(name)
		if folder then
			for _, inst in folder:GetDescendants() do
				setEffect(inst, on)
			end
		end
	end
end
for _, name in { "Kites", "LooseKites" } do
	task.spawn(function()
		local folder = workspace:WaitForChild(name, 30)
		if folder then
			folder.DescendantAdded:Connect(function(inst)
				if not value("Effects") then
					task.defer(setEffect, inst, false)
				end
			end)
		end
	end)
end

for _, key in C.Order do
	player:GetAttributeChangedSignal("Set_" .. key):Connect(function()
		refresh()
		applyMusic()
		applyEffects()
	end)
end
refresh()
applyMusic()
applyEffects()
