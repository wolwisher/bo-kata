--!strict
-- E11-1 / E12-2: the client runs the guided first flight; the server only records progress.
-- Remotes.TutorialEvent (client → server): ("Step", stepNumber) or ("Finish", skipped).
-- Steps are logged to the onboarding funnel once each per session; completion is saved in data.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent:WaitForChild("DataService"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local TutorialService = {}

-- Must match the client's steps (src/client/Tutorial.client.luau).
local STEP_NAMES = { "Launch", "Pull", "Steer", "Pech", "Loot", "Finished" }

local loggedSteps: { [Player]: { [number]: boolean } } = {}

local function onEvent(player: Player, action: unknown, value: unknown)
	if action == "Step" then
		if typeof(value) ~= "number" or value % 1 ~= 0 or not STEP_NAMES[value] then
			return
		end
		local logged = loggedSteps[player]
		if not logged then
			logged = {}
			loggedSteps[player] = logged
		end
		if not logged[value] then
			logged[value] = true
			Analytics.TutorialStep(player, value, STEP_NAMES[value])
		end
	elseif action == "Finish" then
		if typeof(value) ~= "boolean" then
			return
		end
		DataService.CompleteTutorial(player, value)
	end
end

function TutorialService.Start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TutorialEvent") :: RemoteEvent
	remote.OnServerEvent:Connect(onEvent)
	Players.PlayerRemoving:Connect(function(player)
		loggedSteps[player] = nil
	end)
end

return TutorialService
