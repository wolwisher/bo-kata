--!strict
-- E6-2 rooftop decor grid (pure, unit-tested). Cells are (cx, cz) in 1..Grid; offsets are studs from the
-- roof centre in the roof's own X/Z.

local DecorGrid = {}

export type Settings = { Cell: number, Grid: number, PadClear: number, BlockedCells: { string } }

function DecorGrid.Offset(settings: Settings, cx: number, cz: number): (number, number)
	local mid = (settings.Grid + 1) / 2
	return (cx - mid) * settings.Cell, (cz - mid) * settings.Cell
end

-- Nearest cell to a point given as an offset from the roof centre, or nil if off the grid.
function DecorGrid.CellAt(settings: Settings, x: number, z: number): (number?, number?)
	local mid = (settings.Grid + 1) / 2
	local cx = math.floor(x / settings.Cell + mid + 0.5)
	local cz = math.floor(z / settings.Cell + mid + 0.5)
	if cx < 1 or cz < 1 or cx > settings.Grid or cz > settings.Grid then
		return nil, nil
	end
	return cx, cz
end

function DecorGrid.Key(cx: number, cz: number): string
	return cx .. "," .. cz
end

function DecorGrid.IsValidCell(settings: Settings, cx: unknown, cz: unknown): boolean
	if typeof(cx) ~= "number" or typeof(cz) ~= "number" then
		return false
	end
	if cx % 1 ~= 0 or cz % 1 ~= 0 or cx < 1 or cz < 1 or cx > settings.Grid or cz > settings.Grid then
		return false
	end
	local x, z = DecorGrid.Offset(settings, cx, cz)
	if math.abs(x) < settings.PadClear and math.abs(z) < settings.PadClear then
		return false
	end
	return table.find(settings.BlockedCells, DecorGrid.Key(cx, cz)) == nil
end

return DecorGrid
