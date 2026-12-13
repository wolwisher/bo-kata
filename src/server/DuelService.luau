--!strict
-- E7-2 1v1 duels.
--   1. A player picks someone in the DUEL menu: the client sends ("Challenge", userId).
--   2. The other player sees an invite for Config.Duel.InviteSeconds and answers ("Answer", fromUserId, accept).
--   3. If accepted and the ring is free, both kites come down and both players go to the duel ring towers.
--      They can launch only from their duel pad, and only fight each other (PechService asks Opponent()).
--   4. The first cut wins (Config.Duel.WinCoins/WinXP). If time runs out it's a draw. Leaving or giving up
--      ("Forfeit") loses. Then both players go back to their rooftops.
-- Duel cuts don't take the loser's kite and don't count for quests or the weekly board.
-- E7-4 rematches: when a duel ends with both players still here, both get a REMATCH offer for
-- Config.Duel.RematchSeconds ("Rematch", yes). If both say yes the duel restarts with pads swapped and
-- a running series score (shown on the timer).
-- Server → client messages on the same RemoteEvent: "Invite", "Info", "Start", "End", "Rematch".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local KiteService = require(script.Parent:WaitForChild("KiteService"))
local RooftopService = require(script.Parent:WaitForChild("RooftopService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local D = Config.Duel

local DuelService = {}

type Score = { [number]: number } -- UserId → duel wins in this series
type Duel = { a: Player, b: Player, endsAt: number, over: boolean, score: Score }
type Rematch = { a: Player, b: Player, expires: number, yes: { [Player]: boolean }, score: Score }

local remote: RemoteEvent? = nil
local invites: { [Player]: { from: Player, expires: number } } = {} -- invited player → invite
local lastChallenge: { [Player]: number } = {}
local current: Duel? = nil -- one ring, one duel at a time
local rematches: { [Player]: Rematch } = {} -- both players of a finished duel → the same offer

local function send(player: Player, ...: any)
	if remote and player.Parent then
		remote:FireClient(player, ...)
	end
end

function DuelService.Opponent(player: Player): Player?
	local duel = current
	if not duel or duel.over then
		return nil
	end
	if duel.a == player then
		return duel.b
	elseif duel.b == player then
		return duel.a
	end
	return nil
end

local function pad(index: number): BasePart?
	local city = workspace:FindFirstChild("City")
	local folder = city and city:FindFirstChild(D.PadFolder)
	local part = folder and folder:FindFirstChild("DuelPad" .. index)
	return if part and part:IsA("BasePart") then part else nil
end

local function placeOnPad(player: Player, index: number)
	local p, other = pad(index), pad(if index == 1 then 2 else 1)
	local character = player.Character
	if not p or not character then
		return
	end
	local spot = p.Position + Vector3.new(0, p.Size.Y / 2 + D.SpawnHeightAbovePad, 0)
	local facing = if other then Vector3.new(other.Position.X, spot.Y, other.Position.Z) else spot + Vector3.zAxis
	character:PivotTo(CFrame.lookAt(spot, facing))
end

local function wins(score: Score, player: Player): number
	return score[player.UserId] or 0
end

local function clearRematch(r: Rematch)
	if rematches[r.a] == r then
		rematches[r.a] = nil
	end
	if rematches[r.b] == r then
		rematches[r.b] = nil
	end
end

local function offerRematch(duel: Duel)
	local a, b = duel.a, duel.b
	if not a.Parent or not b.Parent or rematches[a] or rematches[b] then
		return
	end
	local r: Rematch = { a = a, b = b, expires = os.clock() + D.RematchSeconds, yes = {}, score = duel.score }
	rematches[a] = r
	rematches[b] = r
	send(a, "Rematch", b.UserId, D.RematchSeconds, wins(r.score, a), wins(r.score, b))
	send(b, "Rematch", a.UserId, D.RematchSeconds, wins(r.score, b), wins(r.score, a))
	task.delay(D.RematchSeconds, function()
		if rematches[a] == r or rematches[b] == r then
			clearRematch(r)
		end
	end)
end

local function finish(duel: Duel, winner: Player?, reason: string)
	if duel.over then
		return
	end
	duel.over = true
	if current == duel then
		current = nil
	end
	for _, player in { duel.a, duel.b } do
		if player.Parent then
			player:SetAttribute("DuelPad", nil)
			player:SetAttribute("DuelWith", nil)
			player:SetAttribute("DuelEnds", nil)
			KiteService.Land(player)
			KiteService.ClearCooldown(player)
			local result = if winner == nil then "Draw" elseif winner == player then "Won" else "Lost"
			send(player, "End", result, reason)
			task.delay(2, RooftopService.SendHome, player)
		end
	end
	if winner then
		duel.score[winner.UserId] = wins(duel.score, winner) + 1
	end
	offerRematch(duel)
	if winner and winner.Parent then
		DataService.AddCoins(winner, D.WinCoins, "Duel")
		DataService.AddXP(winner, D.WinXP)
		Analytics.Custom(winner, "DuelWon")
	end
end

local function begin(a: Player, b: Player, score: Score?)
	if not pad(1) or not pad(2) then
		send(a, "Info", "The duel ring is missing from this map.")
		send(b, "Info", "The duel ring is missing from this map.")
		return
	end
	local duel: Duel = { a = a, b = b, endsAt = workspace:GetServerTimeNow() + D.Seconds, over = false, score = score or {} }
	current = duel
	for index, player in { a, b } do
		local other = if player == a then b else a
		KiteService.Land(player)
		KiteService.ClearCooldown(player)
		player:SetAttribute("DuelPad", index)
		player:SetAttribute("DuelWith", other.UserId)
		player:SetAttribute("DuelEnds", duel.endsAt)
		placeOnPad(player, index)
		send(player, "Start", other.UserId, duel.endsAt, wins(duel.score, player), wins(duel.score, other))
	end
	task.delay(D.Seconds, function()
		finish(duel, nil, "Time's up")
	end)
	-- Falling off a tower loses (there is no fall damage, so watch the height).
	task.spawn(function()
		task.wait(1)
		while not duel.over do
			for index, player in { a, b } do
				local p = pad(index)
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if p and root and root:IsA("BasePart") and root.Position.Y < p.Position.Y - D.FallLossDepth then
					finish(duel, if player == a then b else a, player.DisplayName .. " fell off the tower")
					break
				end
			end
			task.wait(0.5)
		end
	end)
end

function DuelService.OnCut(winner: Player, loser: Player)
	local duel = current
	if duel and not duel.over and DuelService.Opponent(winner) == loser then
		finish(duel, winner, winner.DisplayName .. " cut " .. loser.DisplayName .. "'s kite")
	end
end

local function busy(player: Player): boolean
	return DuelService.Opponent(player) ~= nil
end

local function challenge(from: Player, targetId: unknown)
	if typeof(targetId) ~= "number" then
		return
	end
	local target = Players:GetPlayerByUserId(targetId)
	local now = os.clock()
	if not target or target == from then
		return
	end
	if lastChallenge[from] and now - lastChallenge[from] < D.ChallengeCooldown then
		send(from, "Info", "Wait a few seconds before challenging again.")
		return
	end
	if current then
		send(from, "Info", "The duel ring is busy. Try again soon.")
		return
	end
	if busy(target) or invites[target] then
		send(from, "Info", target.DisplayName .. " is busy right now.")
		return
	end
	lastChallenge[from] = now
	invites[target] = { from = from, expires = now + D.InviteSeconds }
	send(target, "Invite", from.UserId, D.InviteSeconds)
	send(from, "Info", "Challenge sent to " .. target.DisplayName .. "!")
	task.delay(D.InviteSeconds, function()
		local invite = invites[target]
		if invite and invite.from == from and os.clock() >= invite.expires then
			invites[target] = nil
			send(from, "Info", target.DisplayName .. " didn't answer.")
		end
	end)
end

local function answer(target: Player, fromId: unknown, accept: unknown)
	local invite = invites[target]
	if not invite or typeof(fromId) ~= "number" or invite.from.UserId ~= fromId or typeof(accept) ~= "boolean" then
		return
	end
	invites[target] = nil
	local from = invite.from
	if os.clock() > invite.expires or not from.Parent then
		send(target, "Info", "That challenge has expired.")
		return
	end
	if not accept then
		send(from, "Info", target.DisplayName .. " said no thanks.")
		return
	end
	if current or busy(from) or busy(target) then
		send(target, "Info", "The duel ring is busy. Try again soon.")
		send(from, "Info", "The duel ring is busy. Try again soon.")
		return
	end
	begin(from, target)
end

local function rematch(player: Player, yes: unknown)
	local r = rematches[player]
	if not r or typeof(yes) ~= "boolean" then
		return
	end
	local other = if r.a == player then r.b else r.a
	if os.clock() > r.expires or not other.Parent then
		clearRematch(r)
		send(player, "Info", "That rematch has expired.")
		return
	end
	if not yes then
		clearRematch(r)
		send(other, "Info", player.DisplayName .. " is done for now. GG!")
		return
	end
	r.yes[player] = true
	if not r.yes[other] then
		send(other, "Info", player.DisplayName .. " wants a rematch!")
		send(player, "Info", "Waiting for " .. other.DisplayName .. "...")
		return
	end
	clearRematch(r)
	if current or busy(player) or busy(other) then
		send(player, "Info", "The duel ring is busy. Try again soon.")
		send(other, "Info", "The duel ring is busy. Try again soon.")
		return
	end
	-- Swap the pads so nobody keeps the same tower.
	begin(r.b, r.a, r.score)
end

function DuelService.Start()
	local r = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DuelRequest") :: RemoteEvent
	remote = r
	r.OnServerEvent:Connect(function(player: Player, action: unknown, a: unknown, b: unknown)
		if action == "Challenge" then
			challenge(player, a)
		elseif action == "Answer" then
			answer(player, a, b)
		elseif action == "Rematch" then
			rematch(player, a)
		elseif action == "Forfeit" then
			local duel, opponent = current, DuelService.Opponent(player)
			if duel and opponent then
				finish(duel, opponent, player.DisplayName .. " gave up")
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		invites[player] = nil
		lastChallenge[player] = nil
		local r = rematches[player]
		if r then
			clearRematch(r)
			local other = if r.a == player then r.b else r.a
			send(other, "Info", player.DisplayName .. " left, so no rematch.")
		end
		for target, invite in invites do
			if invite.from == player then
				invites[target] = nil
			end
		end
		local duel, opponent = current, DuelService.Opponent(player)
		if duel and opponent then
			finish(duel, opponent, player.DisplayName .. " left")
		end
	end)
	-- A dueller who dies (falls off a tower) loses.
	local function watch(player: Player)
		player.CharacterAdded:Connect(function()
			local duel, opponent = current, DuelService.Opponent(player)
			if duel and opponent then
				finish(duel, opponent, player.DisplayName .. " fell")
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return DuelService
