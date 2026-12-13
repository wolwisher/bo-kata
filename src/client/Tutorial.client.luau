--!strict
-- E11-1: about 60 seconds of guided first flight, with a skip button.
-- The server only records the funnel steps and completion (TutorialService); the reward is
-- decided there too. Shown until the server says TutorialDone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local tutorialEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TutorialEvent") :: RemoteEvent

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui"):WaitForChild("Tutorial") :: ScreenGui
local panel = gui:WaitForChild("Panel")
local stepLabel = panel:WaitForChild("Step") :: TextLabel
local textLabel = panel:WaitForChild("Text") :: TextLabel
local skipButton = panel:WaitForChild("Skip") :: TextButton
local nextButton = panel:WaitForChild("Next") :: TextButton

local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

type Step = { name: string, text: string, info: boolean }

-- Step numbers and names must match TutorialService.
local STEPS: { Step } = {
	{ name = "Launch", info = false, text = if touch
		then "Stand on the yellow pad on your rooftop and tap LAUNCH."
		else "Stand on the yellow pad on your rooftop and press E (or LAUNCH)." },
	{ name = "Pull", info = false, text = if touch
		then "Hold PULL to make your kite climb. Let go to let the string out."
		else "Hold the left mouse button or F to climb. Let go to let the string out." },
	{ name = "Steer", info = false, text = if touch
		then "Keep holding PULL and drag sideways to steer."
		else "Steer with Z and C (or drag sideways with the mouse held)." },
	{ name = "Pech", info = true, text = "Steer across a rival's string to start a PECH. Pull in short bursts: holding drains your grip!" },
	{ name = "Loot", info = true, text = "Cut kites drift down into the streets. Race to grab them first! Ladders and zip lines get you down fast." },
}

local current = 0
local finished = false
local pullTime = 0
local stepStarted = 0

local function flying(): boolean
	return player:GetAttribute("KiteState") == "Flying"
end

local function finish(skipped: boolean)
	if finished then
		return
	end
	finished = true
	gui.Enabled = false
	if not skipped then
		tutorialEvent:FireServer("Step", #STEPS + 1) -- "Finished"
	end
	tutorialEvent:FireServer("Finish", skipped)
end

local function show(index: number)
	if index > #STEPS then
		finish(false)
		return
	end
	current = index
	stepStarted = os.clock()
	local step = STEPS[index]
	stepLabel.Text = string.format("STEP %d OF %d", index, #STEPS)
	textLabel.Text = step.text
	nextButton.Visible = step.info
	tutorialEvent:FireServer("Step", index)
end

skipButton.Activated:Connect(function()
	finish(true)
end)
nextButton.Activated:Connect(function()
	if not finished and STEPS[current] and STEPS[current].info then
		show(current + 1)
	end
end)

local function start()
	if finished or player:GetAttribute("TutorialDone") == true then
		return
	end
	gui.Enabled = true
	show(1)

	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt: number)
		if finished then
			connection:Disconnect()
			return
		end
		local step = STEPS[current]
		if not step then
			return
		end
		if step.name == "Launch" then
			if flying() then
				show(2)
			end
		elseif step.name == "Pull" or step.name == "Steer" then
			if not flying() then
				textLabel.Text = "Your kite is down. Launch again from your pad!"
				return
			end
			textLabel.Text = step.text
			if step.name == "Pull" then
				if player:GetAttribute("LocalPulling") == true then
					pullTime += dt
				end
				if pullTime >= Config.Tutorial.PullSecondsNeeded then
					show(3)
				end
			else
				local steer = player:GetAttribute("LocalSteer")
				if typeof(steer) == "number" and math.abs(steer) >= 0.5 then
					show(4)
				end
			end
		elseif step.info and os.clock() - stepStarted >= Config.Tutorial.InfoStepSeconds then
			show(current + 1)
		end
	end)
end

-- Wait until the server has loaded this player's data, then decide.
if player:GetAttribute("DataLoaded") == true then
	start()
else
	local waiting: RBXScriptConnection
	waiting = player:GetAttributeChangedSignal("DataLoaded"):Connect(function()
		if player:GetAttribute("DataLoaded") == true then
			waiting:Disconnect()
			start()
		end
	end)
end
