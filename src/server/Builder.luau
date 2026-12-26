--!strict
-- Turns a character map into the 3D level.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Grid = require(Shared.Grid)
local Levels = require(Shared.Levels)

local Builder = {}

local CELL = Grid.CELL
local Palettes = require(Shared.Palettes)
local RED = Color3.fromRGB(255, 73, 46)
local rgb = Color3.fromRGB

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = solid ~= false
	p.CanQuery = solid ~= false
	p.CanTouch = false
	p.CastShadow = solid ~= false
	p.Parent = parent
	return p
end

local function light(parent: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
end

local function sign(parent: BasePart, face: Enum.NormalId, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	gui.Parent = parent
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.Font = Enum.Font.Oswald
	label.Parent = gui
end

-- Greedy rectangles over one character, so a wall is a few big parts instead of hundreds.
local function rectangles(map: Grid.Map, char: string): { { number } }
	local used: { [number]: boolean } = {}
	local out = {}
	local function free(x: number, z: number): boolean
		return x <= map.w and z <= map.h and Grid.at(map, x, z) == char and not used[z * 100 + x]
	end
	for z = 1, map.h do
		for x = 1, map.w do
			if free(x, z) then
				local w, h = 1, 1
				while free(x + w, z) do
					w += 1
				end
				while true do
					local fits = true
					for i = 0, w - 1 do
						fits = fits and free(x + i, z + h)
					end
					if not fits then
						break
					end
					h += 1
				end
				for dz = 0, h - 1 do
					for dx = 0, w - 1 do
						used[(z + dz) * 100 + x + dx] = true
					end
				end
				table.insert(out, { x, z, w, h })
			end
		end
	end
	return out
end

local function car(parent: Instance, cf: CFrame, color: Color3)
	part(parent, Vector3.new(6, 1.8, 8), cf * CFrame.new(0, 1.7, 0), color, Enum.Material.Metal)
	part(parent, Vector3.new(5.2, 1.9, 4.4), cf * CFrame.new(0, 3.5, 0.3), rgb(22, 30, 38), Enum.Material.Glass)
	for _, side in { -1, 1 } do
		part(parent, Vector3.new(1.2, 0.5, 0.1), cf * CFrame.new(side * 2.1, 1.9, -4.03), rgb(255, 226, 170), Enum.Material.Neon, false)
		part(parent, Vector3.new(1.2, 0.4, 0.1), cf * CFrame.new(side * 2.1, 1.9, 4.03), RED, Enum.Material.Neon, false)
		for _, front in { -1, 1 } do
			local wheel = part(parent, Vector3.new(0.8, 1.8, 1.8), cf * CFrame.new(side * 2.8, 0.9, front * 2.6), rgb(14, 14, 16), Enum.Material.Rubber, false)
			wheel.Shape = Enum.PartType.Cylinder
		end
	end
end

local function skyline(folder: Instance, map: Grid.Map, rng: Random, palette: Palettes.Palette)
	local w, h = map.w * CELL, map.h * CELL
	for i = 1, 34 do
		local angle = i / 34 * math.pi * 2
		local distance = math.max(w, h) * 0.75 + rng:NextNumber(40, 130)
		local height = rng:NextNumber(24, 80)
		local width = rng:NextNumber(18, 38)
		local at = CFrame.new(w / 2 + math.cos(angle) * distance, height / 2 - 6, h / 2 + math.sin(angle) * distance)
		local facing = CFrame.lookAt(at.Position, Vector3.new(w / 2, at.Y, h / 2))
		part(folder, Vector3.new(width, height, 16), facing, palette.top:Lerp(palette.wall, 0.25), Enum.Material.SmoothPlastic)
		for y = 6, height - 6, 9 do
			if rng:NextNumber() < 0.55 then
				local lit = if rng:NextNumber() < 0.5 then palette.a else palette.b
				part(folder, Vector3.new(width * rng:NextNumber(0.2, 0.75), 1.6, 0.3), facing * CFrame.new(rng:NextNumber(-2, 2), y - height / 2, -8.1), lit, Enum.Material.Neon, false)
			end
		end
	end
	-- Harbour cranes
	for _, corner in { { -30, -40 }, { w + 34, h * 0.4 }, { w * 0.6, -55 } } do
		local base = CFrame.new(corner[1], 0, corner[2])
		local steel = palette.top:Lerp(Color3.new(), 0.3)
		part(folder, Vector3.new(4, 70, 4), base * CFrame.new(0, 35, 0), steel, Enum.Material.Metal)
		part(folder, Vector3.new(56, 3, 3), base * CFrame.new(16, 70, 0) * CFrame.Angles(0, 0, 0.22), steel, Enum.Material.Metal)
		part(folder, Vector3.new(0.4, 34, 0.4), base * CFrame.new(38, 58, 0), steel, Enum.Material.Metal)
		part(folder, Vector3.new(1.4, 1.4, 1.4), base * CFrame.new(0, 71, 0), RED, Enum.Material.Neon, false)
	end
end

export type Built = { map: Grid.Map, folder: Folder, gate: Part }

function Builder.build(index: number): Built
	local level = Levels[index]
	local map = Grid.parse(level.map)
	local rng = Random.new(1987 + index)
	local old = workspace:FindFirstChild("Level")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Level"
	local w, h = map.w * CELL, map.h * CELL
	local palette = Palettes[level.palette]

	local ground = part(folder, Vector3.new(w + 500, 4, h + 500), CFrame.new(w / 2, -2, h / 2), palette.floor, Enum.Material.SmoothPlastic)
	ground.Name = "Ground"
	ground.Reflectance = 0.06
	-- A drafting grid shows through where the tape has no picture.
	for x = -240, w + 240, 20 do
		part(folder, Vector3.new(0.14, 0.05, h + 480), CFrame.new(x, 0.02, h / 2), palette.a, Enum.Material.Neon, false).Transparency = 0.78
	end
	for z = -240, h + 240, 20 do
		part(folder, Vector3.new(w + 480, 0.05, 0.14), CFrame.new(w / 2, 0.02, z), palette.a, Enum.Material.Neon, false).Transparency = 0.78
	end

	for i, r in rectangles(map, "#") do
		local cx, cz = (r[1] - 1 + r[3] / 2) * CELL, (r[2] - 1 + r[4] / 2) * CELL
		local size = Vector3.new(r[3] * CELL, 14, r[4] * CELL)
		local wall = part(folder, size, CFrame.new(cx, 7, cz), palette.wall:Lerp(palette.top, (i % 3) * 0.12), Enum.Material.SmoothPlastic)
		wall.Name = "Wall"
		part(folder, size + Vector3.new(0.15, -13, 0.15), CFrame.new(cx, 0.5, cz), palette.top, Enum.Material.SmoothPlastic, false)
		part(folder, Vector3.new(size.X + 0.2, 0.3, size.Z + 0.2), CFrame.new(cx, 13.9, cz), palette.a, Enum.Material.Neon, false)
		part(folder, Vector3.new(size.X + 0.12, 0.22, size.Z + 0.12), CFrame.new(cx, 1.1, cz), palette.b, Enum.Material.Neon, false)
	end

	for i, r in rectangles(map, "k") do
		local cx, cz = (r[1] - 1 + r[3] / 2) * CELL, (r[2] - 1 + r[4] / 2) * CELL
		local colors = { palette.a:Lerp(palette.wall, 0.45), palette.b:Lerp(palette.wall, 0.55), palette.wall:Lerp(palette.low, 0.4), palette.a:Lerp(palette.top, 0.5) }
		local box = part(folder, Vector3.new(r[3] * CELL, 9, r[4] * CELL), CFrame.new(cx, 4.5, cz), colors[i % 4 + 1], Enum.Material.Metal)
		sign(box, Enum.NormalId.Front, "SIDE A", rgb(255, 245, 227))
		sign(box, Enum.NormalId.Back, "◀◀  0" .. i, rgb(255, 245, 227))
	end

	for z = 1, map.h do
		for x = 1, map.w do
			local c = Grid.at(map, x, z)
			local cx, cz = Grid.center(x, z)
			if c == "c" then
				part(folder, Vector3.new(7, 4, 7), CFrame.new(cx, 2, cz), palette.wall:Lerp(palette.low, 0.35), Enum.Material.Wood)
				part(folder, Vector3.new(7.15, 0.35, 7.15), CFrame.new(cx, 3.5, cz), palette.b, Enum.Material.Neon, false)
			elseif c == "v" then
				local colors = { rgb(196, 200, 196), rgb(120, 34, 30), rgb(28, 30, 36), rgb(40, 70, 96) }
				car(folder, CFrame.new(cx, 0, cz) * CFrame.Angles(0, rng:NextInteger(0, 1) * math.pi, 0), colors[rng:NextInteger(1, 4)])
			elseif c == "g" then
				part(folder, Vector3.new(CELL, 0.2, CELL), CFrame.new(cx, 0.05, cz), palette.b:Lerp(palette.floor, 0.75), Enum.Material.SmoothPlastic, false)
			end
			-- Lamps on a sparse, regular pattern
			if c ~= "#" and (x + z * 3) % 11 == 0 then
				local height = if level.roof then 15.4 else 13
				local bulb = part(folder, Vector3.new(4.5, 0.3, 0.7), CFrame.new(cx, height, cz), rgb(255, 214, 150), Enum.Material.Neon, false)
				light(bulb, if (x + z) % 2 == 0 then palette.a else palette.b, 32, 0.8)
				if not level.roof then
					part(folder, Vector3.new(w, 0.15, 0.15), CFrame.new(w / 2, height + 0.3, cz), rgb(20, 20, 24), Enum.Material.Metal, false)
				end
			end
		end
	end

	if level.roof then
		part(folder, Vector3.new(w, 1, h), CFrame.new(w / 2, 16.5, h / 2), palette.top, Enum.Material.SmoothPlastic)
		for x = CELL * 2, w - CELL, CELL * 3 do
			part(folder, Vector3.new(1.2, 1.4, h), CFrame.new(x, 15.4, h / 2), palette.wall, Enum.Material.SmoothPlastic, false)
		end
	end

	local exit = Grid.find(map, "X")[1]
	local ex, ez = Grid.center(exit.x, exit.z)
	local gate = part(folder, Vector3.new(7, 0.4, 7), CFrame.new(ex, 0.2, ez), RED, Enum.Material.Neon, false)
	gate.Name = "Gate"
	light(gate, RED, 24, 2)
	local beam = part(folder, Vector3.new(6, 16, 6), CFrame.new(ex, 8, ez), RED, Enum.Material.ForceField, false)
	beam.Name = "Beam"
	beam.Transparency = 0.35

	local check = Grid.find(map, "C")[1]
	local px, pz = Grid.center(check.x, check.z)
	part(folder, Vector3.new(5, 0.2, 5), CFrame.new(px, 0.1, pz), palette.b, Enum.Material.Neon, false).Transparency = 0.6

	skyline(folder, map, rng, palette)
	folder.Parent = workspace
	return { map = map, folder = folder, gate = gate }
end

return Builder
