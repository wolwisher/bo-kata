--!strict
-- Bo Kata! fight effects (E2-1 tension bars, E2-3 "Bo kata!" moment). Display only.
-- Listens to Remotes.KiteEvents from the server and reads fight attributes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local kiteEvents = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("KiteEvents") :: RemoteEvent
local FX = Config.Effects

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local pechPanel = hud:WaitForChild("Pech") :: Frame
local youFill = pechPanel:WaitForChild("You"):WaitForChild("Fill") :: Frame
local rivalFill = pechPanel:WaitForChild("Rival"):WaitForChild("Fill") :: Frame
local gripFill = pechPanel:WaitForChild("Grip"):WaitForChild("Fill") :: Frame
local rivalLabel = pechPanel:WaitForChild("RivalLabel") :: TextLabel
local banner = hud:WaitForChild("Banner") :: TextLabel
local bannerScale = banner:WaitForChild("PopScale") :: UIScale
local feed = hud:WaitForChild("Feed") :: TextLabel

local function nameOf(userId: number): string
	local p = Players:GetPlayerByUserId(userId)
	return if p then p.DisplayName else "Someone"
end

local function fraction(p: Player?, attribute: string): number
	local value = if p then p:GetAttribute(attribute) else nil
	return if typeof(value) == "number" then math.clamp(value, 0, 1) else 0
end

--------------------------------------------------------------------------------
-- Tension bars (E2-1): you, your rival, and your grip.
--------------------------------------------------------------------------------

RunService.RenderStepped:Connect(function()
	local opponentId = player:GetAttribute("PechWith")
	local inFight = typeof(opponentId) == "number" and opponentId ~= 0
	pechPanel.Visible = inFight
	if not inFight then
		return
	end
	local rival = Players:GetPlayerByUserId(opponentId :: number)
	rivalLabel.Text = if rival then string.upper(string.sub(rival.DisplayName, 1, 8)) else "RIVAL"
	youFill.Size = UDim2.fromScale(fraction(player, "StringHealth"), 1)
	rivalFill.Size = UDim2.fromScale(fraction(rival, "StringHealth"), 1)
	gripFill.Size = UDim2.fromScale(fraction(player, "Grip"), 1)
end)

--------------------------------------------------------------------------------
-- "Bo kata!" moment (E2-3): banner, sound, camera shake.
--------------------------------------------------------------------------------

local shakeUntil = 0
local bannerToken = 0
local feedToken = 0

local function showBanner(text: string, color: Color3)
	bannerToken += 1
	local token = bannerToken
	banner.Text = text
	banner.TextColor3 = color
	banner.Visible = true
	bannerScale.Scale = 0.3
	TweenService:Create(bannerScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(FX.BannerTime, function()
		if bannerToken == token then
			banner.Visible = false
		end
	end)
end

local function showFeed(text: string)
	feedToken += 1
	local token = feedToken
	feed.Text = text
	feed.Visible = true
	task.delay(FX.BannerTime + 1, function()
		if feedToken == token then
			feed.Visible = false
		end
	end)
end

local function playCutSound(position: Vector3?)
	if FX.CutSoundId == "" or player:GetAttribute("Set_Sounds") == false then -- E11-3 setting
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = FX.CutSoundId
	sound.Volume = FX.CutSoundVolume
	if position then
		-- Heard in the world, louder when close.
		local holder = Instance.new("Attachment")
		holder.WorldPosition = position
		holder.Parent = workspace.Terrain
		sound.RollOffMaxDistance = 800
		sound.Parent = holder
		sound.Ended:Once(function()
			holder:Destroy()
		end)
		sound:Play()
		task.delay(10, function()
			holder:Destroy()
		end)
	else
		sound.Parent = SoundService
		SoundService:PlayLocalSound(sound)
		task.delay(10, function()
			sound:Destroy()
		end)
	end
end

RunService:BindToRenderStep("BoKataShake", Enum.RenderPriority.Camera.Value + 1, function()
	local remaining = shakeUntil - os.clock()
	local camera = workspace.CurrentCamera
	if remaining <= 0 or not camera or player:GetAttribute("Set_Shake") == false then -- E11-3 setting
		return
	end
	local strength = FX.ShakeMagnitude * (remaining / FX.ShakeTime)
	local offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * strength
	camera.CFrame = camera.CFrame * CFrame.new(offset)
end)

kiteEvents.OnClientEvent:Connect(function(kind: string, a: any, b: any, position: Vector3?)
	if kind == "Cut" then
		local winnerId, loserId = a, b
		if winnerId == player.UserId then
			showBanner("Bo kata!", Color3.fromRGB(255, 210, 30))
			shakeUntil = os.clock() + FX.ShakeTime
			playCutSound(nil)
		elseif loserId == player.UserId then
			showBanner("Kata gaya!", Color3.fromRGB(255, 90, 80))
			shakeUntil = os.clock() + FX.ShakeTime * 0.5
			playCutSound(nil)
			if player:GetAttribute("DuelWith") == nil then
				showFeed("Your kite is loose! Chase it, or relaunch in " .. Config.Respawn.AfterCut .. "s")
			end
		else
			playCutSound(position)
			showFeed(nameOf(winnerId) .. " cut " .. nameOf(loserId) .. "'s kite! Bo kata!")
		end
	elseif kind == "LevelUp" then
		if a then
			showBanner("Level " .. tostring(a) .. "!", Color3.fromRGB(120, 210, 255))
			showFeed("Level up! Check the shop for new strings.")
		end
	elseif kind == "Team" then
		local names = {}
		for _, other in Players:GetPlayers() do
			if other ~= player and other:GetAttribute("TeamId") == a then
				table.insert(names, other.DisplayName)
			end
		end
		if #names > 0 then
			showFeed("Teamed up with " .. table.concat(names, ", ") .. ". Friends can't cut each other!")
		end
	elseif kind == "FestivalGift" then
		showBanner("Festival gift!", Color3.fromRGB(255, 150, 40))
		showFeed("Festival Pass: +" .. tostring(a) .. " coins and " .. tostring(b) .. " kite capsule. See you tomorrow!")
	elseif kind == "BasantGoal" then
		showBanner("Basant goal reached!", Color3.fromRGB(255, 150, 40))
		if typeof(a) == "number" and a > 0 then
			showFeed("Everyone wins: +" .. a .. " coins and " .. tostring(b) .. " kite capsule")
		else
			showFeed("Goal reached! (You already got this week's Basant reward)")
		end
	elseif kind == "CutStreak" then -- E14-4 (for streak events the 4th value is a number, not a position)
		local who, streak, bonus = a, b, position
		if who == player.UserId then
			showFeed(string.format("🔥 %d cut streak!  +%s bonus coins", tonumber(streak) or 0, tostring(bonus)))
		else
			showFeed(string.format("🔥 %s is on a %d cut streak!", nameOf(who), tonumber(streak) or 0))
		end
	elseif kind == "StreakEnded" then
		local by, from, streak = a, b, position
		if by == player.UserId then
			showFeed(string.format("You ended %s's %d cut streak!", nameOf(from), tonumber(streak) or 0))
		elseif from ~= player.UserId then
			showFeed(string.format("%s ended %s's %d cut streak!", nameOf(by), nameOf(from), tonumber(streak) or 0))
		else
			showFeed(string.format("Your %d cut streak is over", tonumber(streak) or 0))
		end
	elseif kind == "Gift" then -- E7-3: (fromUserId, kiteId)
		local kite = Config.Kites.List[tostring(b)]
		showBanner("🎁 Gift!", Color3.fromRGB(255, 160, 200))
		showFeed(nameOf(a) .. " gave you " .. (if kite then kite.DisplayName else "a kite") .. "! Find it in your Kite Book.")
	elseif kind == "Charm" then -- E15-1 (takerId, kind, position)
		local def = Config.Charms.Kinds[tostring(b)]
		if def and a == player.UserId then
			local parts = {}
			if def.Coins > 0 then
				table.insert(parts, "+" .. def.Coins .. " coins")
			end
			if def.XP > 0 then
				table.insert(parts, "+" .. def.XP .. " XP")
			end
			if def.Capsules > 0 then
				table.insert(parts, "+" .. def.Capsules .. " capsule")
			end
			showFeed(def.Icon .. " Sky charm!  " .. table.concat(parts, "  "))
		end
	elseif kind == "Flock" then -- E15-3
		if player:GetAttribute("KiteState") == "Flying" then
			showFeed("🕊 Pigeons incoming! Keep your kite clear.")
		end
	elseif kind == "Spooked" then
		showBanner("🕊 Pigeons!", Color3.fromRGB(200, 205, 220))
	elseif kind == "Liked" then -- E6-3 (message, ok)
		showFeed(tostring(a))
	elseif kind == "GotLike" then -- E6-3 (likerUserId, coins)
		showFeed("❤ " .. nameOf(a) .. " liked your rooftop!" .. (if (tonumber(b) or 0) > 0 then "  +" .. tostring(b) .. " coins" else ""))
	elseif kind == "Trick" then -- E15-2 (combo, coins)
		local combo, coins = tonumber(a) or 1, tonumber(b) or 0
		showFeed("🌀 Loop!" .. (if combo >= 2 then "  x" .. combo .. " combo" else "") .. (if coins > 0 then "  +" .. coins .. " coins" else ""))
	elseif kind == "TrickLow" then
		showFeed("Too low to loop! Let your kite climb first.")
	elseif kind == "TrickCombo" then -- (userId, combo)
		if a ~= player.UserId then
			showFeed("🌀 " .. nameOf(a) .. " is on a x" .. tostring(b) .. " loop combo!")
		else
			showBanner("🌀 x" .. tostring(b) .. " combo!", Color3.fromRGB(120, 210, 255))
		end
	elseif kind == "PassTier" then -- E14-6
		showFeed("🎫 Patang Pass tier " .. tostring(a) .. "!  " .. tostring(b))
	elseif kind == "SetDone" then -- E14-5
		showBanner("📖 All " .. tostring(a) .. " kites!", Color3.fromRGB(255, 215, 90))
		showFeed("Collection complete!  +" .. tostring(b) .. " coins")
	elseif kind == "Achievement" then -- E14-2
		showBanner("🏆 " .. tostring(a), Color3.fromRGB(255, 215, 90))
		showFeed("Achievement unlocked!  +" .. tostring(b) .. " coins")
	elseif kind == "QuestDone" then
		showFeed("Quest done: " .. tostring(a) .. "  +" .. tostring(b) .. " coins")
	elseif kind == "Loot" then
		local looterId, fromId = a, b
		if looterId == player.UserId then
			showBanner("Kite looted!", Color3.fromRGB(120, 230, 120))
			showFeed("It's yours! Find it in your Kite Book.")
		elseif fromId == player.UserId then
			showFeed(nameOf(looterId) .. " grabbed your kite!")
		else
			showFeed(nameOf(looterId) .. " grabbed " .. nameOf(fromId) .. "'s kite")
		end
	elseif kind == "PechStart" then
		if a == player.UserId or b == player.UserId then
			showFeed("PECH! Pull in short bursts, let out to get your grip back")
		end
	end
end)

--------------------------------------------------------------------------------
-- Aandhi storm (E9-1): darker, dusty sky and a banner. Looks only.
--------------------------------------------------------------------------------

local Lighting = game:GetService("Lighting")
local stormLook = Lighting:FindFirstChild("BoKataStorm") :: ColorCorrectionEffect?
if not stormLook then
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = "BoKataStorm"
	effect.Enabled = true
	effect.Parent = Lighting
	stormLook = effect
end

local function applyStorm(animate: boolean)
	local storm = ReplicatedStorage:GetAttribute("Storm") == true
	local goal = if storm
		then { TintColor = Config.Storm.SkyTint:Lerp(Color3.new(1, 1, 1), 0.35), Brightness = -0.08, Contrast = 0.1 }
		else { TintColor = Color3.new(1, 1, 1), Brightness = 0, Contrast = 0 }
	TweenService:Create(stormLook :: ColorCorrectionEffect, TweenInfo.new(if animate then 3 else 0), goal):Play()
	if storm and animate then
		showBanner("AANDHI!", Color3.fromRGB(255, 170, 60))
		showFeed("Storm! Wild wind and DOUBLE rewards for " .. Config.Storm.Duration .. "s")
		shakeUntil = os.clock() + FX.ShakeTime
	end
end

ReplicatedStorage:GetAttributeChangedSignal("Storm"):Connect(function()
	applyStorm(true)
end)
applyStorm(false)

-- E6-3: hide the ❤ Like prompt on your own rooftop (only on this client; the server refuses it anyway).
local function hideOwnLikePrompt()
	for _, roof in game:GetService("CollectionService"):GetTagged(Config.Rooftop.Tag) do
		local prompt = roof:FindFirstChild("LikePrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			local mine = roof:GetAttribute("OwnerUserId") == player.UserId
			if mine then
				prompt.Enabled = false
			elseif typeof(roof:GetAttribute("OwnerUserId")) == "number" then
				prompt.Enabled = true
			end
		end
	end
end
player:GetAttributeChangedSignal("RooftopId"):Connect(function()
	task.wait(0.5) -- let the roof's owner attribute and prompt replicate
	hideOwnLikePrompt()
end)
task.delay(3, hideOwnLikePrompt)
