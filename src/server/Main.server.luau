--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage.Shared
local Grid = require(Shared.Grid)
local Enemies = require(Shared.Enemies)
local Weapons = require(Shared.Weapons)
local Levels = require(Shared.Levels)
local Story = require(Shared.Story)
local Palettes = require(Shared.Palettes)
local Builder = require(script.Parent.Builder)
local Brain = require(script.Parent.Brain)
local Save = require(script.Parent.Save)
local Store = require(script.Parent.Store)

local function remote(class: string, name: string): any
	local r = Instance.new(class)
	r.Name = name
	r.Parent = ReplicatedStorage
	return r
end
local toServer: RemoteEvent = remote("RemoteEvent", "Action")
local toClient: RemoteEvent = remote("RemoteEvent", "Event")
local snapshots: UnreliableRemoteEvent = remote("UnreliableRemoteEvent", "Snapshot")

type Session = {
	crouched: boolean, shotAt: number, nextShot: { [string]: number }, slow: boolean, meter: number,
	shield: number, rapidUntil: number, safeUntil: number, hurtAt: number, playing: boolean, dead: boolean,
	grab: { enemy: Brain.Enemy, untilTime: number, presses: number }?, busyUntil: number, hostage: Brain.Enemy?,
	tape: number, history: { Take }, sampleAt: number,
}
type Take = { pos: Vector3, health: number, crouched: boolean }
type Echo = { player: Player, path: { Take }, start: number, shotAt: number, pos: Vector3, crouched: boolean }
type Bullet = { x: number, y: number, z: number, dx: number, dy: number, dz: number, life: number, damage: number }
type Pickup = { id: number, kind: string, x: number, z: number, taken: boolean }

local BULLET_SPEED = 95
local SLOW = 0.32
local SLOW_SECONDS = 4.5
local SAMPLE = 0.08
local TAKE_LENGTH = 50 -- samples, four seconds
local REWIND_TIME = 0.75

local sessions: { [Player]: Session } = {}
local built: Builder.Built
local levelIndex = 1
local enemies: { Brain.Enemy } = {}
local bullets: { Bullet } = {}
local pickups: { Pickup } = {}
local checkpoint = Vector3.zero
local checkpointCell: Vector3
local active = false
local exitOpen = false
local changing = false
local clock = 0 -- Game time. Runs slower during slow motion.
local choice: { enemy: Brain.Enemy, untilTime: number }? = nil
local spared: { [number]: boolean } = {}
local echoes: { Echo } = {}
local crew: { { player: Player, enemy: Brain.Enemy } } = {}
local stats = { start = 0, deaths = 0, style = 0, rewinds = 0, count = 0 }

local function profile(player: Player)
	local data = Save.get(player)
	if data then
		toClient:FireClient(player, "Profile", data)
	end
end

local function charge(player: Player, amount: number)
	local s = sessions[player]
	if s then
		s.tape = math.clamp(s.tape + amount, 0, 1)
		player:SetAttribute("Tape", s.tape)
	end
end

local function reward(player: Player, coins: number, why: string)
	local data = Save.get(player)
	if data then
		coins = Store.coins(player, coins)
		data.coins += coins
		toClient:FireClient(player, "Coins", data.coins, coins, why)
	end
end

local function rootOf(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?, character:FindFirstChildOfClass("Humanoid")
end

local function openExit()
	if exitOpen then
		return
	end
	exitOpen = true
	built.gate.Color = Color3.fromRGB(119, 247, 226)
	local beam = built.folder:FindFirstChild("Beam") :: BasePart?
	if beam then
		beam.Color = built.gate.Color
	end
	local light = built.gate:FindFirstChildOfClass("PointLight")
	if light then
		light.Color = built.gate.Color
	end
	toClient:FireAllClients("Exit", built.gate.Position)
end

local function objective(): string
	local level = Levels[levelIndex]
	if exitOpen then
		return if level.stealth and #enemies > 0 then "Reach the green light. Stay out of sight" else "Get to the green light"
	end
	return if #enemies == 1 and enemies[1].info.boss then "Bring him down" else "Clear the area  /  " .. #enemies .. " left"
end

local function levelInfo()
	local level = Levels[levelIndex]
	return { index = levelIndex, count = #Levels, name = level.name, line = level.line, stealth = level.stealth == true, scene = Story.scenes[levelIndex], map = level.map }
end

local function removeEnemy(e: Brain.Enemy, killer: Player?, how: string)
	local i = table.find(enemies, e)
	if not i then
		return
	end
	table.remove(enemies, i)
	toClient:FireAllClients("EnemyDown", e.id, how)
	if killer then
		local bonus = if how == "head" then 5 elseif how == "silent" or how == "knocked" then 15 elseif how == "finisher" then 10 else 0
		reward(killer, e.info.coins + bonus, how)
		charge(killer, if how == "silent" or how == "knocked" or how == "finisher" then 0.4 elseif how == "head" then 0.3 else 0.2)
		if bonus > 0 then
			stats.style += 1
		end
	end
	if #enemies == 0 then
		openExit()
	end
	toClient:FireAllClients("Objective", objective())
end

local function kneel(e: Brain.Enemy)
	e.state = Brain.KNEEL
	e.hp = 1
	e.windup = nil
	bullets = {}
	choice = { enemy = e, untilTime = os.clock() + 15 }
	toClient:FireAllClients("Choice", e.id, Story.boss[e.kind][1])
end

local function resolveChoice(player: Player?, mercy: boolean)
	local current = choice
	if not current then
		return
	end
	choice = nil
	local e = current.enemy
	spared[e.kind] = mercy or nil
	toClient:FireAllClients("Chosen", mercy, Story.boss[e.kind][if mercy then 2 else 3])
	for _, p in Players:GetPlayers() do
		if p ~= player then
			reward(p, e.info.coins, "boss")
		end
	end
	removeEnemy(e, player, if mercy then "spared" else "arrested")
end

local function damageEnemy(e: Brain.Enemy, amount: number, player: Player, head: boolean, silent: boolean)
	if e.state == Brain.HELD or e.state == Brain.KNEEL then
		return
	end
	if e.state < Brain.ALERT then
		amount *= 1.6
	end
	if e.info.armor then
		amount *= if head then 0.75 else 0.8
	end
	e.hp -= amount
	local root = rootOf(player)
	local x, z = e.x, e.z
	if root then
		x, z = root.Position.X, root.Position.Z
	end
	toClient:FireClient(player, "Hit", head, e.hp <= 0, math.round(amount))
	if e.hp <= 0 then
		if e.info.boss then
			kneel(e)
		else
			removeEnemy(e, player, if head then "head" else "shot")
			Brain.noise(enemies, e.x, e.z, if silent then 14 else 60, clock, false)
		end
		return
	end
	if math.random() < 0.3 then
		toClient:FireAllClients("Bark", e.id, "hurt")
	end
	Brain.alarm(e, x, z, clock)
	if e.info.boss then
		local before = e.phase
		local share = e.hp / e.max
		e.phase = if share < 0.25 then 3 elseif share < 0.5 then 2 elseif share < 0.75 then 1 else 0
		if e.phase > before then
			e.burst, e.windup = 0, nil
			if e.phase == 2 and root and not (sessions[player] and sessions[player].grab) then
				-- The boss grabs the attacker. Mashing breaks the hold.
				local s = sessions[player]
				s.grab = { enemy = e, untilTime = os.clock() + 3.6, presses = 0 }
				e.state = Brain.HELD
				local look = root.CFrame.LookVector
				local cx, cz = root.Position.X + look.X * 4, root.Position.Z + look.Z * 4
				if not Grid.solidAt(built.map, cx, 1, cz) then
					e.x, e.z = cx, cz
				end
				e.yaw = math.atan2(-(root.Position.X - e.x), -(root.Position.Z - e.z))
				toClient:FireClient(player, "Grab", e.id, 12, 3.3)
			end
		end
	end
end

-- Plays the last four seconds backwards. The erased take stays behind and fights as an echo.
local function rewind(player: Player): boolean
	local s = sessions[player]
	local root, humanoid = rootOf(player)
	if not s or not root or not humanoid or s.dead or s.grab or s.tape < 1 or #s.history < 12 or os.clock() < s.busyUntil then
		return false
	end
	charge(player, -1)
	stats.rewinds += 1
	local path = s.history
	s.history = {}
	s.busyUntil = os.clock() + REWIND_TIME + 0.5
	local best = 60
	for _, take in path do
		best = math.max(best, take.health)
	end
	humanoid.Health = best
	local points = {}
	for _, take in path do
		table.insert(points, take.pos)
	end
	table.insert(echoes, { player = player, path = path, start = os.clock() + REWIND_TIME, shotAt = 0, pos = path[1].pos, crouched = false })
	toClient:FireAllClients("Rewind", player, points, REWIND_TIME, SAMPLE)
	for _, e in enemies do
		if e.state == Brain.ALERT and math.random() < 0.4 then
			toClient:FireAllClients("Bark", e.id, "echo")
			break
		end
	end
	return true
end

local function hurt(player: Player, amount: number, fromX: number, fromZ: number)
	local s = sessions[player]
	local root, humanoid = rootOf(player)
	if not s or not root or not humanoid or s.dead or not active or changing then
		return
	end
	local now = os.clock()
	if now < s.safeUntil or now < s.busyUntil then
		return
	end
	s.hurtAt = now
	if s.shield > 0 then
		s.shield = math.max(0, s.shield - amount)
		player:SetAttribute("Shield", s.shield)
		toClient:FireClient(player, "Hurt", 0, fromX, fromZ)
		return
	end
	if humanoid.Health - amount <= 0 and rewind(player) then
		return
	end
	humanoid.Health = math.max(0, humanoid.Health - amount)
	toClient:FireClient(player, "Hurt", amount, fromX, fromZ)
end

local world: Brain.World
world = {
	map = nil :: any,
	targets = {},
	shoot = function(e, t)
		local from = Vector3.new(e.x, 4 * e.info.scale, e.z)
		local aim = Vector3.new(t.pos.X, if t.crouched then 2 else 3.4, t.pos.Z)
		local look = CFrame.lookAt(from, aim)
		local list = {}
		for _ = 1, e.info.pellets do
			local s = math.rad(e.info.spread)
			local d = (look * CFrame.Angles((math.random() - 0.5) * s, (math.random() - 0.5) * 2 * s, 0)).LookVector
			local start = from + d * 2.5
			table.insert(bullets, { x = start.X, y = start.Y, z = start.Z, dx = d.X, dy = d.Y, dz = d.Z, life = 2, damage = e.info.damage })
			table.insert(list, d)
		end
		toClient:FireAllClients("EnemyShot", e.id, from, list, BULLET_SPEED)
	end,
	melee = function(e, t)
		toClient:FireAllClients("EnemySwing", e.id)
		if t.echo then
			return
		end
		hurt(t.player, if e.info.boss then 26 else e.info.damage, e.x, e.z)
	end,
	bark = function(e, kind)
		toClient:FireAllClients("Bark", e.id, kind)
		if kind == "spot" then
			Brain.noise(enemies, e.x, e.z, 42, clock, true)
		end
	end,
}

local function place(player: Player)
	local s = sessions[player]
	if not s then
		return
	end
	player:LoadCharacter()
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid
	if not humanoid then
		return
	end
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 0
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	s.dead, s.crouched, s.grab, s.slow = false, false, nil, false
	s.meter, s.shield = 1, 0
	s.history = {}
	s.safeUntil = os.clock() + 2.5
	player:SetAttribute("Shield", 0)
	player:SetAttribute("Meter", 1)
	local offset = Vector3.new((math.random() - 0.5) * 4, 3.5, (math.random() - 0.5) * 4)
	-- Face the first step of the way to the exit.
	local cx, cz = Grid.cellOf(checkpoint.X, checkpoint.Z)
	local exit = Grid.find(built.map, "X")[1]
	local path = Grid.path(built.map, cx, cz, exit.x, exit.z)
	local look = checkpoint + Vector3.zAxis
	if path and path[1] then
		local lx, lz = Grid.center(path[1].x, path[1].z)
		look = Vector3.new(lx, 0, lz)
	end
	local at = checkpoint + offset
	character:PivotTo(CFrame.lookAt(at, Vector3.new(look.X + offset.X, at.Y, look.Z + offset.Z)))
	toClient:FireClient(player, "Spawned", look)
	humanoid.Died:Once(function()
		if sessions[player] ~= s then
			return
		end
		s.dead = true
		stats.deaths += 1
		charge(player, 0.5)
		if s.grab then
			s.grab.enemy.state = Brain.ALERT
			s.grab = nil
		end
		local at2 = levelIndex
		toClient:FireClient(player, "Died", Story.quotes[math.random(#Story.quotes)])
		task.delay(5, function()
			if sessions[player] ~= s or levelIndex ~= at2 or not s.dead or changing then
				return
			end
			local alone = true
			for other, os2 in sessions do
				if other ~= player and os2.playing and not os2.dead then
					alone = false
				end
			end
			if alone then
				bullets = {}
				for _, e in enemies do
					if e.state ~= Brain.KNEEL then
						e.state, e.aware, e.target, e.burst, e.windup = Brain.IDLE, 0, nil, 0, nil
						if e.info.boss then
							e.hp = math.min(e.max, e.hp + e.max * 0.25)
						end
						if (e.x - checkpoint.X) ^ 2 + (e.z - checkpoint.Z) ^ 2 < 40 * 40 then
							e.x, e.z = e.homeX, e.homeZ
						end
					end
				end
			end
			place(player)
		end)
	end)
end

local function loadLevel(index: number, result: { string }?)
	changing = true
	active = false
	levelIndex = index
	enemies, bullets, pickups, echoes = {}, {}, {}, {}
	crew = {}
	world.targets = {}
	choice = nil
	exitOpen = false
	workspace:SetAttribute("TimeScale", 1)
	local info: any = levelInfo()
	info.result = result
	for player, s in sessions do
		s.grab = nil
		if s.playing then
			toClient:FireClient(player, "Level", info)
		end
	end
	task.wait(0.6)
	built = Builder.build(index)
	world.map = built.map
	local palette = Palettes[Levels[index].palette]
	-- Roofed levels get no sky light, so they need a stronger base.
	local ambient = if Levels[index].roof then palette.ambient:Lerp(Color3.new(1, 1, 1), 0.3) else palette.ambient
	Lighting.Ambient = ambient
	Lighting.OutdoorAmbient = ambient
	Lighting.FogColor = palette.low
	local start = Grid.find(built.map, "S")[1]
	local x, z = Grid.center(start.x, start.z)
	checkpoint = Vector3.new(x, 0, z)
	local check = Grid.find(built.map, "C")[1]
	local px, pz = Grid.center(check.x, check.z)
	checkpointCell = Vector3.new(px, 0, pz)
	local id = 0
	for cz = 1, built.map.h do
		for cx = 1, built.map.w do
			local c = Grid.at(built.map, cx, cz)
			local kind = Enemies.byChar[c]
			if kind then
				id += 1
				table.insert(enemies, Brain.new(id, kind, cx, cz))
			elseif c == "m" or c == "p" or c == "f" then
				local wx, wz = Grid.center(cx, cz)
				table.insert(pickups, { id = #pickups + 1, kind = c, x = wx, z = wz, taken = false })
			end
		end
	end
	stats = { start = os.clock(), deaths = 0, style = 0, rewinds = 0, count = #enemies }
	toClient:FireAllClients("Pickups", pickups)
	for player, s in sessions do
		if s.playing then
			charge(player, 1)
			task.spawn(place, player)
		end
	end
	if Levels[index].stealth then
		openExit()
	end
	toClient:FireAllClients("Objective", objective())
	changing = false
	-- The first player who closes the title card starts the level.
	task.delay(60, function()
		if levelIndex == index then
			active = true
		end
	end)
end

local function rate(): (string, number, string)
	local seconds = os.clock() - stats.start
	local par = 25 + stats.count * 10 + (if levelIndex % 5 == 0 then 60 else 0)
	local score = 85 + stats.style * 4 - stats.deaths * 25 - stats.rewinds * 4 - math.max(0, seconds - par) / 2
	local rank = if score >= 100 then "S" elseif score >= 82 then "A" elseif score >= 60 then "B" else "C"
	local coins = ({ S = 150, A = 90, B = 50, C = 20 } :: any)[rank]
	local text = string.format("TIME %d:%02d    STYLE %d    REWINDS %d    DEATHS %d    +%d COINS", seconds // 60, seconds % 60, stats.style, stats.rewinds, stats.deaths, coins)
	return rank, coins, text
end

local function finishLevel()
	changing = true
	local rank, coins, text = rate()
	for player, s in sessions do
		local data = Save.get(player)
		if s.playing and data then
			data.coins += Store.coins(player, coins)
		end
	end
	local result = { "RANK  " .. rank, text }
	for player, s in sessions do
		local data = Save.get(player)
		if s.playing and data then
			data.level = math.max(data.level, math.min(levelIndex + 1, #Levels))
			if levelIndex == #Levels then
				data.owned.smg = true
			end
			task.spawn(Save.store, player)
			profile(player)
		end
	end
	if levelIndex < #Levels then
		loadLevel(levelIndex + 1, result)
		return
	end
	local count = 0
	for _ in spared do
		count += 1
	end
	active = false
	for player, s in sessions do
		if s.playing then
			s.playing = false
			toClient:FireClient(player, "Ending", Story.ending(count), result)
			if player.Character then
				player.Character:Destroy()
			end
		end
	end
	spared = {}
	loadLevel(1)
end

local function anyonePlaying(): boolean
	for _, s in sessions do
		if s.playing then
			return true
		end
	end
	return false
end

local function weaponUnlocked(player: Player, weapon: Weapons.Weapon): boolean
	local data = Save.get(player)
	if not data then
		return false
	end
	return data.owned[weapon.id] == true or (weapon.level ~= nil and math.max(data.level, levelIndex) >= weapon.level)
end

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < 1e6
end

local handlers: { [string]: (Player, Session, ...any) -> () } = {}

function handlers.Play(player, s, wanted)
	if s.playing or changing then
		return
	end
	local data = Save.get(player)
	if not data then
		return
	end
	local target = levelIndex
	local fresh = not anyonePlaying()
	if fresh then
		target = if finite(wanted) then math.clamp(math.floor(wanted), 1, data.level) else 1
	end
	s.playing = true
	if fresh then
		spared = if target == 1 then {} else spared
		loadLevel(target)
	else
		toClient:FireClient(player, "Level", levelInfo())
		toClient:FireClient(player, "Pickups", pickups)
		place(player)
		toClient:FireClient(player, "Objective", objective())
		if exitOpen then
			toClient:FireClient(player, "Exit", built.gate.Position)
		end
	end
end

function handlers.Ready(_, s)
	if s.playing and not changing then
		if not active then
			stats.start = os.clock()
		end
		active = true
		s.safeUntil = os.clock() + 2
	end
end

function handlers.Crouch(_, s, on)
	s.crouched = on == true
end

function handlers.Slow(_, s, on)
	s.slow = on == true and s.meter > 0.05
end

function handlers.Rewind(player)
	if active and not changing then
		rewind(player)
	end
end

function handlers.Tutorial(player)
	local data = Save.get(player)
	if data then
		data.tutorial = true
	end
end

function handlers.Fire(player, s, weaponId, hits)
	local weapon = Weapons.byId[weaponId]
	local root = rootOf(player)
	if not weapon or not root or s.dead or not active or not weaponUnlocked(player, weapon) then
		return
	end
	local now = os.clock()
	local rapid = if now < s.rapidUntil then 1.7 else 1
	if now < (s.nextShot[weaponId] or 0) then
		return
	end
	s.nextShot[weaponId] = math.max(now - 0.1, (s.nextShot[weaponId] or 0)) + 0.88 / (weapon.rate * rapid)
	s.shotAt = now
	local p = root.Position
	toClient:FireAllClients("PlayerShot", player, weaponId)
	Brain.noise(enemies, p.X, p.Z, if weapon.silent then 12 else 85, clock, not weapon.silent)
	if type(hits) ~= "table" then
		return
	end
	local total: { [number]: { damage: number, head: boolean } } = {}
	for i = 1, math.min(#hits, weapon.pellets) do
		local hit = hits[i]
		if type(hit) == "table" and finite(hit[1]) then
			local entry = total[hit[1]] or { damage = 0, head = false }
			entry.damage += weapon.damage * (if hit[2] == true then weapon.head else 1)
			entry.head = entry.head or hit[2] == true
			total[hit[1]] = entry
		end
	end
	for id, entry in total do
		for _, e in table.clone(enemies) do
			if e.id == id then
				local d = math.sqrt((e.x - p.X) ^ 2 + (e.z - p.Z) ^ 2)
				local eye = if s.crouched then 2.6 else 5
				local seen = Grid.clear(built.map, p.X, eye, p.Z, e.x, 5.4 * e.info.scale, e.z)
					or Grid.clear(built.map, p.X, eye, p.Z, e.x, 3, e.z)
				if d <= weapon.range + 10 and (seen or d < 12) then
					damageEnemy(e, entry.damage, player, entry.head, weapon.silent)
				end
			end
		end
	end
end

function handlers.Punch(player, s, id)
	local root = rootOf(player)
	local now = os.clock()
	if not root or s.dead or not active or now < (s.nextShot.punch or 0) then
		return
	end
	s.nextShot.punch = now + 0.38
	for _, e in enemies do
		if e.id == id and (e.x - root.Position.X) ^ 2 + (e.z - root.Position.Z) ^ 2 < 90 then
			damageEnemy(e, 26, player, false, true)
			break
		end
	end
end

function handlers.Takedown(player, s, id)
	local root = rootOf(player)
	local now = os.clock()
	if not root or s.dead or not active or now < s.busyUntil or s.grab then
		return
	end
	for _, e in enemies do
		if e.id == id and not e.info.boss and e.state ~= Brain.HELD then
			local close = (e.x - root.Position.X) ^ 2 + (e.z - root.Position.Z) ^ 2 < 130
			local silent = e.state < Brain.ALERT
			local weak = e.hp <= e.max * 0.4
			if close and (silent or weak) then
				e.state = Brain.HELD
				local variant = math.random(4)
				local length = if e.info.armor then 1.5 else 1.05
				s.busyUntil = now + length + 0.4
				toClient:FireAllClients("Takedown", player, e.id, variant, length, silent)
				if math.random() < 0.35 then
					toClient:FireAllClients("Bark", e.id, "plead")
				end
				task.delay(length, function()
					removeEnemy(e, player, if silent then "silent" else "finisher")
				end)
			end
			break
		end
	end
end

local function release(player: Player, s: Session, join: boolean)
	local e = s.hostage
	if not e then
		return
	end
	s.hostage = nil
	s.busyUntil = os.clock() + 0.5
	local i = table.find(enemies, e)
	if not i then
		return
	end
	if not join then
		removeEnemy(e, player, "knocked")
		return
	end
	for n = #crew, 1, -1 do
		if crew[n].player == player then
			toClient:FireAllClients("EnemyDown", crew[n].enemy.id, "spared")
			table.remove(crew, n)
		end
	end
	table.remove(enemies, i)
	e.state = Brain.CREW
	table.insert(crew, { player = player, enemy = e })
	reward(player, e.info.coins, "spared")
	charge(player, 0.3)
	stats.style += 1
	toClient:FireAllClients("Recruited", e.id, player)
	if #enemies == 0 then
		openExit()
	end
	toClient:FireAllClients("Objective", objective())
end

function handlers.Grab(player, s, id)
	local root = rootOf(player)
	local now = os.clock()
	if not root or s.dead or not active or now < s.busyUntil or s.grab or s.hostage then
		return
	end
	for _, e in enemies do
		if e.id == id and not e.info.boss and e.state < Brain.HELD then
			local close = (e.x - root.Position.X) ^ 2 + (e.z - root.Position.Z) ^ 2 < 130
			if close and (e.state < Brain.ALERT or e.hp <= e.max * 0.4) then
				e.state = Brain.HELD
				e.yaw = math.atan2(-(root.Position.X - e.x), -(root.Position.Z - e.z))
				s.hostage = e
				s.busyUntil = now + 4
				toClient:FireClient(player, "Hostage", e.id, 4)
				task.delay(4, function()
					if s.hostage == e then
						release(player, s, true)
					end
				end)
			end
			break
		end
	end
end

function handlers.Fate(player, s, join)
	release(player, s, join == true)
end

function handlers.Mash(_, s)
	if s.grab then
		s.grab.presses += 1
	end
end

function handlers.Choose(player, _, mercy)
	resolveChoice(player, mercy == true)
end

function handlers.Buy(player, _, id)
	local data = Save.get(player)
	if not data or type(id) ~= "string" then
		return
	end
	local price: number? = nil
	local paint = nil
	for _, p in Weapons.paints do
		if p.id == id then
			paint, price = p, p.price
		end
	end
	local weapon = Weapons.byId[id]
	if weapon then
		price = weapon.price
	end
	if not price then
		return
	end
	if not data.owned[id] and price > 0 then
		if data.coins < price then
			return
		end
		data.coins -= price
		data.owned[id] = true
		task.spawn(Save.store, player)
	end
	if paint then
		data.paint = id
	end
	profile(player)
end

toServer.OnServerEvent:Connect(function(player, name, ...)
	local s = sessions[player]
	local handler = if type(name) == "string" then handlers[name] else nil
	if s and handler then
		handler(player, s, ...)
	end
end)

local function join(player: Player)
	Save.load(player)
	if not player:IsDescendantOf(Players) then
		Save.release(player)
		return
	end
	sessions[player] = {
		crouched = false, shotAt = -10, nextShot = {}, slow = false, meter = 1, shield = 0, rapidUntil = 0,
		safeUntil = 0, hurtAt = -10, playing = false, dead = false, grab = nil, busyUntil = 0,
		tape = 1, history = {}, sampleAt = 0,
	}
	player:SetAttribute("Loaded", true)
	task.spawn(Store.check, player)
	profile(player)
end

Players.PlayerRemoving:Connect(function(player)
	local s = sessions[player]
	if s and s.grab then
		s.grab.enemy.state = Brain.ALERT
	end
	if s and s.hostage then
		s.hostage.state = Brain.ALERT
	end
	sessions[player] = nil
	Save.release(player)
end)
game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		Save.store(player)
	end
end)

local sendIn = 0
RunService.Heartbeat:Connect(function(real)
	real = math.min(real, 0.1)
	if not built or changing then
		return
	end
	local now = os.clock()
	local slow = false
	local targets: { Brain.Target } = {}
	for player, s in sessions do
		local root, humanoid = rootOf(player)
		if not s.playing or s.dead or not root or not humanoid or humanoid.Health <= 0 then
			continue
		end
		local before = s.meter
		if s.slow and active then
			s.meter -= real / SLOW_SECONDS
			if s.meter <= 0 then
				s.meter, s.slow = 0, false
			end
		else
			s.meter = math.min(1, s.meter + real / 9)
		end
		if math.floor(before * 40) ~= math.floor(s.meter * 40) then
			player:SetAttribute("Meter", s.meter)
		end
		slow = slow or s.slow
		if now - s.hurtAt > 6 and humanoid.Health < 100 then
			humanoid.Health = math.min(100, humanoid.Health + 14 * real)
		end

		local p = root.Position
		local cx, cz = Grid.cellOf(p.X, p.Z)
		local grass = s.crouched and Grid.at(built.map, cx, cz) == "g" and now - s.shotAt > 1.2
		if player:GetAttribute("Hidden") ~= grass then
			player:SetAttribute("Hidden", grass)
		end
		if now >= s.busyUntil and not s.grab then
			table.insert(targets, { key = player, player = player, echo = false, pos = p, crouched = s.crouched, hidden = grass })
			if now >= s.sampleAt then
				s.sampleAt = now + SAMPLE
				table.insert(s.history, { pos = p, health = humanoid.Health, crouched = s.crouched })
				if #s.history > TAKE_LENGTH then
					table.remove(s.history, 1)
				end
			end
		end

		local grab = s.grab
		if grab and (grab.presses >= 12 or now > grab.untilTime) then
			s.grab = nil
			local won = grab.presses >= 12
			local e = grab.enemy
			toClient:FireClient(player, "GrabEnd", won)
			if won then
				e.state = Brain.STUNNED
				e.stunUntil = clock + 3
				e.hp = math.max(1, e.hp - e.max * 0.08)
			else
				e.state = Brain.ALERT
				s.busyUntil = 0
				hurt(player, 65, e.x, e.z)
			end
		end

		if (p - checkpointCell).Magnitude < 9 and checkpoint ~= checkpointCell then
			checkpoint = checkpointCell
			toClient:FireAllClients("Checkpoint")
		end
		for _, item in pickups do
			if not item.taken and (item.x - p.X) ^ 2 + (item.z - p.Z) ^ 2 < 25 then
				if item.kind == "m" and humanoid.Health >= 99 then
					continue
				end
				item.taken = true
				if item.kind == "m" then
					humanoid.Health = 100
				elseif item.kind == "p" then
					s.shield = 75
					player:SetAttribute("Shield", 75)
				else
					s.rapidUntil = now + 12
				end
				toClient:FireAllClients("Taken", item.id, item.kind, player)
			end
		end
		if exitOpen and active and (built.gate.Position - p).Magnitude < 7 then
			task.spawn(finishLevel)
			return
		end
	end

	for i = #echoes, 1, -1 do
		local echo = echoes[i]
		local index = math.floor((now - echo.start) / SAMPLE) + 1
		if index > #echo.path or not sessions[echo.player] then
			table.remove(echoes, i)
		elseif index >= 1 then
			local take = echo.path[index]
			echo.pos, echo.crouched = take.pos, take.crouched
			table.insert(targets, { key = echo, player = echo.player, echo = true, pos = take.pos, crouched = take.crouched, hidden = false })
			if now >= echo.shotAt and active then
				local best: Brain.Enemy?, bestD = nil, 90
				for _, e in enemies do
					local d = math.sqrt((e.x - take.pos.X) ^ 2 + (e.z - take.pos.Z) ^ 2)
					if d < bestD and e.state < Brain.HELD and Grid.clear(built.map, take.pos.X, 4.5, take.pos.Z, e.x, 4, e.z) then
						best, bestD = e, d
					end
				end
				if best then
					echo.shotAt = now + 0.18
					toClient:FireAllClients("EchoShot", take.pos, Vector3.new(best.x, 3.6 * best.info.scale, best.z), best.id)
					damageEnemy(best, 14, echo.player, false, true)
				end
			end
		end
	end

	for i = #crew, 1, -1 do
		local mate = crew[i]
		local root = rootOf(mate.player)
		if not sessions[mate.player] then
			toClient:FireAllClients("EnemyDown", mate.enemy.id, "spared")
			table.remove(crew, i)
		elseif root and active then
			local e = mate.enemy
			local foe = Brain.follow(built.map, e, root.Position, enemies, real * (if slow then SLOW else 1), clock)
			if foe then
				local from = Vector3.new(e.x, 3, e.z)
				toClient:FireAllClients("EchoShot", from, Vector3.new(foe.x, 3.6 * foe.info.scale, foe.z), foe.id)
				damageEnemy(foe, 11, mate.player, false, true)
			end
			table.insert(targets, { key = e, player = mate.player, echo = true, pos = Vector3.new(e.x, 3, e.z), crouched = false, hidden = #enemies > 0 and enemies[1].state < Brain.ALERT })
		end
	end

	-- Refresh targets in place, so enemies keep their target between frames.
	for i = #world.targets, 1, -1 do
		local old = world.targets[i]
		local found = false
		for j, t in targets do
			if t.key == old.key then
				old.pos, old.crouched, old.hidden = t.pos, t.crouched, t.hidden
				table.remove(targets, j)
				found = true
				break
			end
		end
		if not found then
			table.remove(world.targets, i)
		end
	end
	for _, t in targets do
		table.insert(world.targets, t)
	end

	local scale = if slow then SLOW else 1
	if workspace:GetAttribute("TimeScale") ~= scale then
		workspace:SetAttribute("TimeScale", scale)
	end
	if active then
		local dt = real * scale
		clock += dt
		Brain.update(world, enemies, dt, clock)
		for i = #bullets, 1, -1 do
			local b = bullets[i]
			b.life -= dt
			local gone = b.life <= 0
			local distance = BULLET_SPEED * dt
			local steps = math.max(1, math.ceil(distance / 1.2))
			for _ = 1, steps do
				if gone then
					break
				end
				b.x += b.dx * distance / steps
				b.y += b.dy * distance / steps
				b.z += b.dz * distance / steps
				if b.y < 0 or Grid.solidAt(built.map, b.x, b.y, b.z) then
					gone = true
				end
				for _, t in world.targets do
					local top = if t.crouched then t.pos.Y else t.pos.Y + 2.4
					if not gone and (b.x - t.pos.X) ^ 2 + (b.z - t.pos.Z) ^ 2 < 2.2 and b.y < top and b.y > t.pos.Y - 3 then
						if not t.echo then
							hurt(t.player, b.damage, b.x - b.dx * 20, b.z - b.dz * 20)
						end
						gone = true
					end
				end
			end
			if gone then
				bullets[i] = bullets[#bullets]
				bullets[#bullets] = nil
			end
		end
	end
	if choice and now > choice.untilTime then
		resolveChoice(nil, true)
	end
	sendIn -= real
	if sendIn <= 0 then
		sendIn = 1 / 15
		local all = table.clone(enemies)
		for _, mate in crew do
			table.insert(all, mate.enemy)
		end
		snapshots:FireAllClients(levelIndex, Brain.snapshot(all))
	end
end)

workspace:SetAttribute("TimeScale", 1)
Lighting.ClockTime = 16.4
Lighting.Brightness = 1.6
Lighting.FogStart = 90
Lighting.FogEnd = 1500
Lighting.EnvironmentDiffuseScale = 0.5
Lighting.EnvironmentSpecularScale = 0.7
local function effect(class: string, properties: { [string]: any })
	local e = Instance.new(class)
	for key, value in properties do
		(e :: any)[key] = value
	end
	e.Parent = Lighting
end
effect("Sky", { CelestialBodiesShown = false, StarCount = 0 })
effect("BloomEffect", { Intensity = 0.55, Size = 22, Threshold = 1.5 })
effect("ColorCorrectionEffect", { Contrast = 0.16, Saturation = 0.08, TintColor = Color3.fromRGB(255, 240, 230) })

Store.start(profile)
loadLevel(1)
Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end
