--!strict
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Hud = {}
local rgb = Color3.fromRGB
local RED, IVORY, MINT, INK = rgb(255, 73, 46), rgb(255, 245, 227), rgb(119, 247, 226), rgb(7, 12, 18)
Hud.RED, Hud.IVORY, Hud.MINT, Hud.INK = RED, IVORY, MINT, INK
local TITLE, MONO = Enum.Font.Oswald, Enum.Font.RobotoMono

local gui = Instance.new("ScreenGui")
gui.Name = "Killtape"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
Hud.gui = gui

function Hud.make(class: string, parent: Instance, properties: { [string]: any }): any
	local o = Instance.new(class)
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
		o.BackgroundTransparency = 1
	end
	if o:IsA("TextLabel") or o:IsA("TextButton") then
		o.TextColor3 = IVORY
		o.Font = TITLE
		o.Text = ""
	end
	for key, value in properties do
		(o :: any)[key] = value
	end
	o.Parent = parent
	return o
end
local make = Hud.make

local function fitted(label: Instance, largest: number)
	make("UITextSizeConstraint", label, { MaxTextSize = largest })
end

-- In-game display
local hud = make("Frame", gui, { Size = UDim2.fromScale(1, 1), Visible = false })
Hud.root = hud
local health = make("TextLabel", hud, { Position = UDim2.new(0, 28, 1, -70), Size = UDim2.fromOffset(150, 40), TextSize = 38, TextXAlignment = Enum.TextXAlignment.Left })
local healthBack = make("Frame", hud, { Position = UDim2.new(0, 28, 1, -28), Size = UDim2.fromOffset(170, 6), BackgroundTransparency = 0.6, BackgroundColor3 = INK })
local healthBar = make("Frame", healthBack, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = RED })
local shieldBar = make("Frame", healthBack, { Position = UDim2.fromOffset(0, -5), Size = UDim2.fromOffset(0, 3), BackgroundTransparency = 0, BackgroundColor3 = MINT })
local meterBack = make("Frame", hud, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -26), Size = UDim2.fromOffset(180, 5), BackgroundTransparency = 0.6, BackgroundColor3 = INK })
local meterBar = make("Frame", meterBack, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = MINT })
local tapeLabel = make("TextLabel", hud, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -46), Size = UDim2.fromOffset(300, 20), TextSize = 15, Font = MONO, TextStrokeTransparency = 0.6 })
local tapeBack = make("Frame", hud, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -36), Size = UDim2.fromOffset(180, 5), BackgroundTransparency = 0.6, BackgroundColor3 = INK })
local tapeBar = make("Frame", tapeBack, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = RED })
local ammo = make("TextLabel", hud, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 1, -44), Size = UDim2.fromOffset(180, 42), TextSize = 40, TextXAlignment = Enum.TextXAlignment.Right })
local weaponName = make("TextLabel", hud, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 1, -24), Size = UDim2.fromOffset(220, 18), TextSize = 14, Font = MONO, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = MINT })
local place = make("TextLabel", hud, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(420, 18), TextSize = 14, Font = MONO, TextColor3 = MINT, TextStrokeTransparency = 0.7 })
local goal = make("TextLabel", hud, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 30), Size = UDim2.fromOffset(420, 26), TextSize = 21, TextStrokeTransparency = 0.7 })
local coins = make("TextLabel", hud, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 58), Size = UDim2.fromOffset(200, 26), TextSize = 22, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = rgb(255, 210, 110), TextStrokeTransparency = 0.7 })
local gain = make("TextLabel", hud, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 84), Size = UDim2.fromOffset(260, 18), TextSize = 14, Font = MONO, TextXAlignment = Enum.TextXAlignment.Right, TextTransparency = 1 })
local hint = make("TextLabel", hud, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -104), Size = UDim2.new(0.7, 0, 0, 52), TextSize = 22, TextWrapped = true, TextStrokeTransparency = 0.4 })
local prompt = make("TextLabel", hud, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromOffset(420, 28), TextSize = 22, TextColor3 = MINT, TextStrokeTransparency = 0.4 })
local hidden = make("TextLabel", hud, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -74), Size = UDim2.fromOffset(200, 18), TextSize = 14, Font = MONO, Text = "HIDDEN", TextColor3 = MINT, Visible = false })
local bossName = make("TextLabel", hud, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 62), Size = UDim2.new(0.5, 0, 0, 24), TextSize = 20, Visible = false, TextStrokeTransparency = 0.5 })
local bossBack = make("Frame", hud, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90), Size = UDim2.new(0.4, 0, 0, 8), BackgroundTransparency = 0.4, BackgroundColor3 = INK, Visible = false })
local bossBar = make("Frame", bossBack, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = RED })

-- Crosshair, hitmarker
local cross = make("Frame", hud, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(2, 2) })
local arms = {}
for i, d in { Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) } do
	arms[i] = { frame = make("Frame", cross, { AnchorPoint = Vector2.new(0.5, 0.5), Size = if d.X == 0 then UDim2.fromOffset(2, 9) else UDim2.fromOffset(9, 2), BackgroundTransparency = 0, BackgroundColor3 = IVORY }), d = d }
end
local marker = make("Frame", hud, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 34), Visible = false })
for _, r in { 45, -45 } do
	for _, s in { -1, 1 } do
		local a = math.rad(r)
		make("Frame", marker, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(a) * 13 * s, 0.5, -math.cos(a) * 13 * s), Size = UDim2.fromOffset(3, 11), Rotation = r, BackgroundTransparency = 0 })
	end
end
local scope = make("Frame", hud, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9), SizeConstraint = Enum.SizeConstraint.RelativeYY, Visible = false })
make("UICorner", scope, { CornerRadius = UDim.new(1, 0) })
make("UIStroke", scope, { Thickness = 900, Color = Color3.new() })
make("Frame", scope, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0.2, BackgroundColor3 = Color3.new() })
make("Frame", scope, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 1, 1, 0), BackgroundTransparency = 0.2, BackgroundColor3 = Color3.new() })

-- Damage edges and slow-motion bars
local edges = {}
for i, e in { { 0, 0, 0.22, 1, 0 }, { 0.78, 0, 0.22, 1, 180 }, { 0, 0, 1, 0.22, 90 }, { 0, 0.78, 1, 0.22, 270 } } do
	local f = make("Frame", gui, { Position = UDim2.fromScale(e[1], e[2]), Size = UDim2.fromScale(e[3], e[4]), BackgroundColor3 = RED })
	make("UIGradient", f, { Rotation = e[5], Transparency = NumberSequence.new(0, 1) })
	edges[i] = f
end
local barTop = make("Frame", gui, { Size = UDim2.fromScale(1, 0), BackgroundTransparency = 0, BackgroundColor3 = Color3.new() })
local barLow = make("Frame", gui, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundTransparency = 0, BackgroundColor3 = Color3.new() })

local hurtLevel, markFor, hintUntil = 0, 0, 0

function Hud.stats(hp: number, shield: number, meter: number)
	health.Text = "+ " .. math.ceil(hp)
	healthBar.Size = UDim2.fromScale(hp / 100, 1)
	shieldBar.Size = UDim2.new(shield / 75, 0, 0, 3)
	meterBar.Size = UDim2.fromScale(meter, 1)
end
function Hud.tape(share: number, key: string)
	tapeBar.Size = UDim2.fromScale(share, 1)
	tapeLabel.Text = if share >= 1 then "◀◀ REWIND READY" .. key else ""
end
-- Tracking lines and an inverted transport symbol while the tape spools back.
function Hud.spool(seconds: number)
	local f = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.8, BackgroundColor3 = rgb(120, 150, 255), ZIndex = 35 })
	make("TextLabel", f, { Text = "◀◀ REWIND", Position = UDim2.fromScale(0.06, 0.16), Size = UDim2.fromScale(0.5, 0.1), TextScaled = true, Font = MONO, TextXAlignment = Enum.TextXAlignment.Left })
	local lines = {}
	for i = 1, 9 do
		lines[i] = make("Frame", f, { BackgroundTransparency = 0.45, BackgroundColor3 = if i % 3 == 0 then RED else IVORY })
	end
	task.spawn(function()
		local stop = os.clock() + seconds
		while os.clock() < stop do
			for i, line in lines do
				line.Position = UDim2.fromScale(math.random() * 0.4 - 0.2, (i / 9 + os.clock() * 1.7 + math.random() * 0.03) % 1)
				line.Size = UDim2.new(0.6 + math.random() * 0.6, 0, 0, math.random(1, 9))
			end
			task.wait()
		end
		f:Destroy()
	end)
end
function Hud.weapon(name: string, count: string)
	weaponName.Text, ammo.Text = name, count
end
function Hud.level(text: string)
	place.Text = text
end
function Hud.goal(text: string)
	goal.Text = text
end
function Hud.coins(total: number, plus: number?, why: string?)
	coins.Text = "◉ " .. total
	if plus and why then
		local names = { head = "HEADSHOT", silent = "SILENT TAKEDOWN", finisher = "FINISHER", shot = "DOWN", spared = "SPARED", knocked = "KNOCKED OUT", arrested = "TURNED IN", boss = "BOSS" }
		gain.Text = "+" .. plus .. "  " .. (names[why] or "")
		gain.TextTransparency = 0
		TweenService:Create(gain, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1 }):Play()
	end
end
function Hud.hint(text: string, seconds: number?)
	hint.Text = text
	hintUntil = os.clock() + (seconds or 4)
end
function Hud.prompt(text: string)
	prompt.Text = text
end
function Hud.hidden(on: boolean)
	hidden.Visible = on
end
function Hud.boss(name: string?, share: number)
	bossName.Visible, bossBack.Visible = name ~= nil, name ~= nil
	bossName.Text = name or ""
	bossBar.Size = UDim2.fromScale(share, 1)
end
function Hud.hit(head: boolean, dead: boolean)
	markFor = if dead then 0.3 else 0.14
	marker.Visible = true
	marker.Size = if dead then UDim2.fromOffset(46, 46) else UDim2.fromOffset(34, 34)
	for _, f in marker:GetChildren() do
		(f :: Frame).BackgroundColor3 = if dead then RED elseif head then rgb(255, 210, 90) else IVORY
	end
end
function Hud.hurt(amount: number)
	hurtLevel = math.min(1, hurtLevel + 0.35 + amount / 60)
end
function Hud.frame(dt: number, spread: number, aiming: boolean, scoped: boolean, slow: boolean, hp: number)
	hurtLevel = math.max(0, hurtLevel - dt * 1.6)
	local shown = math.max(hurtLevel, if hp > 0 and hp < 35 then 0.35 + math.sin(os.clock() * 6) * 0.12 else 0)
	for _, f in edges do
		f.BackgroundTransparency = 1 - shown * 0.75
	end
	markFor -= dt
	marker.Visible = markFor > 0
	cross.Visible = not aiming
	for _, a in arms do
		local gap = 8 + spread * 5
		a.frame.Position = UDim2.fromOffset(a.d.X * gap, a.d.Y * gap)
	end
	scope.Visible = scoped
	local bar = barTop.Size.Y.Scale + ((if slow then 0.075 else 0) - barTop.Size.Y.Scale) * (1 - math.exp(-10 * dt))
	barTop.Size, barLow.Size = UDim2.fromScale(1, bar), UDim2.fromScale(1, bar)
	hint.Visible = os.clock() < hintUntil
end

-- Full-screen pages
local page: Frame? = nil
function Hud.close()
	if page then
		page:Destroy()
		page = nil
	end
end
local function open(transparency: number): Frame
	Hud.close()
	local f = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = transparency, BackgroundColor3 = rgb(4, 8, 13), ZIndex = 50, Active = true })
	page = f
	return f
end
function Hud.button(parent: Instance, text: string, properties: { [string]: any }, action: () -> ()): TextButton
	local b = make("TextButton", parent, { Text = text, TextSize = 26, BackgroundTransparency = 0, BackgroundColor3 = rgb(22, 33, 43), Modal = true, AutoButtonColor = true, Size = UDim2.fromOffset(250, 50) })
	for key, value in properties do
		b[key] = value
	end
	b.Activated:Connect(action)
	return b
end
local button = Hud.button

export type Profile = { coins: number, level: number, owned: { [string]: boolean }, paint: string, tutorial: boolean }

function Hud.menu(profile: Profile, levelName: string, actions: { play: (number) -> (), shop: () -> (), controls: () -> () })
	local f = open(0.25)
	make("UIPadding", f, { PaddingLeft = UDim.new(0.06, 0), PaddingTop = UDim.new(0.09, 0) })
	make("TextLabel", f, { Text = "▶ PLAY   SIDE A   HAMBURG 1987", Size = UDim2.fromScale(1, 0.05), TextScaled = true, Font = MONO, TextColor3 = MINT, TextXAlignment = Enum.TextXAlignment.Left })
	local title = make("TextLabel", f, { Text = "REWIND '87", Position = UDim2.fromScale(0, 0.06), Size = UDim2.fromScale(0.8, 0.27), TextScaled = true, TextColor3 = RED, TextXAlignment = Enum.TextXAlignment.Left })
	fitted(title, 170)
	make("TextLabel", f, { Text = "DIE. REWIND. FIGHT BESIDE YOURSELF.", Position = UDim2.fromScale(0, 0.33), Size = UDim2.fromScale(0.8, 0.05), TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left })
	local list = make("Frame", f, { Position = UDim2.fromScale(0, 0.43), Size = UDim2.fromScale(0.5, 0.5) })
	make("UIListLayout", list, { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
	local size = UDim2.new(0, 330, 0.2, 0)
	if profile.level > 1 then
		button(list, "CONTINUE  /  " .. string.upper(levelName), { Size = size, BackgroundColor3 = RED }, function()
			actions.play(profile.level)
		end)
		button(list, "NEW GAME", { Size = size }, function()
			actions.play(1)
		end)
	else
		button(list, "PRESS PLAY", { Size = size, BackgroundColor3 = RED }, function()
			actions.play(1)
		end)
	end
	button(list, "SHOP  /  ◉ " .. profile.coins, { Size = size }, actions.shop)
	button(list, "CONTROLS", { Size = size }, actions.controls)
end

function Hud.shop(profile: Profile, items: { any }, buy: (string) -> (), back: () -> ())
	local f = open(0.15)
	make("UIPadding", f, { PaddingLeft = UDim.new(0.06, 0), PaddingRight = UDim.new(0.06, 0), PaddingTop = UDim.new(0.08, 0), PaddingBottom = UDim.new(0.05, 0) })
	make("TextLabel", f, { Text = "SHOP  /  ◉ " .. profile.coins, Size = UDim2.fromScale(0.7, 0.11), TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = RED })
	button(f, "BACK", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 140, 0.1, 0) }, back)
	local grid = make("Frame", f, { Position = UDim2.fromScale(0, 0.16), Size = UDim2.fromScale(1, 0.82) })
	make("UIGridLayout", grid, { CellSize = UDim2.fromScale(0.32, 0.3), CellPadding = UDim2.fromScale(0.015, 0.03) })
	for _, item in items do
		local owned = item.owned or item.price == 0 or profile.owned[item.id]
		local status = if item.status then item.status elseif item.paint and profile.paint == item.id then "EQUIPPED" elseif owned then (if item.paint then "EQUIP" else "OWNED") else "◉ " .. item.price
		local b = button(grid, "", { BackgroundColor3 = rgb(16, 25, 34) }, function()
			buy(item.id)
		end)
		if item.color then
			make("Frame", b, { Size = UDim2.fromScale(0.03, 1), BackgroundTransparency = 0, BackgroundColor3 = item.color })
		end
		make("TextLabel", b, { Text = item.name, Position = UDim2.fromScale(0.08, 0.12), Size = UDim2.fromScale(0.88, 0.4), TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left })
		make("TextLabel", b, { Text = status, Position = UDim2.fromScale(0.08, 0.6), Size = UDim2.fromScale(0.88, 0.24), TextScaled = true, Font = MONO, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = if owned then MINT elseif item.status or profile.coins >= item.price then rgb(255, 210, 110) else rgb(130, 130, 140) })
	end
end

function Hud.text(title: string, body: string, back: () -> ())
	local f = open(0.12)
	make("UIPadding", f, { PaddingLeft = UDim.new(0.08, 0), PaddingRight = UDim.new(0.08, 0), PaddingTop = UDim.new(0.08, 0), PaddingBottom = UDim.new(0.05, 0) })
	make("TextLabel", f, { Text = title, Size = UDim2.fromScale(0.7, 0.11), TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = RED })
	button(f, "BACK", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 140, 0.1, 0) }, back)
	local t = make("TextLabel", f, { Text = body, Position = UDim2.fromScale(0, 0.16), Size = UDim2.fromScale(1, 0.8), TextScaled = true, Font = MONO, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
	fitted(t, 21)
end

-- Story pages with a typewriter effect. A tap completes the text, the next tap continues.
function Hud.story(pages: { any }, heading: string, done: () -> ())
	local f = open(0)
	local head = make("TextLabel", f, { Text = heading, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.24), Size = UDim2.fromScale(0.76, 0.12), TextScaled = true, TextColor3 = RED, TextXAlignment = Enum.TextXAlignment.Left })
	fitted(head, 64)
	local t = make("TextLabel", f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.39), Size = UDim2.fromScale(0.76, 0.36), TextScaled = true, Font = MONO, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
	fitted(t, 26)
	local go = make("TextLabel", f, { Text = "TAP TO CONTINUE ▶", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.9), Size = UDim2.fromScale(0.76, 0.035), TextScaled = true, Font = MONO, TextColor3 = MINT, TextXAlignment = Enum.TextXAlignment.Right })
	local area = make("TextButton", f, { Size = UDim2.fromScale(1, 1), Modal = true, ZIndex = 5 })
	local index, shownAt = 1, os.clock()
	local function show()
		local entry = pages[index]
		head.Text = if type(entry) == "table" then entry[1] else heading
		t.Text = if type(entry) == "table" then entry[2] else entry
	end
	show()
	local function length(): number
		return utf8.len(t.Text) or #t.Text
	end
	local function visible(): number
		return math.floor((os.clock() - shownAt) * 55)
	end
	task.spawn(function()
		while f.Parent do
			t.MaxVisibleGraphemes = if visible() >= length() then -1 else visible()
			go.Visible = visible() >= length()
			task.wait()
		end
	end)
	local function advance()
		if page ~= f then
			return
		end
		if visible() < length() then
			shownAt = -1e6
		elseif index < #pages then
			index += 1
			show()
			t.MaxVisibleGraphemes = 0
			shownAt = os.clock()
		else
			Hud.close()
			done()
		end
	end
	area.Activated:Connect(advance)
	local keys: RBXScriptConnection
	keys = UserInputService.InputBegan:Connect(function(input)
		if not f.Parent then
			keys:Disconnect()
		elseif input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA then
			advance()
		end
	end)
end

function Hud.died(quote: string)
	local f = open(1)
	TweenService:Create(f, TweenInfo.new(0.7), { BackgroundTransparency = 0 }):Play()
	local title = make("TextLabel", f, { Text = "YOU DIED", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.8, 0.2), TextScaled = true, TextColor3 = RED, TextTransparency = 1 })
	local line = make("TextLabel", f, { Text = "\"" .. quote .. "\"", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.54), Size = UDim2.fromScale(0.7, 0.12), TextScaled = true, Font = MONO, TextTransparency = 1 })
	fitted(line, 24)
	TweenService:Create(title, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.5), { TextTransparency = 0 }):Play()
	TweenService:Create(line, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 1), { TextTransparency = 0 }):Play()
end

function Hud.choice(line: string, choose: (boolean) -> ())
	local f = open(0.45)
	local t = make("TextLabel", f, { Text = line, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromScale(0.74, 0.2), TextScaled = true, Font = MONO })
	fitted(t, 28)
	button(f, "LET HIM GO", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, -12, 0.58, 0), Size = UDim2.fromScale(0.26, 0.12) }, function()
			choose(true)
		end)
	button(f, "TURN HIM IN", { Position = UDim2.new(0.5, 12, 0.58, 0), Size = UDim2.fromScale(0.26, 0.12), BackgroundColor3 = RED }, function()
			choose(false)
		end)
end

-- Button mashing while a boss holds the player
local grab: Frame? = nil
function Hud.grab(need: number, seconds: number, label: string, press: () -> ()): (() -> ())
	Hud.release()
	local f = make("Frame", gui, { Size = UDim2.fromScale(1, 1), ZIndex = 40 })
	grab = f
	local b = make("TextButton", f, { Text = label, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromOffset(170, 170), TextSize = 40, BackgroundTransparency = 0.15, BackgroundColor3 = RED, Modal = true })
	make("UICorner", b, { CornerRadius = UDim.new(1, 0) })
	local back = make("Frame", f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.66, 102), Size = UDim2.fromOffset(260, 10), BackgroundTransparency = 0.4, BackgroundColor3 = INK })
	local bar = make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundTransparency = 0, BackgroundColor3 = MINT })
	local timer = make("Frame", back, { Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 3), BackgroundTransparency = 0, BackgroundColor3 = RED })
	TweenService:Create(timer, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromOffset(0, 3) }):Play()
	local count = 0
	local function mash()
		count += 1
		bar.Size = UDim2.fromScale(math.min(1, count / need), 1)
		b.Size = UDim2.fromOffset(150, 150)
		TweenService:Create(b, TweenInfo.new(0.1), { Size = UDim2.fromOffset(170, 170) }):Play()
		press()
	end
	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			mash()
		end
	end)
	return mash
end
function Hud.release()
	if grab then
		grab:Destroy()
		grab = nil
	end
end

function Hud.blink(color: Color3, seconds: number)
	local f = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.55, BackgroundColor3 = color, ZIndex = 30 })
	TweenService:Create(f, TweenInfo.new(seconds), { BackgroundTransparency = 1 }):Play()
	task.delay(seconds, f.Destroy, f)
end

return Hud
