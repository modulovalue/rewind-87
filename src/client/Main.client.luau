--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Grid = require(Shared.Grid)
local Weapons = require(Shared.Weapons)
local Levels = require(Shared.Levels)
local Palettes = require(Shared.Palettes)
local Products = require(Shared.Products)
local MarketplaceService = game:GetService("MarketplaceService")
local Hud = require(script.Parent.Hud)
local View = require(script.Parent.EnemyView)
local ViewModel = require(script.Parent.ViewModel)
local Sound = require(script.Parent.Sound)

local toServer = ReplicatedStorage:WaitForChild("Action") :: RemoteEvent
local toClient = ReplicatedStorage:WaitForChild("Event") :: RemoteEvent
local snapshots = ReplicatedStorage:WaitForChild("Snapshot") :: UnreliableRemoteEvent

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
local rgb = Color3.fromRGB

for _, item in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu, Enum.CoreGuiType.PlayerList } do
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, item, false)
end

local effects = Instance.new("Folder")
effects.Name = "Effects"
effects.Parent = workspace

local profile: Hud.Profile = { coins = 0, level = 1, owned = {}, paint = "steel", tutorial = false }
local levelIndex = 1
local levelMap: Grid.Map? = nil
local mode = "menu" -- menu, story, play, dead
local ammo: { [string]: number } = {}
local weapon = Weapons.byId.pistol
local nextShot, reloadUntil = 0, 0
local firing, aiming, sprintKey, crouched, focus = false, false, false, false, false
local recoil, dragLook = Vector2.zero, Vector2.zero
local clean: CFrame? = nil
local shake = 0
local eyeDrop, tilt = 0, 0
local spread = 0
local deathAt = 0

type Dive = { velocity: Vector3, start: number, wall: Vector3?, wallAt: number, ran: number }
local dive: Dive? = nil
local slide: { velocity: Vector3, start: number }? = nil
local roll: { start: number, dir: Vector3, velocity: Vector3 }? = nil
local scene: { start: number, length: number, variant: number, cf: CFrame, hits: { number } }? = nil
local spool: { start: number, length: number, path: { Vector3 } }? = nil
local mash: (() -> ())? = nil
local slowSent = false
local hostage: { id: number, untilTime: number }? = nil
local did: { [string]: boolean } = {}

local function paintColor(): Color3
	for _, p in Weapons.paints do
		if p.id == profile.paint then
			return p.color
		end
	end
	return Weapons.paints[1].color
end

local function unlocked(w: Weapons.Weapon): boolean
	return profile.owned[w.id] == true or (w.level ~= nil and math.max(profile.level, levelIndex) >= w.level)
end

local function parts(): (BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?, character:FindFirstChildOfClass("Humanoid")
end

local function showAmmo()
	Hud.weapon(weapon.name, if os.clock() < reloadUntil then "..." else ammo[weapon.id] .. " / " .. weapon.mag)
end

local function equip(w: Weapons.Weapon)
	if not unlocked(w) then
		return
	end
	weapon = w
	ammo[w.id] = ammo[w.id] or w.mag
	reloadUntil = 0
	nextShot = os.clock() + 0.25
	ViewModel.equip(w.id, paintColor())
	Sound.reload()
	showAmmo()
end

local function cycle(direction: number)
	local list = {}
	local at = 1
	for _, w in Weapons.list do
		if unlocked(w) then
			table.insert(list, w)
			if w == weapon then
				at = #list
			end
		end
	end
	equip(list[(at - 1 + direction) % #list + 1])
end

local function reload()
	if mode ~= "play" or os.clock() < reloadUntil or ammo[weapon.id] == weapon.mag or scene then
		return
	end
	local w = weapon
	reloadUntil = os.clock() + w.reload
	ViewModel.reload(w.reload)
	Sound.reload()
	showAmmo()
	local mine = reloadUntil
	task.delay(w.reload, function()
		if reloadUntil == mine then
			ammo[w.id] = w.mag
			reloadUntil = 0
			Sound.tick(1.6)
			showAmmo()
		end
	end)
end

local function rayParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { effects, ViewModel.folder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	return params
end

local function neon(size: Vector3, cf: CFrame, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material, p.Size, p.CFrame, p.Color = Enum.Material.Neon, size, cf, color
	p.Parent = effects
	return p
end

local function sparks(at: Vector3, normal: Vector3, color: Color3, count: number)
	for _ = 1, count do
		local d = (normal + Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5) * 1.6).Unit
		local p = neon(Vector3.new(0.07, 0.07, 0.5), CFrame.lookAt(at, at + d), color)
		TweenService:Create(p, TweenInfo.new(0.25 + math.random() * 0.2), { CFrame = CFrame.lookAt(at + d * (2 + math.random() * 3), at + d * 9), Transparency = 1 }):Play()
		Debris:AddItem(p, 0.5)
	end
end

local function shoot()
	local now = os.clock()
	if mode ~= "play" or scene or mash or spool or hostage or now < nextShot or now < reloadUntil then
		return
	end
	if ammo[weapon.id] <= 0 then
		reload()
		return
	end
	local rapid = if (player:GetAttribute("Rapid") or 0) > now then 1.7 else 1
	nextShot = now + 1 / (weapon.rate * rapid)
	ammo[weapon.id] -= 1
	local origin = camera.CFrame.Position
	local forward = camera.CFrame
	if touch then
		-- A gentle nudge towards the closest enemy makes thumbs competitive.
		local best = math.cos(math.rad(4))
		for _, body in View.bodies do
			if body.state == 6 then
				continue
			end
			local to = body.parts.Torso.Position + Vector3.new(0, 0.5, 0) - origin
			local dot = to.Unit:Dot(camera.CFrame.LookVector)
			if dot > best then
				best = dot
				forward = CFrame.lookAt(origin, origin + to)
			end
		end
	end
	local params = rayParams()
	local wide = math.rad(weapon.spread * (if aiming then 0.35 else 1) + spread * (if aiming then 0.2 else 0.8))
	if weapon.pellets > 1 then
		wide = math.rad(weapon.spread)
	end
	local hits: { any } = {}
	for i = 1, weapon.pellets do
		local d = (forward * CFrame.Angles(0, 0, math.random() * math.pi * 2) * CFrame.Angles(wide * math.sqrt(math.random()), 0, 0)).LookVector
		local result = workspace:Raycast(origin, d * weapon.range, params)
		local reach = if result then result.Position else origin + d * weapon.range
		if result then
			local hit = View.byPart[result.Instance]
			if hit and hit.body.state ~= 6 then
				table.insert(hits, { hit.body.id, hit.head })
				hit.body.flash = 1
				sparks(result.Position, result.Normal, if hit.head then rgb(255, 240, 200) else hit.body.info.accent, if i <= 3 then 6 else 2)
			else
				sparks(result.Position, result.Normal, rgb(255, 196, 110), if i <= 3 then 4 else 1)
			end
		end
		if i <= 4 then
			local from = ViewModel.muzzle()
			local length = (reach - from).Magnitude
			if length > 3 then
				local tracer = neon(Vector3.new(0.05, 0.05, length), CFrame.lookAt(from, reach) * CFrame.new(0, 0, -length / 2), rgb(255, 226, 160))
				tracer.Transparency = 0.4
				TweenService:Create(tracer, TweenInfo.new(0.09), { Transparency = 1 }):Play()
				Debris:AddItem(tracer, 0.12)
			end
		end
	end
	toServer:FireServer("Fire", weapon.id, hits)
	ViewModel.shoot()
	Sound.shot(weapon.pitch, weapon.silent)
	local force = weapon.recoil * (if aiming then 0.7 else 1) * (if crouched then 0.75 else 1)
	recoil += Vector2.new((math.random() - 0.5) * force * 0.7, force)
	spread = math.min(3, spread + weapon.recoil * 0.35)
	shake = math.max(shake, weapon.recoil * 0.05)
	if ammo[weapon.id] == 0 then
		task.delay(0.15, reload)
	end
	showAmmo()
end

-- The nearest enemy that a takedown would work on.
local function victim(): any
	local root = parts()
	if not root or mode ~= "play" then
		return nil
	end
	local best, bestD = nil, 9.5
	for _, body in View.bodies do
		local to = body.pos - Vector3.new(root.Position.X, 0, root.Position.Z)
		local d = to.Magnitude
		local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		if d < bestD and not body.info.boss and body.state < 3 and (body.state < 2 or body.hp <= 0.4) and look.Magnitude > 0.1 and to.Unit:Dot(look.Unit) > 0.4 then
			best, bestD = body, d
		end
	end
	return best
end

local function punch()
	if mode ~= "play" or scene or mash then
		return
	end
	local root = parts()
	if not root or os.clock() < nextShot then
		return
	end
	nextShot = os.clock() + 0.4
	ViewModel.punch()
	Sound.whoosh(1.4)
	local best, bestD = nil, 8.5
	for _, body in View.bodies do
		local to = body.pos - Vector3.new(root.Position.X, 0, root.Position.Z)
		if to.Magnitude < bestD and to.Unit:Dot((camera.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit) > 0.5 then
			best, bestD = body, to.Magnitude
		end
	end
	if best then
		local target = best
		task.delay(0.12, function()
			toServer:FireServer("Punch", target.id)
			target.flash = 1
			shake = math.max(shake, 0.35)
			Sound.thud(1.3)
			sparks(target.pos + Vector3.new(0, 4, 0), Vector3.yAxis, rgb(255, 245, 227), 5)
		end)
	end
end

local function decide(join: boolean)
	if hostage then
		hostage = nil
		toServer:FireServer("Fate", join)
	end
end
local function takedown()
	if mash then
		mash()
		return
	end
	if hostage then
		decide(false)
		return
	end
	local body = victim()
	if body and not scene and not dive and not roll then
		toServer:FireServer("Takedown", body.id)
	else
		punch()
	end
end

local function grabKey()
	if hostage then
		decide(true)
		return
	end
	local body = victim()
	if body and not scene and not dive and not roll and not mash then
		toServer:FireServer("Grab", body.id)
	end
end

local function flat(v: Vector3): Vector3
	local f = v * Vector3.new(1, 0, 1)
	return if f.Magnitude > 0.05 then f.Unit else Vector3.zero
end

local function setCrouch(on: boolean)
	if crouched ~= on then
		crouched = on
		toServer:FireServer("Crouch", on)
	end
end

local function startDive()
	if mash then
		mash()
		return
	end
	local root, humanoid = parts()
	if mode ~= "play" or scene or not root or not humanoid then
		return
	end
	if dive and dive.wall then
		-- Wall jump: away from the wall, keeping the pace.
		local along = dive.velocity * Vector3.new(1, 0, 1)
		dive = { velocity = (along + dive.wall * 20).Unit * 33 + Vector3.new(0, 12, 0), start = os.clock(), wall = nil, wallAt = os.clock() + 0.25, ran = 0 }
		did.wall = true
		Sound.whoosh(0.8)
		return
	end
	if dive then
		-- A second press cancels the dive.
		dive.velocity = Vector3.new(dive.velocity.X, -34, dive.velocity.Z)
		return
	end
	if roll or humanoid.FloorMaterial == Enum.Material.Air then
		return
	end
	local dir = flat(humanoid.MoveDirection)
	if dir == Vector3.zero then
		dir = flat(camera.CFrame.LookVector)
	end
	local up = 10
	local params = rayParams()
	local ahead = workspace:Raycast(root.Position + Vector3.new(0, -1, 0), dir * 9, params)
	local above = workspace:Raycast(root.Position + Vector3.new(0, 4, 0), dir * 9, params)
	if ahead and not above then
		up = 15.5 -- Clears a crate or a car bonnet.
	end
	slide = nil
	dive = { velocity = dir * 31 + Vector3.new(0, up, 0), start = os.clock(), wall = nil, wallAt = 0, ran = 0 }
	Sound.whoosh(0.62)
	setCrouch(false)
end

local function crouchKey()
	local root, humanoid = parts()
	if mode ~= "play" or not root or not humanoid or dive or roll then
		return
	end
	local moving = flat(humanoid.MoveDirection)
	if not crouched and not slide and humanoid.WalkSpeed > 20 and moving ~= Vector3.zero then
		slide = { velocity = moving * 40, start = os.clock() }
		setCrouch(true)
		Sound.whoosh(0.9)
	else
		slide = nil
		setCrouch(not crouched)
	end
end

-- Controls ---------------------------------------------------------------------

local function begin(action: string)
	if action == "fire" then
		if mash then
			mash()
			return
		end
		firing = true
		shoot()
	elseif action == "aim" then
		aiming = if touch then not aiming else true
	elseif action == "dive" then
		startDive()
	elseif action == "crouch" then
		crouchKey()
	elseif action == "reload" then
		reload()
	elseif action == "takedown" then
		takedown()
	elseif action == "punch" then
		punch()
	elseif action == "grab" then
		grabKey()
	elseif action == "rewind" then
		toServer:FireServer("Rewind")
	elseif action == "focus" then
		focus = not focus
	elseif action == "swap" then
		cycle(1)
	elseif action == "sprint" then
		sprintKey = true
	end
end
local function finish(action: string)
	if action == "fire" then
		firing = false
	elseif action == "aim" and not touch then
		aiming = false
	elseif action == "sprint" then
		sprintKey = false
	end
end

local keys: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.Space] = "dive", [Enum.KeyCode.C] = "crouch", [Enum.KeyCode.LeftControl] = "crouch",
	[Enum.KeyCode.R] = "reload", [Enum.KeyCode.E] = "takedown", [Enum.KeyCode.F] = "punch", [Enum.KeyCode.Q] = "focus",
	[Enum.KeyCode.V] = "rewind", [Enum.KeyCode.G] = "grab", [Enum.KeyCode.DPadUp] = "grab", [Enum.KeyCode.DPadLeft] = "rewind", [Enum.KeyCode.LeftShift] = "sprint", [Enum.KeyCode.ButtonR2] = "fire", [Enum.KeyCode.ButtonL2] = "aim",
	[Enum.KeyCode.ButtonA] = "dive", [Enum.KeyCode.ButtonB] = "crouch", [Enum.KeyCode.ButtonX] = "reload",
	[Enum.KeyCode.ButtonY] = "takedown", [Enum.KeyCode.ButtonR1] = "punch", [Enum.KeyCode.ButtonL1] = "focus",
	[Enum.KeyCode.ButtonL3] = "sprint", [Enum.KeyCode.DPadRight] = "swap",
}
local numbers = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six }
UserInputService.InputBegan:Connect(function(input, busy)
	if busy or mode ~= "play" then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		begin("fire")
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		begin("aim")
	elseif keys[input.KeyCode] then
		begin(keys[input.KeyCode])
	else
		local n = table.find(numbers, input.KeyCode)
		if n and Weapons.list[n] and Weapons.list[n] ~= weapon then
			equip(Weapons.list[n])
		end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		finish("fire")
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		finish("aim")
	elseif keys[input.KeyCode] then
		finish(keys[input.KeyCode])
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseWheel and mode == "play" then
		cycle(if input.Position.Z > 0 then -1 else 1)
	end
end)

local takedownButton: TextButton? = nil
if touch then
	local pad = Hud.make("Frame", Hud.root, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -74), Size = UDim2.fromScale(0.62, 0.62), SizeConstraint = Enum.SizeConstraint.RelativeYY })
	local layout: { { any } } = {
		{ "FIRE", "fire", 0.8, 0.7, 0.31, Hud.RED }, { "AIM", "aim", 0.47, 0.78, 0.2, Hud.INK }, { "DIVE", "dive", 0.88, 0.4, 0.22, rgb(200, 130, 40) },
		{ "DUCK", "crouch", 0.2, 0.86, 0.2, Hud.INK }, { "TAKE\nDOWN", "takedown", 0.56, 0.5, 0.21, rgb(40, 120, 110) }, { "SLOW", "focus", 0.63, 0.23, 0.18, Hud.INK },
		{ "RELOAD", "reload", 0.33, 0.6, 0.17, Hud.INK }, { "GUN", "swap", 0.9, 0.14, 0.18, Hud.INK },
		{ "◀◀", "rewind", 0.36, 0.33, 0.2, rgb(150, 40, 34) }, { "GRAB", "grab", 0.13, 0.62, 0.17, rgb(40, 120, 110) },
	}
	for _, item in layout do
		local b = Hud.make("TextButton", pad, { Text = item[1], AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(item[3], item[4]), Size = UDim2.fromScale(item[5], item[5]), BackgroundTransparency = 0.35, BackgroundColor3 = item[6], TextSize = 15, AutoButtonColor = false })
		Hud.make("UICorner", b, { CornerRadius = UDim.new(1, 0) })
		Hud.make("UIStroke", b, { Color = Hud.IVORY, Transparency = 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		if item[2] == "takedown" then
			takedownButton = b
		end
		b.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType ~= Enum.UserInputType.Touch or input.UserInputState ~= Enum.UserInputState.Begin then
				return
			end
			begin(item[2])
			b.BackgroundTransparency = 0.05
			-- Dragging from a button also turns the camera, so you can aim while firing.
			local last = Vector2.new(input.Position.X, input.Position.Y)
			local connection: RBXScriptConnection
			connection = input.Changed:Connect(function(property)
				if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
					connection:Disconnect()
					finish(item[2])
					b.BackgroundTransparency = 0.35
				elseif property == "Position" then
					local at = Vector2.new(input.Position.X, input.Position.Y)
					dragLook += at - last
					last = at
				end
			end)
		end)
	end
end

-- Playable tutorial ------------------------------------------------------------

local lessons: { { text: string, touchText: string, done: () -> boolean } } = {}
local lesson = 0
lessons = {
	{ text = "WASD to move, mouse to look", touchText = "Left thumb moves, right thumb looks", done = function() return did.move end },
	{ text = "Hold SHIFT to sprint", touchText = "Push the stick all the way to sprint", done = function() return did.sprint end },
	{ text = "Press C while sprinting to slide. C also ducks", touchText = "DUCK while sprinting slides. It also ducks", done = function() return did.crouch end },
	{ text = "Press SPACE to dive. Time slows down. Press again to drop", touchText = "DIVE slows time. Tap again to drop", done = function() return did.dive end },
	{ text = "Right mouse to aim, left mouse to fire", touchText = "AIM, then hold and drag FIRE to shoot", done = function() return did.fire end },
	{ text = "Q slows time while you stand. Watch the green bar", touchText = "SLOW stops the rush. Watch the green bar", done = function() return did.focus end },
	{ text = "Press V to rewind. Your last four seconds stay behind and fight for you", touchText = "Tap ◀◀ to rewind. Your last four seconds fight for you", done = function() return did.rewind end },
	{ text = "Sneak up on a guard and press E. Weak enemies can be finished too", touchText = "Sneak up on a guard and tap TAKEDOWN", done = function() return did.takedown end },
	{ text = "Dive along a wall to run on it, then SPACE to jump off", touchText = "DIVE along a wall to run on it, DIVE again to jump off", done = function() return did.wall end },
	{ text = "Duck in tall grass and nobody can see you", touchText = "DUCK in tall grass and nobody can see you", done = function() return did.hidden end },
}

-- Rendering --------------------------------------------------------------------

type Shot = { part: BasePart, at: Vector3, dir: Vector3, speed: number, life: number }
local shots: { Shot } = {}
local lastLook = Vector2.zero

RunService:BindToRenderStep("KilltapePre", Enum.RenderPriority.Camera.Value - 1, function()
	-- Hand the untouched view back to the default camera, so effects never add up.
	if clean and camera.CameraType == Enum.CameraType.Custom then
		camera.CFrame = clean
	end
end)

local function turnCamera(cf: CFrame, yaw: number, pitch: number): CFrame
	local x, y = cf:ToOrientation()
	return CFrame.new(cf.Position) * CFrame.fromOrientation(math.clamp(x + pitch, -1.38, 1.38), y + yaw, 0)
end

RunService:BindToRenderStep("KilltapePost", Enum.RenderPriority.Camera.Value + 1, function(dt)
	dt = math.min(dt, 0.1)
	local now = os.clock()
	local root, humanoid = parts()
	local scale = workspace:GetAttribute("TimeScale") or 1
	local slow = scale < 1
	View.update(dt)

	for i = #shots, 1, -1 do
		local s = shots[i]
		local move = s.speed * dt * scale
		s.life -= dt * scale
		s.at += s.dir * move
		local map = levelMap
		if s.life <= 0 or s.at.Y < 0 or (map and Grid.solidAt(map, s.at.X, s.at.Y, s.at.Z)) then
			if s.life > 0 then
				sparks(s.at - s.dir, -s.dir, rgb(255, 170, 90), 3)
			end
			s.part:Destroy()
			table.remove(shots, i)
		else
			s.part.CFrame = CFrame.lookAt(s.at, s.at + s.dir)
		end
	end

	if mode == "menu" then
		Sound.intensity, Sound.boss = 0, false
		local t = now * 0.05
		camera.CameraType = Enum.CameraType.Scriptable
		local mid = Vector3.new(80, 0, 60)
		camera.CFrame = CFrame.lookAt(mid + Vector3.new(math.cos(t) * 95, 34, math.sin(t) * 95), mid + Vector3.new(0, 10, 0))
		camera.FieldOfView = 60
		ViewModel.update(dt, camera.CFrame, false, false, 0, Vector2.zero, true)
		Hud.frame(dt, 0, false, false, false, 100)
		return
	end
	if not root or not humanoid then
		ViewModel.update(dt, camera.CFrame, false, false, 0, Vector2.zero, true)
		return
	end
	if mode == "dead" then
		-- The camera falls to the ground before the screen goes dark.
		camera.CameraType = Enum.CameraType.Scriptable
		local t = math.min(1, (now - deathAt) / 0.75)
		local drop = t * t
		local from = clean or camera.CFrame
		camera.CFrame = CFrame.new(from.Position:Lerp(Vector3.new(from.X, 0.7, from.Z), drop)) * from.Rotation * CFrame.Angles(0, 0, 1.35 * drop)
		ViewModel.update(dt, camera.CFrame, false, false, 0, Vector2.zero, true)
		Hud.frame(dt, 0, true, false, false, 0)
		return
	end
	camera.CameraType = Enum.CameraType.Custom

	local move = flat(humanoid.MoveDirection)
	local forwardness = move:Dot(flat(camera.CFrame.LookVector))
	local wantsSprint = if touch then humanoid.MoveDirection.Magnitude > 0.92 and forwardness > 0.6 else sprintKey
	local sprinting = wantsSprint and not aiming and not firing and not slide and not dive and forwardness > 0.2
	if sprinting and crouched then
		setCrouch(false)
	end
	humanoid.WalkSpeed = if scene or mash or spool or hostage or mode ~= "play" then 0 elseif crouched then 9 elseif aiming then 11 elseif sprinting then 27 else 17
	local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude

	if firing and weapon.auto then
		shoot()
	end
	spread = math.max(0, spread - dt * 5)
	shake = math.max(0, shake - dt * (1.5 + shake * 4))

	-- Slow motion while diving or focusing
	local meter = player:GetAttribute("Meter") or 1
	if focus and meter <= 0.02 then
		focus = false
	end
	local wantsSlow = mode == "play" and (dive ~= nil or focus)
	if wantsSlow ~= slowSent then
		slowSent = wantsSlow
		toServer:FireServer("Slow", wantsSlow)
		Sound.whoosh(if wantsSlow then 0.45 else 1.5)
	end

	-- Permanent view changes: recoil and dragging from a touch button
	local view = camera.CFrame
	local kick = recoil * (1 - math.exp(-22 * dt))
	recoil -= kick
	local zoom = camera.FieldOfView / 75
	view = turnCamera(view, math.rad(-kick.X) - dragLook.X * 0.0052 * zoom, math.rad(kick.Y) - dragLook.Y * 0.0044 * zoom)
	dragLook = Vector2.zero
	clean = view
	local px, py = view:ToOrientation()
	local look = Vector2.new((py - lastLook.X + math.pi) % (math.pi * 2) - math.pi, px - lastLook.Y) / math.max(dt, 0.001)
	lastLook = Vector2.new(py, px)

	-- Temporary effects on top
	local lower = if crouched then 2.1 else 0
	if roll then
		lower = 1.5
	elseif dive then
		lower = 0.9
	end
	eyeDrop += (lower - eyeDrop) * (1 - math.exp(-12 * dt))
	local result = view + Vector3.new(0, -eyeDrop, 0)
	if dive then
		local side = dive.velocity:Dot(view.RightVector) / 31
		if dive.wall then
			side = dive.wall:Dot(view.RightVector) * 1.1
		end
		tilt += (-side * 0.28 - tilt) * (1 - math.exp(-14 * dt))
	else
		tilt *= math.exp(-10 * dt)
	end
	if math.abs(tilt) > 0.001 then
		result *= CFrame.Angles(0, 0, tilt)
	end
	if slide then
		result *= CFrame.Angles(0, 0, 0.07)
	end
	local r = roll
	if r then
		local t = (now - r.start) / 0.55
		if t >= 1 then
			roll = nil
		else
			local eased = t * t * (3 - 2 * t)
			local f, s = r.dir:Dot(flat(view.LookVector)), r.dir:Dot(view.RightVector)
			if math.abs(s) > math.abs(f) then
				result *= CFrame.Angles(0, 0, -math.sign(s) * eased * math.pi * 2)
			else
				result *= CFrame.Angles(-math.sign(f) * eased * math.pi * 2, 0, 0)
			end
		end
	end
	local sceneT: number? = nil
	local sc = scene
	if sc then
		local t = (now - sc.start) / sc.length
		while sc.hits[1] and t >= sc.hits[1] do
			table.remove(sc.hits, 1)
			shake = 1.1
			Sound.thud(2)
			Hud.blink(rgb(255, 245, 227), 0.12)
			sparks(sc.cf.Position + sc.cf.LookVector * 3 + Vector3.new(0, 4, 0), Vector3.yAxis, rgb(255, 245, 227), 10)
		end
		if t >= 1 then
			scene = nil
		else
			sceneT = t
			local eye = sc.cf.Position + Vector3.new(0, 5, 0)
			local down = if sc.variant == 2 then math.clamp((t - 0.45) * 4, 0, 1) * 2.8 elseif sc.variant == 1 then math.clamp((t - 0.6) * 2.5, 0, 1) * 1.6 else 0
			local at = CFrame.lookAt(eye, eye + sc.cf.LookVector * 3 + Vector3.new(0, -0.5 - down, 0)) * CFrame.new(0, 0, -0.4 * math.sin(t * math.pi))
			local ease = math.clamp(math.min(t * 6, (1 - t) * 6), 0, 1)
			result = result:Lerp(at, ease) * CFrame.Angles(0, 0, math.sin(t * 9) * 0.06)
		end
	end
	if shake > 0 then
		local n = now * 38
		result *= CFrame.Angles(math.noise(n, 0) * shake * 0.09, math.noise(0, n) * shake * 0.09, math.noise(n, n) * shake * 0.12)
	end
	camera.CFrame = result

	local fov = if sceneT then 62 elseif aiming then weapon.zoom elseif dive then 62 elseif slow then 66 elseif sprinting or slide then 84 else 75
	camera.FieldOfView += (fov - camera.FieldOfView) * (1 - math.exp(-(if dive then 7 else 14) * dt))
	local scoped = aiming and weapon.id == "lynx" and camera.FieldOfView < 24
	ViewModel.update(dt, camera.CFrame, aiming, sprinting, speed, look, scoped or roll ~= nil or mode ~= "play", sceneT, if sc then sc.variant else nil)

	-- Interface
	Hud.stats(humanoid.Health, player:GetAttribute("Shield") or 0, meter)
	Hud.frame(dt, spread + weapon.spread * 0.5 + speed * 0.04, aiming, scoped, slow and mode == "play", humanoid.Health)
	Hud.tape(player:GetAttribute("Tape") or 0, if touch then "" else "  [V]")
	Hud.hidden(player:GetAttribute("Hidden") == true)
	local target = victim()
	local ready = target ~= nil and scene == nil
	if hostage and now > hostage.untilTime then
		hostage = nil
	end
	if hostage then
		Hud.prompt(if touch then "TAKEDOWN: KNOCK OUT     GRAB: JOIN MY CREW" else "[E]  KNOCK OUT     [G]  JOIN MY CREW")
	else
		Hud.prompt(if ready then (if touch then "TAKEDOWN     GRAB" else "[E]  TAKEDOWN     [G]  GRAB") else "")
	end
	if takedownButton then
		takedownButton.BackgroundTransparency = if ready then 0 else 0.55
	end
	local boss, danger = nil, 0
	for _, body in View.bodies do
		if body.info.boss then
			boss = body
		end
		if body.state == 2 then
			danger = 1
		end
	end
	Sound.intensity = danger
	Sound.boss = boss ~= nil
	Hud.boss(if boss then boss.info.name else nil, if boss then boss.hp else 0)

	did.move = did.move or speed > 8
	did.sprint = did.sprint or (sprinting and speed > 20)
	did.crouch = did.crouch or crouched
	did.dive = did.dive or dive ~= nil
	did.fire = did.fire or firing
	did.focus = did.focus or focus
	did.hidden = did.hidden or player:GetAttribute("Hidden") == true
	if mode == "play" and lesson > 0 then
		local current = lessons[lesson]
		if not current then
			lesson = 0
			toServer:FireServer("Tutorial")
			Hud.hint("That's everything. Finish the job.", 3)
		elseif current.done() then
			lesson += 1
			Sound.tick(2.2)
		else
			Hud.hint(if touch then current.touchText else current.text, 0.5)
		end
	end
end)

-- Removes the part of a forced velocity that points into a wall, so speed never pushes the player inside one.
local function slip(root: BasePart, velocity: Vector3): Vector3
	local level = velocity * Vector3.new(1, 0, 1)
	if level.Magnitude < 1 then
		return velocity
	end
	local params = rayParams()
	for _, height in { -1.6, 0.8 } do
		local hit = workspace:Raycast(root.Position + Vector3.new(0, height, 0), level.Unit * 2.4, params)
		if hit and math.abs(hit.Normal.Y) < 0.3 then
			local into = level:Dot(hit.Normal)
			if into < 0 then
				level -= hit.Normal * into
			end
		end
	end
	return Vector3.new(level.X, velocity.Y, level.Z)
end

-- Movement that the default controller does not know. Runs before physics.
RunService.PreSimulation:Connect(function(dt)
	local root, humanoid = parts()
	if not root or not humanoid or humanoid.Health <= 0 then
		dive, slide, roll = nil, nil, nil
		return
	end
	local now = os.clock()
	local sp = spool
	if sp then
		local t = (now - sp.start) / sp.length
		if t >= 1 then
			spool = nil
		else
			local at = (1 - t * t * (3 - 2 * t)) * (#sp.path - 1) + 1
			local i = math.floor(at)
			local p = sp.path[i]:Lerp(sp.path[math.min(i + 1, #sp.path)], at - i)
			root.CFrame = CFrame.new(p) * root.CFrame.Rotation
			root.AssemblyLinearVelocity = Vector3.zero
		end
		return
	end
	local d = dive
	if d then
		local v = d.velocity
		local steer = flat(humanoid.MoveDirection) * 34 * dt
		local level = Vector3.new(v.X, 0, v.Z) + steer
		if level.Magnitude > 33 then
			level = level.Unit * 33
		end
		d.velocity = Vector3.new(level.X, v.Y - 17.5 * dt, level.Z)
		d.wall = nil
		if d.ran < 1.3 and now > d.wallAt and level.Magnitude > 12 then
			local heading = level.Unit
			local side = heading:Cross(Vector3.yAxis)
			for _, way in { side, -side } do
				local wall = workspace:Raycast(root.Position, way * 3.4, rayParams())
				if wall and wall.Instance.Size.Y > 7 and math.abs(wall.Normal.Y) < 0.1 then
					d.wall = wall.Normal
					d.ran += dt
					local along = heading - wall.Normal * heading:Dot(wall.Normal)
					d.velocity = along.Unit * 33 - wall.Normal * 2 + Vector3.new(0, math.max(d.velocity.Y, 1.5 - d.ran * 3), 0)
					break
				end
			end
		end
		root.AssemblyLinearVelocity = slip(root, d.velocity)
		local below = workspace:Raycast(root.Position, Vector3.new(0, -(humanoid.HipHeight + root.Size.Y / 2 + 0.5), 0), rayParams())
		if (now - d.start > 0.3 and below and d.velocity.Y <= 0) or now - d.start > 5 then
			dive = nil
			roll = { start = now, dir = flat(d.velocity), velocity = level }
			shake = math.max(shake, 0.4)
			Sound.thud(0.9)
		end
		return
	end
	local r = roll
	if r then
		-- Keep the momentum through the roll.
		local v = r.velocity * math.clamp(1 - (now - r.start) * 0.7, 0.4, 1) * 0.85
		root.AssemblyLinearVelocity = slip(root, Vector3.new(v.X, root.AssemblyLinearVelocity.Y, v.Z))
		return
	end
	local s = slide
	if s then
		local t = (now - s.start) / 0.75
		if t >= 1 or root.AssemblyLinearVelocity.Magnitude < 4 and t > 0.2 then
			slide = nil
		else
			local v = s.velocity * (1 - t * 0.6)
			root.AssemblyLinearVelocity = slip(root, Vector3.new(v.X, root.AssemblyLinearVelocity.Y, v.Z))
		end
	end
end)

-- Server events ----------------------------------------------------------------

local grassFolder: Folder? = nil
local function growGrass(map: Grid.Map, palette: Palettes.Palette)
	if grassFolder then
		grassFolder:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Grass"
	local rng = Random.new(17)
	for _, cell in Grid.find(map, "g") do
		local cx, cz = Grid.center(cell.x, cell.z)
		for _ = 1, 26 do
			local h = rng:NextNumber(2.6, 4.1)
			local blade = Instance.new("WedgePart")
			blade.Anchored, blade.CanCollide, blade.CanQuery, blade.CanTouch, blade.CastShadow = true, false, false, false, false
			blade.Size = Vector3.new(0.14, h, 0.55)
			blade.Color = palette.b:Lerp(palette.top, rng:NextNumber(0.35, 0.75))
			blade.Material = Enum.Material.SmoothPlastic
			blade.CFrame = CFrame.new(cx + rng:NextNumber(-4.8, 4.8), h / 2, cz + rng:NextNumber(-4.8, 4.8)) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, 6.28), rng:NextNumber(-0.2, 0.2))
			blade.Parent = f
		end
	end
	f.Parent = workspace
	grassFolder = f
end

-- A sunset painted on a ring of panels around the level.
local skyFolder: Folder? = nil
local function paintSky(map: Grid.Map, palette: Palettes.Palette)
	if skyFolder then
		skyFolder:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Sky"
	local mid = Vector3.new(map.w * 5, 0, map.h * 5)
	local function sheet(size: Vector3, cf: CFrame, color: Color3)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material, p.Size, p.CFrame, p.Color = Enum.Material.Neon, size, cf, color
		p.Parent = f
	end
	-- Neon ignores the level lighting, so the bands keep their colour.
	local function glow(c: Color3): Color3
		return Color3.new(c.R * 0.62, c.G * 0.62, c.B * 0.62)
	end
	for band = 0, 11 do
		local t = band / 11
		local color = if t < 0.45 then palette.low:Lerp(palette.top, t * 1.1) else palette.low:Lerp(palette.top, math.min(1, 0.5 + (t - 0.45) * 1.2))
		for i = 0, 11 do
			local cf = CFrame.new(mid) * CFrame.Angles(0, i / 12 * math.pi * 2, 0) * CFrame.new(0, 10 + band * 38, 640)
			sheet(Vector3.new(352, 38.5, 1), cf, glow(color))
		end
	end
	sheet(Vector3.new(1500, 1, 1500), CFrame.new(mid + Vector3.new(0, 440, 0)), glow(palette.top))
	-- The sun, cut into tape tracks
	for i = 0, 15 do
		local y = 1 - (i + 0.5) / 8
		local thick = if y > 0 then 14.6 else 14.6 * (1 + y * 0.75)
		sheet(Vector3.new(230 * math.sqrt(1 - y * y), thick, 1), CFrame.new(mid + Vector3.new(0, 108 + y * 115, 620)), rgb(255, 214, 120):Lerp(palette.a, i / 15))
	end
	f.Parent = workspace
	skyFolder = f
end

-- The level rises out of the floor in front of the player.
local function assemble()
	local level = workspace:FindFirstChild("Level")
	if not level then
		return
	end
	local from = camera.CFrame.Position
	for _, p in level:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "Ground" and p.Size.Y > 0.1 and p.Size.Y < 30 then
			local home = p.CFrame
			local far = math.clamp((home.Position - from).Magnitude / 220, 0, 1)
			p.CFrame = home + Vector3.new(0, -p.Size.Y - 2 - home.Y, 0)
			TweenService:Create(p, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, far * 0.7), { CFrame = home }):Play()
		end
	end
end

local pickupParts: { [number]: BasePart } = {}
local events: { [string]: (...any) -> () } = {}
local openMenu: () -> ()

local robuxPrice: { [number]: string } = {}
local forSale: { [string]: Products.Item } = {}
for _, item in Products do
	if item.id ~= 0 then
		forSale[item.key] = item
		task.spawn(function()
			local kind = if item.pass then Enum.InfoType.GamePass else Enum.InfoType.Product
			local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, item.id, kind)
			if ok and info.PriceInRobux then
				robuxPrice[item.id] = info.PriceInRobux .. " ROBUX"
			end
		end)
	end
end

local function openShop()
	local items = {}
	for _, w in Weapons.list do
		if w.price then
			table.insert(items, { id = w.id, name = w.name, price = w.price })
		end
	end
	for _, p in Weapons.paints do
		table.insert(items, { id = p.id, name = p.name, price = p.price, color = p.color, paint = true })
	end
	for _, item in Products do
		if item.id ~= 0 then
			local owned = item.pass and player:GetAttribute("Director") == true
			table.insert(items, { id = item.key, name = item.name, price = 1, owned = owned, status = if owned then "OWNED" else robuxPrice[item.id] or "ROBUX" })
		end
	end
	mode = "menu"
	Hud.shop(profile, items, function(id)
		Sound.tick(1.8)
		local item = forSale[id]
		if item then
			if not item.pass then
				MarketplaceService:PromptProductPurchase(player, item.id)
			elseif not player:GetAttribute("Director") then
				MarketplaceService:PromptGamePassPurchase(player, item.id)
			end
			return
		end
		toServer:FireServer("Buy", id)
	end, function()
		openMenu()
	end)
	Hud.gui:SetAttribute("Shop", true)
end

local CONTROLS = [[
MOVE        WASD / left thumb
SPRINT      Shift / push the stick fully
DIVE        Space   slows time, press again to drop
DUCK        C       slides while sprinting
FIRE, AIM   Left and right mouse button
SLOW TIME   Q       uses the green bar
REWIND      V       four seconds back, your echo keeps fighting
TAKEDOWN    E       unaware or weak enemies
GRAB        G       knock out, or recruit into your crew
WALL RUN    dive along a wall, Space jumps off
PUNCH       F
RELOAD      R
WEAPONS     1 to 6 or mouse wheel

Tall grass hides you while ducking. A silenced gun keeps
the others calm. Break the line of sight and they lose you.]]

openMenu = function()
	mode = "menu"
	Hud.gui:SetAttribute("Shop", false)
	Hud.root.Visible = false
	local name = Levels[profile.level].name
	Hud.menu(profile, name, {
		play = function(level)
			Sound.tick(1)
			Hud.close()
			mode = "story"
			toServer:FireServer("Play", level)
		end,
		shop = openShop,
		controls = function()
			Hud.text("CONTROLS", CONTROLS, openMenu)
		end,
	})
end

function events.Profile(data)
	local before = profile.paint
	profile = data
	Hud.coins(profile.coins)
	if mode == "menu" then
		if Hud.gui:GetAttribute("Shop") then
			openShop()
		else
			openMenu()
		end
	elseif before ~= profile.paint then
		ViewModel.equip(weapon.id, paintColor())
	end
end

function events.Coins(total, plus, why)
	profile.coins = total
	Hud.coins(total, plus, why)
	Sound.tick(2.6)
end

function events.Level(info)
	mode = "story"
	levelIndex = info.index
	levelMap = Grid.parse(info.map)
	firing, aiming, focus = false, false, false
	dive, slide, roll, scene, mash, spool = nil, nil, nil, nil, nil, nil
	crouched = false
	clean = nil
	hostage = nil
	Hud.release()
	Hud.root.Visible = false
	View.clear()
	for _, s in shots do
		s.part:Destroy()
	end
	table.clear(shots)
	local palette = Palettes[Levels[levelIndex].palette]
	growGrass(levelMap :: Grid.Map, palette)
	paintSky(levelMap :: Grid.Map, palette)
	Hud.level(string.format("%02d / %02d  %s", info.index, info.count, string.upper(info.name)) .. (if info.stealth then "  /  STEALTH" else ""))
	local pages = table.clone(info.scene or {})
	table.insert(pages, info.line)
	if info.result then
		table.insert(pages, 1, info.result)
	end
	Hud.story(pages, string.upper(info.name), function()
		mode = "play"
		Hud.root.Visible = true
		assemble()
		toServer:FireServer("Ready")
		lesson = if info.index == 1 and not profile.tutorial then 1 else 0
		if info.stealth then
			Hud.hint("They don't know you're here. Keep it that way.", 5)
		end
	end)
	local newest: Weapons.Weapon? = nil
	for _, w in Weapons.list do
		if w.level == info.index and w.id ~= "pistol" then
			newest = w
		end
	end
	if newest then
		local w = newest
		equip(w)
		task.delay(0.5, function()
			while mode == "story" do
				task.wait(0.2)
			end
			Hud.hint("NEW WEAPON  /  " .. w.name, 5)
		end)
	end
end

function events.Spawned(look)
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if root then
		clean = CFrame.lookAt(root.Position + Vector3.new(0, 1.5, 0), Vector3.new(look.X, root.Position.Y + 1.5, look.Z))
		camera.CameraType = Enum.CameraType.Custom
		camera.CFrame = clean :: CFrame
	end
	if mode == "dead" then
		Hud.close()
		mode = "play"
	end
	dive, slide, roll, scene, mash = nil, nil, nil, nil, nil
	crouched, focus, slowSent = false, false, false
	if not ammo[weapon.id] then
		equip(weapon)
	end
	for _, w in Weapons.list do
		ammo[w.id] = w.mag
	end
	reloadUntil = 0
	showAmmo()
end

function events.Died(quote)
	mode = "dead"
	deathAt = os.clock()
	hostage = nil
	Hud.release()
	mash, scene, dive, roll, slide = nil, nil, nil, nil, nil
	firing, aiming, focus = false, false, false
	Sound.thud(2)
	task.delay(1, function()
		if mode == "dead" then
			Hud.died(quote)
		end
	end)
end

function events.Objective(text)
	Hud.goal(text)
end
function events.Exit()
	Sound.tick(0.8)
end
function events.Checkpoint()
	if mode == "play" then
		Hud.hint("CHECKPOINT", 2)
		Sound.tick(1.4)
	end
end
function events.EnemyDown(id, how)
	View.down(id, how)
end
function events.Hit(head, dead)
	Hud.hit(head, dead)
	Sound.tick(if head then 3.4 else 2.9)
end
function events.Bark(id, kind)
	View.bark(id, kind)
end
function events.EnemySwing(id)
	local body = View.bodies[id]
	if body then
		body.swing = 1
		Sound.thud(0.8, body.parts.Torso)
	end
end
function events.EnemyShot(id, from: Vector3, directions, speed)
	local body = View.bodies[id]
	Sound.shot(if body and body.info.pellets > 1 then 1.2 elseif body and body.info.burst > 1 then 2.4 else 1.8, false, if body then body.parts.Torso else nil)
	for _, d in directions do
		local p = neon(Vector3.new(0.18, 0.18, 1.8), CFrame.lookAt(from, from + d), rgb(255, 150, 70))
		table.insert(shots, { part = p, at = from + d * 2.5, dir = d, speed = speed, life = 2 })
	end
end
function events.PlayerShot(who, id)
	if who ~= player and who.Character and who.Character.PrimaryPart then
		local w = Weapons.byId[id]
		Sound.shot(w.pitch, w.silent, who.Character.PrimaryPart)
	end
end
function events.Hurt(amount, x, z)
	Hud.hurt(amount)
	shake = math.max(shake, 0.25 + amount / 50)
	Sound.thud(0.7)
	local side = (Vector3.new(x, 0, z) - camera.CFrame.Position):Dot(camera.CFrame.RightVector)
	recoil += Vector2.new(math.sign(side) * -1, 0.6)
end
function events.Takedown(who, id, variant, length, silent)
	local character = who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local body = View.bodies[id]
	if not root or not body then
		return
	end
	local from = Vector3.new(root.Position.X, 0, root.Position.Z)
	local to = body.pos
	local cf = if (to - from).Magnitude > 0.1 then CFrame.lookAt(from, Vector3.new(to.X, 0, to.Z)) else CFrame.new(from) * root.CFrame.Rotation
	View.scene(id, variant, length, silent, cf)
	if who == player then
		did.takedown = true
		firing, aiming, slide = false, false, nil
		local hits = if variant == 1 then { 0.2, 0.85 } elseif variant == 2 then { 0.12, 0.62 } elseif variant == 3 then { 0.16, 0.42, 0.74 } else { 0.25, 0.7 }
		scene = { start = os.clock(), length = length, variant = variant, cf = cf, hits = hits }
		if clean then
			clean = CFrame.lookAt(clean.Position, clean.Position + cf.LookVector)
		end
	end
end
function events.Hostage(id, seconds)
	firing, aiming, slide = false, false, nil
	hostage = { id = id, untilTime = os.clock() + seconds }
	View.bark(id, "plead")
	Sound.thud(1.2)
end
function events.Recruited(id, who)
	View.bark(id, "join")
	if who == player then
		Hud.hint("He's with you now.", 2.5)
	end
end
function events.Grab(_, need, seconds)
	firing, aiming, dive, slide, roll = false, false, nil, nil, nil
	Sound.thud(2)
	shake = 1.2
	mash = Hud.grab(need, seconds, if touch then "TAP!" else "MASH E", function()
		toServer:FireServer("Mash")
		shake = math.max(shake, 0.3)
		Sound.whoosh(1.8)
	end)
end
function events.GrabEnd(won)
	mash = nil
	Hud.release()
	Sound.thud(2)
	shake = 1.3
	Hud.hint(if won then "He's stunned. Hit him!" else "", 2.5)
end
function events.Choice(_, line)
	if mode ~= "play" and mode ~= "dead" then
		return
	end
	firing, aiming, focus = false, false, false
	if mode == "play" then
		Hud.choice(line, function(mercy)
			Hud.close()
			toServer:FireServer("Choose", mercy)
		end)
	end
end
function events.Chosen(_, line)
	if mode == "play" then
		Hud.close()
		Hud.hint(line, 7)
	end
end
function events.Pickups(list)
	for _, p in pickupParts do
		p:Destroy()
	end
	table.clear(pickupParts)
	for _, item in list do
		if not item.taken then
			local color = if item.kind == "m" then Hud.RED elseif item.kind == "p" then Hud.MINT else rgb(255, 200, 80)
			local p = neon(Vector3.new(1.6, 1, 0.4), CFrame.new(item.x, 2, item.z), color)
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = color, 12, 2
			light.Parent = p
			TweenService:Create(p, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { CFrame = CFrame.new(item.x, 2.7, item.z) * CFrame.Angles(0, math.pi, 0) }):Play()
			pickupParts[item.id] = p
		end
	end
end
function events.Taken(id, kind, who)
	local p = pickupParts[id]
	if p then
		p:Destroy()
		pickupParts[id] = nil
	end
	if who == player then
		Sound.tick(1.2)
		Hud.hint(if kind == "m" then "PATCHED UP" elseif kind == "p" then "SHIELD" else "RAPID FIRE", 2)
		if kind == "f" then
			player:SetAttribute("Rapid", os.clock() + 12)
		end
	end
end
local ECHO = rgb(150, 220, 255)
function events.Rewind(who, path, length, sample)
	Sound.whoosh(0.4)
	local tint = if who:GetAttribute("Director") then rgb(255, 200, 80) else ECHO
	if who == player then
		did.rewind = true
		dive, slide, roll, scene = nil, nil, nil, nil
		firing, focus = false, false
		spool = { start = os.clock(), length = length, path = path }
		Hud.spool(length)
		Sound.tick(0.5)
	end
	task.delay(length, function()
		-- The echo walks the erased take once more.
		local ghost = {}
		for i, size in { Vector3.new(2, 2, 1), Vector3.new(1.2, 1.2, 1.2), Vector3.new(1.8, 2, 0.9), Vector3.new(0.3, 0.4, 1.8) } do
			local p = neon(size, CFrame.new(path[1]), tint)
			p.Transparency = 0.45
			ghost[i] = p
		end
		local offsets = { CFrame.new(0, 0, 0), CFrame.new(0, 1.7, 0), CFrame.new(0, -2, 0), CFrame.new(0.9, 0.5, -1.4) }
		local start = os.clock()
		local facing = CFrame.new()
		while true do
			local at = (os.clock() - start) / sample + 1
			local i = math.floor(at)
			if i >= #path then
				break
			end
			local step = path[i + 1] - path[i]
			if (step * Vector3.new(1, 0, 1)).Magnitude > 0.1 then
				facing = CFrame.lookAt(Vector3.zero, step * Vector3.new(1, 0, 1))
			end
			local base = CFrame.new(path[i]:Lerp(path[i + 1], at - i) + Vector3.new(math.random() * 0.12, 0, 0)) * facing
			for n, p in ghost do
				p.CFrame = base * offsets[n]
				p.Transparency = 0.35 + math.random() * 0.3
			end
			RunService.RenderStepped:Wait()
		end
		for _, p in ghost do
			sparks(p.Position, Vector3.yAxis, tint, 5)
			p:Destroy()
		end
	end)
end
function events.EchoShot(from: Vector3, to: Vector3, id)
	local start = from + Vector3.new(0, 0.6, 0)
	local length = (to - start).Magnitude
	local beam = neon(Vector3.new(0.09, 0.09, length), CFrame.lookAt(start, to) * CFrame.new(0, 0, -length / 2), ECHO)
	TweenService:Create(beam, TweenInfo.new(0.15), { Transparency = 1 }):Play()
	Debris:AddItem(beam, 0.2)
	sparks(to, (start - to).Unit, ECHO, 3)
	Sound.whoosh(3)
	local body = View.bodies[id]
	if body then
		body.flash = 1
	end
end
function events.Ending(pages, result)
	mode = "story"
	Hud.release()
	Hud.root.Visible = false
	table.insert(pages, 1, result)
	Hud.story(pages, "THE KITCHEN", openMenu)
end

toClient.OnClientEvent:Connect(function(name, ...)
	local handler = events[name]
	if handler then
		handler(...)
	end
end)
snapshots.OnClientEvent:Connect(function(index, data)
	if index == levelIndex or mode == "menu" then
		View.read(data)
	end
end)

Sound.startMusic()
paintSky(Grid.parse(Levels[1].map), Palettes[Levels[1].palette])
ViewModel.equip("pistol", paintColor())
ammo.pistol = weapon.mag
if player:GetAttribute("Loaded") and mode == "menu" then
	openMenu()
end
