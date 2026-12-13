--!strict
-- E7-1 friend teams. When a player joins a server where friends are already playing, they team up
-- automatically (up to Config.Teams.MaxSize). Teammates' strings never start a pech, so they can't cut
-- each other, and RooftopService gives friends rooftops side by side.
-- Team membership is the "TeamId" attribute on the player (a number shared by the team).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local T = Config.Teams

local TeamService = {}

local friendCache: { [Player]: { [number]: boolean } } = {}
local nextTeamId = 1

local function isFriend(a: Player, b: Player): boolean
	local cached = friendCache[a]
	if not cached then
		cached = {}
		friendCache[a] = cached
	end
	local known = cached[b.UserId]
	if known ~= nil then
		return known
	end
	local ok, result = pcall(function()
		return a:IsFriendsWithAsync(b.UserId)
	end)
	local friends = ok and result == true
	cached[b.UserId] = friends
	return friends
end

local function teamOf(player: Player): number?
	local id = player:GetAttribute("TeamId")
	return if typeof(id) == "number" then id else nil
end

local function members(teamId: number): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if teamOf(p) == teamId then
			table.insert(list, p)
		end
	end
	return list
end

-- Friends of the player who are in this server (yields while asking Roblox).
function TeamService.FriendsInServer(player: Player): { Player }
	local list = {}
	if not T.Enabled then
		return list
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Parent and isFriend(player, other) then
			table.insert(list, other)
		end
	end
	return list
end

function TeamService.SameTeam(a: Player, b: Player): boolean
	local ta = teamOf(a)
	return ta ~= nil and ta == teamOf(b)
end

-- Put the player on a friend's team (or start one with a friend). Returns the friends in the server.
function TeamService.Join(player: Player): { Player }
	local friends = TeamService.FriendsInServer(player)
	for _, friend in friends do
		local teamId = teamOf(friend)
		if teamId and #members(teamId) < T.MaxSize then
			player:SetAttribute("TeamId", teamId)
			break
		elseif not teamId then
			teamId = nextTeamId
			nextTeamId += 1
			friend:SetAttribute("TeamId", teamId)
			player:SetAttribute("TeamId", teamId)
			break
		end
	end
	local teamId = teamOf(player)
	if teamId then
		local kiteEvents = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("KiteEvents")
		if kiteEvents and kiteEvents:IsA("RemoteEvent") then
			for _, member in members(teamId) do
				kiteEvents:FireClient(member, "Team", teamId)
			end
		end
	end
	return friends
end

function TeamService.Start()
	Players.PlayerRemoving:Connect(function(player)
		friendCache[player] = nil
		for _, cache in friendCache do
			cache[player.UserId] = nil
		end
		local teamId = teamOf(player)
		if teamId then
			player:SetAttribute("TeamId", nil)
			local left = members(teamId)
			if #left == 1 then
				left[1]:SetAttribute("TeamId", nil) -- a team of one is no team
			end
		end
	end)
end

return TeamService
