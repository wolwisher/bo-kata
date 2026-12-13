--!strict
-- E12-2: custom analytics events that show in Creator Hub analytics.
-- Every call is wrapped in pcall: analytics must never break gameplay.

local AnalyticsService = game:GetService("AnalyticsService")

local Analytics = {}

-- Tutorial funnel steps (Creator Hub → Analytics → Funnels → Onboarding).
function Analytics.TutorialStep(player: Player, step: number, name: string)
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
end

-- One-off custom events: "TutorialDone", "FirstCut", "FirstLoot", "FirstPurchase", ...
function Analytics.Custom(player: Player, eventName: string, value: number?)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, eventName, value or 1)
	end)
end

-- Coin sources and sinks (Creator Hub → Analytics → Economy).
function Analytics.Coins(player: Player, amount: number, balance: number, reason: string, sku: string?)
	pcall(function()
		local flow = if amount >= 0 then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink
		local transaction = if amount >= 0
			then Enum.AnalyticsEconomyTransactionType.Gameplay.Name
			else Enum.AnalyticsEconomyTransactionType.Shop.Name
		AnalyticsService:LogEconomyEvent(player, flow, "Coins", math.abs(amount), balance, transaction, sku or reason)
	end)
end

return Analytics
