--!strict
-- Bo Kata! server entry point. Starts the services in order.

local WindService = require(script.Parent:WaitForChild("WindService"))
local KiteService = require(script.Parent:WaitForChild("KiteService"))
local PechService = require(script.Parent:WaitForChild("PechService"))
local RooftopService = require(script.Parent:WaitForChild("RooftopService"))

RooftopService.Start()
WindService.Start()
KiteService.Start()
PechService.Start()
