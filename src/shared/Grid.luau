--!strict
-- Level map as a character grid. Pure logic, no Roblox services, so it can be tested outside Studio.
local Grid = {}

Grid.CELL = 10

export type Solid = { half: number, height: number }
export type Cell = { x: number, z: number }
export type Map = { w: number, h: number, rows: { string } }

local SOLIDS: { [string]: Solid } = {
	["#"] = { half = 5, height = 14 }, -- wall
	["k"] = { half = 5, height = 9 }, -- container
	["c"] = { half = 3.5, height = 4 }, -- low crate
	["v"] = { half = 4, height = 4.6 }, -- car
}
Grid.SOLIDS = SOLIDS

function Grid.parse(rows: { string }): Map
	return { w = #rows[1], h = #rows, rows = rows }
end

function Grid.at(map: Map, x: number, z: number): string
	if x < 1 or z < 1 or x > map.w or z > map.h then
		return "#"
	end
	return string.sub(map.rows[z], x, x)
end

function Grid.cellOf(wx: number, wz: number): (number, number)
	return math.floor(wx / Grid.CELL) + 1, math.floor(wz / Grid.CELL) + 1
end

function Grid.center(x: number, z: number): (number, number)
	return (x - 0.5) * Grid.CELL, (z - 0.5) * Grid.CELL
end

function Grid.walkable(map: Map, x: number, z: number): boolean
	return SOLIDS[Grid.at(map, x, z)] == nil
end

function Grid.solidAt(map: Map, wx: number, y: number, wz: number): boolean
	local x, z = Grid.cellOf(wx, wz)
	local solid = SOLIDS[Grid.at(map, x, z)]
	if not solid or y >= solid.height then
		return false
	end
	local cx, cz = Grid.center(x, z)
	return math.abs(wx - cx) <= solid.half and math.abs(wz - cz) <= solid.half
end

-- True when nothing solid lies between two points.
function Grid.clear(map: Map, ax: number, ay: number, az: number, bx: number, by: number, bz: number): boolean
	local dx, dy, dz = bx - ax, by - ay, bz - az
	local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dy * dy + dz * dz) / 0.8))
	for i = 1, steps - 1 do
		local t = i / steps
		if Grid.solidAt(map, ax + dx * t, ay + dy * t, az + dz * t) then
			return false
		end
	end
	return true
end

local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }

-- Shortest path by breadth-first search. The start cell is not included. Nil when unreachable.
function Grid.path(map: Map, sx: number, sz: number, tx: number, tz: number): { Cell }?
	if not Grid.walkable(map, tx, tz) then
		return nil
	end
	local function key(x: number, z: number): number
		return (z - 1) * map.w + x
	end
	local from: { [number]: number } = { [key(sx, sz)] = 0 }
	local queue: { Cell } = { { x = sx, z = sz } }
	local head = 1
	while head <= #queue do
		local cell = queue[head]
		head += 1
		if cell.x == tx and cell.z == tz then
			local path: { Cell } = {}
			local k = key(tx, tz)
			while from[k] ~= 0 do
				table.insert(path, 1, { x = (k - 1) % map.w + 1, z = math.floor((k - 1) / map.w) + 1 })
				k = from[k]
			end
			return path
		end
		for _, d in DIRS do
			local nx, nz = cell.x + d[1], cell.z + d[2]
			if from[key(nx, nz)] == nil and Grid.walkable(map, nx, nz) then
				local diagonal = d[1] ~= 0 and d[2] ~= 0
				local open = not diagonal
					or (Grid.walkable(map, cell.x + d[1], cell.z) and Grid.walkable(map, cell.x, cell.z + d[2]))
				if open then
					from[key(nx, nz)] = key(cell.x, cell.z)
					table.insert(queue, { x = nx, z = nz })
				end
			end
		end
	end
	return nil
end

function Grid.find(map: Map, char: string): { Cell }
	local found: { Cell } = {}
	for z = 1, map.h do
		for x = 1, map.w do
			if Grid.at(map, x, z) == char then
				table.insert(found, { x = x, z = z })
			end
		end
	end
	return found
end

return Grid
