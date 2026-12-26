-- Run with: lune run tests/levels
local Grid = require("../src/shared/Grid")
local Levels = require("../src/shared/Levels")
local allowed = "[#kcvg%.SCXmpfershUB]"
local failed = 0
local function check(ok, message)
	if not ok then
		failed += 1
		print("FAIL " .. message)
	end
end
for i, level in Levels do
	local map = Grid.parse(level.map)
	local label = i .. " " .. level.name
	for z, row in level.map do
		check(#row == map.w, label .. " row " .. z .. " width " .. #row .. " expected " .. map.w)
		check(row:gsub(allowed, "") == "", label .. " row " .. z .. " has unknown characters")
		check(row:sub(1, 1) == "#" and row:sub(-1) == "#", label .. " row " .. z .. " is open at the side")
	end
	check(not level.map[1]:find("[^#]") and not level.map[map.h]:find("[^#]"), label .. " is open at the end")
	local starts = Grid.find(map, "S")
	check(#starts == 1, label .. " needs one start")
	check(#Grid.find(map, "X") == 1, label .. " needs one exit")
	check(#Grid.find(map, "C") >= 1, label .. " needs a checkpoint")
	local enemies = 0
	for z = 1, map.h do
		for x = 1, map.w do
			local c = Grid.at(map, x, z)
			if c ~= "." and Grid.walkable(map, x, z) and c ~= "S" then
				check(Grid.path(map, starts[1].x, starts[1].z, x, z) ~= nil, label .. " cannot reach " .. c .. " at " .. x .. "," .. z)
			end
			if c:find("[ershUB]") then
				enemies += 1
			end
		end
	end
	local path = Grid.path(map, starts[1].x, starts[1].z, Grid.find(map, "X")[1].x, Grid.find(map, "X")[1].z) or {}
	print(label, map.w .. "x" .. map.h, "enemies " .. enemies, "path " .. #path)
end
-- Line of sight: crates hide a crouching player, not a standing one.
local lane = Grid.parse({ "#######", "#..c..#", "#..#..#", "#######" })
check(Grid.clear(lane, 15, 5, 15, 55, 4.5, 15), "standing player should be visible over a crate")
check(not Grid.clear(lane, 15, 5, 15, 45, 1.8, 15), "crouched player should be hidden behind a crate")
check(not Grid.clear(lane, 15, 5, 25, 55, 5, 25), "walls should block sight")
print(failed == 0 and "ALL PASSED" or failed .. " FAILED")
if failed > 0 then error("level tests failed") end
