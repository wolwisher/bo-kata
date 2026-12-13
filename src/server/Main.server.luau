--!strict
-- Bo Kata! server entry point. Starts the services in order.

local WindService = require(script.Parent:WaitForChild("WindService"))
local KiteService = require(script.Parent:WaitForChild("KiteService"))

WindService.Start()
KiteService.Start()
