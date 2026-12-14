--!strict
-- E6-3 roof likes. Every rooftop gets a "❤ Like" ProximityPrompt, enabled while someone owns the roof.
-- Triggering it likes the owner's rooftop (DataService.Like checks the daily limits and pays the owner).
-- KiteEvents: liker gets ("Liked", message, ok); the owner gets ("GotLike", likerUserId, coins).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local L = Config.Likes

local LikeService = {}

local events: RemoteEvent? = nil

local function send(player: Player, ...: any)
	if events and player.Parent then
		events:FireClient(player, ...)
	end
end

local function setup(roof: Instance)
	if not roof:IsA("BasePart") or roof:FindFirstChild("LikePrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LikePrompt"
	prompt.ActionText = "❤ Like"
	prompt.ObjectText = "Rooftop"
	prompt.HoldDuration = L.HoldSeconds
	prompt.MaxActivationDistance = L.PromptDistance
	prompt.KeyboardKeyCode = L.KeyboardKey
	prompt.RequiresLineOfSight = false
	local function refresh()
		prompt.Enabled = typeof(roof:GetAttribute("OwnerUserId")) == "number"
	end
	roof:GetAttributeChangedSignal("OwnerUserId"):Connect(refresh)
	refresh()
	prompt.Triggered:Connect(function(player: Player)
		local ownerId = roof:GetAttribute("OwnerUserId")
		local owner = if typeof(ownerId) == "number" then Players:GetPlayerByUserId(ownerId) else nil
		if not owner then
			return
		end
		if owner == player then
			send(player, "Liked", "This is your rooftop! Others can like it.", false)
			return
		end
		local ok, message, coins = DataService.Like(player, owner)
		send(player, "Liked", message, ok)
		if ok then
			send(owner, "GotLike", player.UserId, coins)
		end
	end)
	prompt.Parent = roof
end

function LikeService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("KiteEvents") :: RemoteEvent
	for _, roof in CollectionService:GetTagged(Config.Rooftop.Tag) do
		setup(roof)
	end
	CollectionService:GetInstanceAddedSignal(Config.Rooftop.Tag):Connect(setup)
end

return LikeService
