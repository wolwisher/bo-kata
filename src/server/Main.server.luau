--!strict
-- Bo Kata! server entry point. Starts the services in order.

local Server = script.Parent
local DataService = require(Server:WaitForChild("DataService"))
local TeamService = require(Server:WaitForChild("TeamService"))
local RooftopService = require(Server:WaitForChild("RooftopService"))
local WindService = require(Server:WaitForChild("WindService"))
local KiteService = require(Server:WaitForChild("KiteService"))
local PechService = require(Server:WaitForChild("PechService"))
local ShopService = require(Server:WaitForChild("ShopService"))
local TutorialService = require(Server:WaitForChild("TutorialService"))
local MonetizationService = require(Server:WaitForChild("MonetizationService"))
local LeaderboardService = require(Server:WaitForChild("LeaderboardService"))
local EventService = require(Server:WaitForChild("EventService"))
local DuelService = require(Server:WaitForChild("DuelService"))

DataService.Start()
TeamService.Start()
RooftopService.Start()
WindService.Start()
KiteService.Start()
PechService.Start()
ShopService.Start()
TutorialService.Start()
MonetizationService.Start()
LeaderboardService.Start()
EventService.Start()
DuelService.Start()
