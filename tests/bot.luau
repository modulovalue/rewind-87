-- Test build only. Plays the campaign and reports to the Studio log.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LogService = game:GetService("LogService")
local Grid = require(ReplicatedStorage.Shared.Grid)
local Levels = require(ReplicatedStorage.Shared.Levels)
return function(api)
	local player = Players.LocalPlayer
	local function say(...)
		print("[KT]", ...)
	end
	LogService.MessageOut:Connect(function(message, kind)
		if kind == Enum.MessageType.MessageError then
			say("ERROR", message)
		end
	end)
	task.spawn(function()
		local controls = require(player.PlayerScripts:WaitForChild("PlayerModule")):GetControls()
		-- Roblox switches the controls back on when the mouse or keyboard is touched.
		task.spawn(function() while true do controls:Disable() task.wait(0.25) end end)
		while not player:GetAttribute("Loaded") do task.wait() end
		task.wait(3)
		say("menu", api.mode())
		api.play(api.start)
		local level, began, deaths, wasDead, stuck, lastPos, trick = 0, os.clock(), 0, false, 0, Vector3.zero, 0
		while true do
			task.wait()
			local mode = api.mode()
			if api.level() ~= level then
				if level > 0 then say("level done", level, string.format("%.0fs", os.clock() - began), "deaths", deaths) end
				level, began, deaths = api.level(), os.clock(), 0
			end
			if mode == "dead" and not wasDead then deaths += 1 end
			wasDead = mode == "dead"
			if mode == "menu" and os.clock() - began > 20 and level >= 1 then say("FINISHED") break end
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if mode ~= "play" or not root or not humanoid then continue end
			local map = Grid.parse(Levels[level].map)
			local here = root.Position
			if (here - lastPos).Magnitude < 0.05 then stuck += 1 else stuck = 0 end
			lastPos = here
			local goal, best = nil, math.huge
			for _, body in api.bodies() do
				if body.state == 6 then continue end
				local cx, cz = Grid.cellOf(here.X, here.Z)
				local ex, ez = Grid.cellOf(body.pos.X, body.pos.Z)
				local path = Grid.path(map, cx, cz, ex, ez)
				if path and #path < best then goal, best = body, #path end
			end
			local target
			if goal then
				local eye = workspace.CurrentCamera.CFrame.Position
				local chest = goal.pos + Vector3.new(0, 4.4 * goal.info.scale, 0)
				if Grid.clear(map, eye.X, eye.Y, eye.Z, chest.X, chest.Y, chest.Z) and (chest - eye).Magnitude < 75 then
					api.aim(chest)
					humanoid:MoveTo(root.Position + (root.CFrame.RightVector * math.sin(os.clock() * 1.7) * 6))
					if (goal.pos - here).Magnitude < 9 and trick < os.clock() then
						api.begin(if math.random() < 0.4 then "grab" else "takedown") trick = os.clock() + 0.5
					else
						api.begin("fire") api.finish("fire")
					end
					if math.random() < 0.004 then api.begin("dive") elseif math.random() < 0.006 then api.begin("rewind") elseif math.random() < 0.003 then api.begin("swap") elseif math.random() < 0.003 then api.begin("crouch") end
					continue
				end
				target = goal.pos
			else
				local x = Grid.find(map, "X")[1]
				local gx, gz = Grid.center(x.x, x.z)
				target = Vector3.new(gx, 0, gz)
			end
			local cx, cz = Grid.cellOf(here.X, here.Z)
			if not Grid.walkable(map, cx, cz) then
				-- Beside or on top of an obstacle: step out to the closest free cell first.
				local near = math.huge
				for dx = -1, 1 do for dz = -1, 1 do
					local wx, wz = Grid.center(cx + dx, cz + dz)
					local d = (Vector3.new(wx, here.Y, wz) - here).Magnitude
					if Grid.walkable(map, cx + dx, cz + dz) and d < near then near = d target = Vector3.new(wx, here.Y, wz) end
				end end
				humanoid:MoveTo(target)
				if stuck > 60 then stuck = 0 api.begin("dive") say("stuck beside", level, here) end
				continue
			end
			local tx, tz = Grid.cellOf(target.X, target.Z)
			local path = Grid.path(map, cx, cz, tx, tz)
			if path and path[1] then
				local gx, gz = Grid.center(path[1].x, path[1].z)
				api.aim(Vector3.new(gx, 4.5, gz))
				humanoid:MoveTo(Vector3.new(gx, here.Y, gz))
			else
				humanoid:MoveTo(target)
			end
			if stuck > 60 then stuck = 0 api.begin("dive") say("stuck", level, here, api.state(), "goal", goal and goal.pos, goal and goal.state, "path", path and #path, "target", target) end
			if os.clock() - began > 240 then say("TIMEOUT level", level, here, "enemies", #api.bodies()) break end
		end
	end)
end
