--!strict
-- Draws enemies from server snapshots.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Enemies = require(ReplicatedStorage.Shared.Enemies)
local Story = require(ReplicatedStorage.Shared.Story)
local Sound = require(script.Parent.Sound)

local View = {}
local rgb = Color3.fromRGB

export type Body = {
	id: number, info: Enemies.Kind, parts: { [string]: BasePart }, offsets: { [string]: CFrame }, folder: Model,
	pos: Vector3, target: Vector3, yaw: number, targetYaw: number, state: number, windup: boolean, aware: number, hp: number,
	walk: number, speed: number, flash: number, swing: number,
	rim: Highlight, mark: TextLabel, bar: Frame, gui: BillboardGui, bubble: TextLabel, bubbleUntil: number, cone: SpotLight,
	scene: { start: number, length: number, variant: number, silent: boolean, cf: CFrame }?,
}

local bodies: { [number]: Body } = {}
local byPart: { [Instance]: { body: Body, head: boolean } } = {}
View.bodies = bodies
View.byPart = byPart

local folder = Instance.new("Folder")
folder.Name = "Enemies"
folder.Parent = workspace
View.folder = folder

local function build(id: number, kind: number, pos: Vector3, yaw: number): Body
	local info = Enemies.kinds[kind]
	local k = info.scale
	local model = Instance.new("Model")
	model.Name = "Enemy" .. id
	local parts: { [string]: BasePart } = {}
	local offsets: { [string]: CFrame } = {}
	local function add(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, query: boolean?)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = query == true
		p.Size = size * k
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Parent = model
		parts[name] = p
		offsets[name] = offset
	end
	local skins = { rgb(224, 172, 132), rgb(198, 142, 102), rgb(150, 102, 72), rgb(238, 194, 160) }
	local skin = skins[id % 4 + 1]
	local dark = info.body:Lerp(Color3.new(), 0.3)
	add("Torso", Vector3.new(2, 2, 1.1), CFrame.new(0, 3, 0), info.body, Enum.Material.SmoothPlastic, true)
	add("Head", Vector3.new(1.15, 1.2, 1.15), CFrame.new(0, 4.6, 0), skin, nil, true)
	add("ArmL", Vector3.new(0.8, 2, 0.9), CFrame.new(-1.4, 3, 0), info.body, Enum.Material.SmoothPlastic, true)
	add("ArmR", Vector3.new(0.8, 2, 0.9), CFrame.new(1.4, 3, 0), info.body, Enum.Material.SmoothPlastic, true)
	add("LegL", Vector3.new(0.95, 2, 1), CFrame.new(-0.5, 1, 0), dark, Enum.Material.SmoothPlastic, true)
	add("LegR", Vector3.new(0.95, 2, 1), CFrame.new(0.5, 1, 0), dark, Enum.Material.SmoothPlastic, true)
	add("Stripe", Vector3.new(2.06, 0.18, 1.16), CFrame.new(0, 3.35, 0), info.accent, Enum.Material.Neon)
	add("Eyes", Vector3.new(0.8, 0.16, 0.06), CFrame.new(0, 4.68, -0.6), rgb(20, 20, 24), Enum.Material.Neon)
	if info.armor then
		add("Plate", Vector3.new(2.2, 1.5, 1.5), CFrame.new(0, 3.2, 0), rgb(24, 26, 32), Enum.Material.Metal)
		add("Helmet", Vector3.new(1.35, 0.7, 1.4), CFrame.new(0, 5.05, 0.03), if info.boss then info.accent else rgb(24, 26, 32), Enum.Material.Metal)
	elseif info.pellets == 0 then
		add("Band", Vector3.new(1.22, 0.24, 1.22), CFrame.new(0, 4.95, 0), info.accent, Enum.Material.SmoothPlastic)
	else
		add("Cap", Vector3.new(1.25, 0.35, 1.5), CFrame.new(0, 5.2, -0.15), dark, Enum.Material.SmoothPlastic)
	end
	if info.pellets > 0 then
		local long = if info.pellets > 1 then 3 elseif info.burst > 1 then 2.4 else 1.2
		add("Gun", Vector3.new(0.28, 0.42, long), CFrame.new(1, 3.5, -1.4 - long / 4), rgb(18, 20, 24), Enum.Material.Metal)
	end
	model.PrimaryPart = parts.Torso :: Part
	local rim = Instance.new("Highlight")
	rim.DepthMode = Enum.HighlightDepthMode.Occluded
	rim.FillTransparency = 1
	rim.OutlineColor = info.accent
	rim.OutlineTransparency = 0.15
	rim.Parent = model
	model.Parent = folder

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(7, 2.6)
	gui.StudsOffset = Vector3.new(0, 2.6 * k, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 130
	gui.Adornee = parts.Head
	gui.Parent = model
	local mark = Instance.new("TextLabel")
	mark.Size = UDim2.fromScale(1, 0.6)
	mark.Position = UDim2.fromScale(0, 0.4)
	mark.BackgroundTransparency = 1
	mark.Font = Enum.Font.Oswald
	mark.TextScaled = true
	mark.Text = ""
	mark.TextStrokeTransparency = 0.4
	mark.Parent = gui
	local bar = Instance.new("Frame")
	bar.BorderSizePixel = 0
	bar.Size = UDim2.fromScale(0, 0.06)
	bar.Position = UDim2.fromScale(0.5, 0.98)
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Parent = gui
	local talk = Instance.new("BillboardGui")
	talk.Size = UDim2.fromOffset(260, 40)
	talk.StudsOffset = Vector3.new(0, 3.9 * k, 0)
	talk.AlwaysOnTop = true
	talk.MaxDistance = 90
	talk.Adornee = parts.Head
	talk.Parent = model
	local bubble = Instance.new("TextLabel")
	bubble.Size = UDim2.fromScale(1, 1)
	bubble.BackgroundTransparency = 1
	bubble.Font = Enum.Font.RobotoMono
	bubble.TextSize = 16
	bubble.TextWrapped = true
	bubble.TextColor3 = rgb(255, 245, 227)
	bubble.TextStrokeTransparency = 0.2
	bubble.Text = ""
	bubble.Parent = talk
	local cone = Instance.new("SpotLight")
	cone.Face = Enum.NormalId.Front
	cone.Angle = 75
	cone.Range = 38
	cone.Brightness = 2.2
	cone.Shadows = false
	cone.Parent = parts.Head

	local body: Body = {
		id = id, info = info, parts = parts, offsets = offsets, folder = model, pos = pos, target = pos, yaw = yaw, targetYaw = yaw,
		state = 0, windup = false, aware = 0, hp = 1, walk = 0, speed = 0, flash = 0, swing = 0,
		rim = rim, mark = mark, bar = bar, gui = gui, bubble = bubble, bubbleUntil = 0, cone = cone, scene = nil,
	}
	for name, p in parts do
		if p.CanQuery then
			byPart[p] = { body = body, head = name == "Head" }
		end
	end
	bodies[id] = body
	return body
end

local function forget(body: Body)
	for _, p in body.parts do
		byPart[p] = nil
	end
	bodies[body.id] = nil
end

function View.clear()
	for _, body in table.clone(bodies) do
		forget(body)
		body.folder:Destroy()
	end
end

function View.read(b: buffer)
	local seen: { [number]: boolean } = {}
	for i = 0, buffer.readu8(b, 0) - 1 do
		local o = 1 + i * 10
		local id = buffer.readu8(b, o)
		local pos = Vector3.new(buffer.readi16(b, o + 2) / 20, 0, buffer.readi16(b, o + 4) / 20)
		local yaw = buffer.readu8(b, o + 6) / 256 * math.pi * 2
		local body = bodies[id] or build(id, buffer.readu8(b, o + 1), pos, yaw)
		local state = buffer.readu8(b, o + 7)
		body.target, body.targetYaw = pos, yaw
		body.state, body.windup = state % 16, state >= 16
		body.aware = buffer.readu8(b, o + 8) / 255
		body.hp = buffer.readu8(b, o + 9) / 255
		seen[id] = true
	end
	for id, body in table.clone(bodies) do
		if not seen[id] and not body.scene then
			forget(body)
			body.folder:Destroy()
		end
	end
end

-- Enemies break up into tape static instead of leaving a body behind.
function View.down(id: number, how: string)
	local body = bodies[id]
	if not body then
		return
	end
	forget(body)
	body.gui:Destroy()
	body.cone:Destroy()
	if how == "spared" or how == "knocked" or how == "arrested" then
		for _, p in body.parts do
			TweenService:Create(p, TweenInfo.new(1.6), { Transparency = 1 }):Play()
		end
		Debris:AddItem(body.folder, 1.7)
		return
	end
	Sound.voice(id, nil)
	for name, p in body.parts do
		local bright = math.random() < 0.5
		p.Material = Enum.Material.Neon
		p.Color = if bright then rgb(235, 250, 255) else body.info.accent
		local out = Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5) * (if how == "head" and name == "Head" then 9 else 4)
		TweenService:Create(p, TweenInfo.new(0.55 + math.random() * 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = p.CFrame * CFrame.Angles(math.random() * 3, math.random() * 3, 0) + out,
			Size = Vector3.new(p.Size.X * 1.5, 0.05, 0.05),
			Transparency = 1,
		}):Play()
	end
	for _ = 1, 14 do
		local s = Instance.new("Part")
		s.Anchored, s.CanCollide, s.CanQuery, s.CanTouch = true, false, false, false
		s.Material = Enum.Material.Neon
		s.Color = if math.random() < 0.5 then rgb(245, 250, 255) else body.info.accent
		s.Size = Vector3.new(0.6 + math.random() * 1.6, 0.09, 0.09)
		s.CFrame = CFrame.new(body.pos + Vector3.new(math.random() * 2 - 1, math.random() * 5, math.random() * 2 - 1))
		s.Parent = body.folder
		TweenService:Create(s, TweenInfo.new(0.4 + math.random() * 0.6), { CFrame = s.CFrame + Vector3.new(math.random() * 8 - 4, math.random() * 5, math.random() * 8 - 4), Transparency = 1 }):Play()
	end
	Debris:AddItem(body.folder, 1.2)
end

function View.bark(id: number, kind: string)
	local body = bodies[id]
	local lines = (Story.barks :: any)[kind]
	if body and lines then
		body.bubble.Text = lines[math.random(#lines)]
		body.bubbleUntil = os.clock() + 2.6
		Sound.voice(id, body.parts.Head)
	end
end

function View.scene(id: number, variant: number, length: number, silent: boolean, cf: CFrame)
	local body = bodies[id]
	if body then
		body.scene = { start = os.clock(), length = length, variant = variant, silent = silent, cf = cf }
	end
end

local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

local function smooth(t: number, from: number, to: number): number
	local x = math.clamp((t - from) / (to - from), 0, 1)
	return x * x * (3 - 2 * x)
end

function View.update(dt: number)
	table.clear(moveParts)
	table.clear(moveFrames)
	local now = os.clock()
	local blend = 1 - math.exp(-13 * dt)
	for _, body in bodies do
		local before = body.pos
		body.pos = body.pos:Lerp(body.target, blend)
		body.yaw += ((body.targetYaw - body.yaw + math.pi) % (math.pi * 2) - math.pi) * blend
		body.speed += ((body.pos - before).Magnitude / math.max(dt, 0.001) - body.speed) * blend
		body.walk += body.speed * dt * 0.62
		body.flash = math.max(0, body.flash - dt * 6)
		body.swing = math.max(0, body.swing - dt * 3)
		local k = body.info.scale
		local base = CFrame.new(body.pos) * CFrame.Angles(0, body.yaw, 0)
		local swing = math.sin(body.walk) * math.clamp(body.speed / 9, 0, 1) * 0.75
		local bob = math.abs(math.cos(body.walk)) * math.clamp(body.speed / 14, 0, 0.18)
		local lean = if body.speed > 12 then -0.18 else 0
		local arm = if body.info.pellets > 0 then 1.35 else (if body.state == 2 then 0.9 else 0.1)
		if body.windup then
			arm = if body.info.pellets > 0 then 1.6 else 2.6
		end
		arm -= body.swing * 1.6
		local crouch = 0
		local scene = body.scene
		if scene then
			local t = (now - scene.start) / scene.length
			base = scene.cf * CFrame.new(0, 0, -3.1) * CFrame.Angles(0, if scene.silent then 0 else math.pi, 0)
			swing, arm, lean, bob = 0, 0.4, 0, 0
			local v = scene.variant
			if v == 1 then -- choke hold
				lean = 0.35 * smooth(t, 0, 0.25)
				arm = 2.2 + math.sin(now * 26) * 0.25 * (1 - t)
				crouch = 1.6 * smooth(t, 0.65, 1)
			elseif v == 2 then -- slam
				base = base * CFrame.new(0, 1.7 * smooth(t, 0.1, 0.4) - 1.7 * smooth(t, 0.5, 0.62), 0) * CFrame.Angles(1.45 * smooth(t, 0.42, 0.62), 0, 0)
				arm = 1.8
			elseif v == 3 then -- combination
				lean = 0.3 * (smooth(t, 0.12, 0.2) - smooth(t, 0.25, 0.35)) + 0.35 * (smooth(t, 0.38, 0.45) - smooth(t, 0.5, 0.6)) + 1.2 * smooth(t, 0.72, 0.95)
			else -- knee and elbow
				lean = -0.6 * smooth(t, 0.15, 0.3) + 1.7 * smooth(t, 0.55, 0.8)
				crouch = 0.8 * smooth(t, 0.2, 0.4)
			end
			if t > 1.6 then
				body.scene = nil
			end
		elseif body.state == 5 then
			crouch, arm, swing = 1.7, 0.2, 0
		elseif body.state == 4 then
			crouch, lean = 0.6, -0.35 + math.sin(now * 5) * 0.1
		end
		local upper = base * CFrame.new(0, (2 - crouch + bob) * k, 0) * CFrame.Angles(lean, 0, 0)
		for name, p in body.parts do
			local o = body.offsets[name]
			local cf: CFrame
			if name == "LegL" or name == "LegR" then
				local s = if name == "LegL" then swing else -swing
				cf = base * CFrame.new(o.X * k, (2 - crouch + bob) * k, 0) * CFrame.Angles(s + crouch * 0.8, 0, 0) * CFrame.new(0, -k, 0)
			elseif name == "ArmL" or name == "ArmR" then
				local s = if name == "ArmL" then -swing * 0.5 else swing * 0.5
				cf = upper * CFrame.new(o.X * k, 1.9 * k, 0) * CFrame.Angles(arm + s, 0, if name == "ArmL" and body.info.pellets > 0 then 0.45 else 0) * CFrame.new(0, -0.9 * k, 0)
			else
				cf = upper * CFrame.new(o.X * k, (o.Y - 2) * k, o.Z * k)
			end
			table.insert(moveParts, p)
			table.insert(moveFrames, cf)
		end
		local torso = body.parts.Torso
		torso.Color = body.info.body:Lerp(Color3.new(1, 1, 1), body.flash)
		body.parts.Eyes.Color = if body.windup then rgb(255, 60, 30) elseif body.state == 2 then rgb(255, 190, 80) else rgb(20, 20, 24)

		if body.state == 6 then
			body.rim.OutlineColor = rgb(119, 247, 226)
			body.parts.Stripe.Color = rgb(119, 247, 226)
		end
		if body.state >= 3 then
			body.mark.Text = ""
			body.cone.Enabled = false
		elseif body.state == 2 then
			body.mark.Text = if body.aware >= 1 and body.gui.Enabled and body.bubbleUntil > now then "!" else ""
			body.mark.TextColor3 = rgb(255, 73, 46)
			body.cone.Color = rgb(255, 73, 46)
		else
			body.mark.Text = if body.aware > 0.03 then "?" else ""
			body.mark.TextColor3 = rgb(255, 225, 120):Lerp(rgb(255, 73, 46), body.aware)
			body.cone.Color = rgb(255, 246, 214):Lerp(rgb(255, 150, 40), body.aware)
		end
		local alerting = body.state < 2 and body.aware > 0.03
		body.bar.Size = UDim2.fromScale(if alerting then body.aware * 0.5 elseif body.hp < 0.995 and not body.info.boss then body.hp * 0.4 else 0, 0.06)
		body.bar.BackgroundColor3 = if alerting then body.mark.TextColor3 else rgb(255, 73, 46)
		if body.bubbleUntil < now and body.bubble.Text ~= "" then
			body.bubble.Text = ""
		end
	end
	workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

return View
