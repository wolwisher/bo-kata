--!strict
-- Bo Kata! server entry point. Starts the services in order.

local WindService = require(script.Parent:WaitForChild("WindService"))
local KiteService = require(script.Parent:WaitForChild("KiteService"))
local PechService = require(script.Parent:WaitForChild("PechService"))

WindService.Start()
KiteService.Start()
PechService.Start()
