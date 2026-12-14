--!strict
-- Hides Roblox's built-in player list. It sits in the top-right corner, on top of this
-- game's own buttons (menu close X buttons, DECOR, settings), so taps there opened a
-- player card instead of pressing the button. Scores are still shown in the game's own HUD.
-- Also hides the chat message window: it sits in the top-left corner on top of SHOP and the
-- other left-hand buttons, so clicks there went into chat. Speech bubbles above players
-- and the chat input bar (press /) still work, so players can still talk.

local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

task.spawn(function()
	for _ = 1, 20 do
		local config = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
		if config then
			config.Enabled = false
			return
		end
		task.wait(0.5)
	end
end)

for _ = 1, 10 do
	local ok = pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	if ok then
		break
	end
	task.wait(0.5)
end
