--!strict
-- Pech (string fight) on the server: E2-1 detection, E2-2 winner, E2-3 cut.
-- Every Config.Pech.CheckInterval seconds, each pair of strings is tested with a
-- segment-to-segment distance check. Crossed strings start a fight; PechRules decides it.
-- Fight bars reach clients only through player attributes (display only):
--   PechWith (opponent UserId, 0 = none), StringHealth (0..1), Grip (0..1).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geometry = require(Shared:WaitForChild("Geometry"))
local Progression = require(Shared:WaitForChild("Progression"))
local KiteService = require(script.Parent:WaitForChild("KiteService"))
local PechRules = require(script.Parent:WaitForChild("PechRules"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local LeaderboardService = require(script.Parent:WaitForChild("LeaderboardService"))
local TeamService = require(script.Parent:WaitForChild("TeamService"))
local DuelService = require(script.Parent:WaitForChild("DuelService"))

local P = Config.Pech

local PechService = {}

type Fight = {
	a: Player,
	b: Player,
	fa: PechRules.Fighter,
	fb: PechRules.Fighter,
	startedAt: number,
	lastAttributes: number,
}

local fights: { Fight } = {}
local fightOf: { [Player]: Fight } = {}
local pairCooldown: { [string]: number } = {}
local kiteEvents: RemoteEvent

local function pairKey(a: Player, b: Player): string
	local x, y = a.UserId, b.UserId
	if x > y then
		x, y = y, x
	end
	return x .. ":" .. y
end

local function setFightAttributes(player: Player, opponent: Player?, fighter: PechRules.Fighter?)
	if not player.Parent then
		return
	end
	player:SetAttribute("PechWith", if opponent then opponent.UserId else 0)
	player:SetAttribute("StringHealth", if fighter then fighter.health / fighter.maxHealth else nil)
	player:SetAttribute("Grip", if fighter then fighter.grip else nil)
end

local function startFight(a: Player, b: Player, point: Vector3)
	local sa = KiteService.GetStringStats(a)
	local sb = KiteService.GetStringStats(b)
	local fight: Fight = {
		a = a,
		b = b,
		fa = PechRules.NewFighter(sa.Health, sa.Sharpness),
		fb = PechRules.NewFighter(sb.Health, sb.Sharpness),
		startedAt = os.clock(),
		lastAttributes = 0,
	}
	table.insert(fights, fight)
	fightOf[a] = fight
	fightOf[b] = fight
	setFightAttributes(a, b, fight.fa)
	setFightAttributes(b, a, fight.fb)
	kiteEvents:FireAllClients("PechStart", a.UserId, b.UserId, point)
	DataService.Record(a, "Pech")
	DataService.Record(b, "Pech")
end

local function endFight(fight: Fight, winner: Player?, loser: Player?)
	local index = table.find(fights, fight)
	if index then
		table.remove(fights, index)
	end
	fightOf[fight.a] = nil
	fightOf[fight.b] = nil
	pairCooldown[pairKey(fight.a, fight.b)] = os.clock() + P.PairCooldown
	setFightAttributes(fight.a, nil, nil)
	setFightAttributes(fight.b, nil, nil)

	if winner and loser then
		local inDuel = DuelService.Opponent(winner) == loser
		local position = KiteService.Cut(loser, inDuel)
		if position then
			kiteEvents:FireAllClients("Cut", winner.UserId, loser.UserId, position)
			if inDuel then
				DuelService.OnCut(winner, loser)
			else
				DataService.Record(winner, "Cut")
				LeaderboardService.AddCut(winner)
				-- E14-4 cut streaks
				local S = Config.CutStreak
				local ended = tonumber(loser:GetAttribute("CutStreak")) or 0
				loser:SetAttribute("CutStreak", 0)
				local streak = (tonumber(winner:GetAttribute("CutStreak")) or 0) + 1
				winner:SetAttribute("CutStreak", streak)
				DataService.RecordCutStreak(winner, streak)
				if streak >= S.AnnounceFrom then
					kiteEvents:FireAllClients("CutStreak", winner.UserId, streak, Progression.CutStreakBonus(streak, S))
				end
				if ended >= S.AnnounceFrom then
					kiteEvents:FireAllClients("StreakEnded", winner.UserId, loser.UserId, ended)
				end
			end
		end
	else
		kiteEvents:FireAllClients("PechEnd", fight.a.UserId, fight.b.UserId)
	end
end

-- E2-1: look for newly crossed strings.
local function checkCrossings()
	local lines = KiteService.GetLines()
	local now = os.clock()
	for i = 1, #lines - 1 do
		local la = lines[i]
		if not fightOf[la.player] then
			for j = i + 1, #lines do
				local lb = lines[j]
				-- E7-1: teammates' strings pass through each other (unless they are duelling each other).
				-- E7-2: duellers only fight their opponent.
				local duel = DuelService.Opponent(la.player)
				local allowed = if duel or DuelService.Opponent(lb.player)
					then duel == lb.player
					else not TeamService.SameTeam(la.player, lb.player)
				if allowed and not fightOf[lb.player] and not fightOf[la.player] then
					local cooldown = pairCooldown[pairKey(la.player, lb.player)]
					if not cooldown or now >= cooldown then
						local distance, pointA, pointB = Geometry.ClosestPointsSegments(la.hand, la.kite, lb.hand, lb.kite)
						if
							distance <= P.CrossDistance
							and (pointA - la.hand).Magnitude >= P.MinDistanceFromHand
							and (pointB - lb.hand).Magnitude >= P.MinDistanceFromHand
						then
							startFight(la.player, lb.player, (pointA + pointB) / 2)
						end
					end
				end
			end
		end
	end
end

-- E2-2: advance every fight and settle the finished ones.
local function stepFights(dt: number)
	local now = os.clock()
	for index = #fights, 1, -1 do
		local fight = fights[index]
		local aFlying = fight.a.Parent ~= nil and KiteService.IsFlying(fight.a)
		local bFlying = fight.b.Parent ~= nil and KiteService.IsFlying(fight.b)
		if not (aFlying and bFlying) then
			endFight(fight, nil, nil)
			continue
		end

		fight.fa.pulling = KiteService.IsPulling(fight.a)
		fight.fb.pulling = KiteService.IsPulling(fight.b)
		PechRules.Step(fight.fa, fight.fb, dt, P)

		local outcome = PechRules.Outcome(fight.fa, fight.fb, now - fight.startedAt, P)
		if outcome == "A" then
			endFight(fight, fight.a, fight.b)
		elseif outcome == "B" then
			endFight(fight, fight.b, fight.a)
		elseif outcome == "None" then
			endFight(fight, nil, nil)
		elseif now - fight.lastAttributes >= P.AttributeInterval then
			fight.lastAttributes = now
			setFightAttributes(fight.a, fight.b, fight.fa)
			setFightAttributes(fight.b, fight.a, fight.fb)
		end
	end
end

function PechService.Start()
	kiteEvents = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("KiteEvents") :: RemoteEvent

	local function onPlayerAdded(player: Player)
		if player:GetAttribute("StringId") == nil then
			player:SetAttribute("StringId", Config.Strings.Default)
		end
		player:SetAttribute("PechWith", 0)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local fight = fightOf[player]
		if fight then
			endFight(fight, nil, nil)
		end
		for key in pairCooldown do
			if pairCooldown[key] < os.clock() then
				pairCooldown[key] = nil
			end
		end
	end)

	local sinceCheck = 0
	RunService.Heartbeat:Connect(function(dt: number)
		stepFights(dt)
		sinceCheck += dt
		if sinceCheck >= P.CheckInterval then
			sinceCheck = 0
			checkCrossings()
		end
	end)
end

return PechService
