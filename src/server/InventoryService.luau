--!strict
-- Kites a player owns. In memory for now; E4-3 will save this with ProfileStore.

local InventoryService = {}

export type KiteRecord = {
	model: string,
	color: Color3,
	source: string, -- "Looted", later "Shop", "Capsule"...
	fromUserId: number?,
	at: number,
}

local kitesByPlayer: { [Player]: { KiteRecord } } = {}

function InventoryService.AddKite(player: Player, record: KiteRecord)
	local list = kitesByPlayer[player]
	if not list then
		list = {}
		kitesByPlayer[player] = list
	end
	table.insert(list, record)
	player:SetAttribute("KitesOwned", #list)
end

function InventoryService.GetKites(player: Player): { KiteRecord }
	return table.clone(kitesByPlayer[player] or {})
end

function InventoryService.Remove(player: Player)
	kitesByPlayer[player] = nil
end

return InventoryService
