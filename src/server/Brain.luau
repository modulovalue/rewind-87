--!strict
-- Enemy state and behaviour. Enemies are data here. Every client draws its own copies.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Grid = require(Shared.Grid)
local Enemies = require(Shared.Enemies)

local Brain = {}

-- Wire values of the state byte.
Brain.IDLE, Brain.CURIOUS, Brain.ALERT, Brain.HELD, Brain.STUNNED, Brain.KNEEL, Brain.CREW = 0, 1, 2, 3, 4, 5, 6

export type Target = {
	key: any, player: Player, echo: boolean, pos: Vector3, crouched: boolean, hidden: boolean,
}
export type Enemy = {
	id: number, kind: number, info: Enemies.Kind, hp: number, max: number,
	x: number, z: number, yaw: number, state: number, aware: number,
	homeX: number, homeZ: number, patrol: { Grid.Cell }?, path: { Grid.Cell }?, pathAt: number,
	seenAt: number, lastX: number, lastZ: number, lookAt: number, target: Target?, visible: boolean,
	fireAt: number, burst: number, windup: number?, stunUntil: number, strafe: number, phase: number, wait: number,
}
export type World = {
	map: Grid.Map,
	targets: { Target },
	shoot: (Enemy, Target) -> (),
	melee: (Enemy, Target) -> (),
	bark: (Enemy, string) -> (),
}

function Brain.new(id: number, kind: number, cellX: number, cellZ: number): Enemy
	local info = Enemies.kinds[kind]
	local x, z = Grid.center(cellX, cellZ)
	return {
		id = id, kind = kind, info = info, hp = info.hp, max = info.hp, x = x, z = z, yaw = math.random() * math.pi * 2,
		state = 0, aware = 0, homeX = x, homeZ = z, patrol = nil, path = nil, pathAt = 0, seenAt = -100, lastX = x, lastZ = z,
		lookAt = math.random() * 0.15, target = nil, visible = false, fireAt = 0, burst = 0, windup = nil, stunUntil = 0,
		strafe = if math.random() < 0.5 then -1 else 1, phase = 0, wait = math.random() * 3,
	}
end

local function eye(e: Enemy): number
	return 5 * e.info.scale
end

function Brain.canSee(map: Grid.Map, e: Enemy, t: Target): boolean
	return Grid.clear(map, e.x, eye(e), e.z, t.pos.X, if t.crouched then 1.8 else 4.6, t.pos.Z)
end

local function turn(e: Enemy, dx: number, dz: number, dt: number, speed: number)
	if dx * dx + dz * dz < 0.001 then
		return
	end
	local want = math.atan2(-dx, -dz)
	local diff = (want - e.yaw + math.pi) % (math.pi * 2) - math.pi
	e.yaw += math.clamp(diff, -speed * dt, speed * dt)
end

local function step(map: Grid.Map, e: Enemy, dx: number, dz: number)
	local r = 1.6
	local function free(x: number, z: number): boolean
		for _, o in { { r, r }, { r, -r }, { -r, r }, { -r, -r } } do
			if Grid.solidAt(map, x + o[1], 1, z + o[2]) then
				return false
			end
		end
		return true
	end
	if free(e.x + dx, e.z) then
		e.x += dx
	end
	if free(e.x, e.z + dz) then
		e.z += dz
	end
end

-- Walks towards a point around obstacles. True on arrival.
local function walk(map: Grid.Map, e: Enemy, tx: number, tz: number, speed: number, dt: number, now: number): boolean
	local dx, dz = tx - e.x, tz - e.z
	if dx * dx + dz * dz < 9 then
		return true
	end
	if now >= e.pathAt or not e.path then
		e.pathAt = now + 0.6
		local sx, sz = Grid.cellOf(e.x, e.z)
		local gx, gz = Grid.cellOf(tx, tz)
		e.path = Grid.path(map, sx, sz, gx, gz)
	end
	local path = e.path
	if not path then
		return true
	end
	local gx, gz = tx, tz
	local node = path[1]
	if node and #path > 1 then
		gx, gz = Grid.center(node.x, node.z)
		if (gx - e.x) ^ 2 + (gz - e.z) ^ 2 < 6 then
			table.remove(path, 1)
			return false
		end
	end
	dx, dz = gx - e.x, gz - e.z
	local d = math.sqrt(dx * dx + dz * dz)
	turn(e, dx, dz, dt, 7)
	step(map, e, dx / d * math.min(d, speed * dt), dz / d * math.min(d, speed * dt))
	return false
end

function Brain.alarm(e: Enemy, x: number, z: number, now: number)
	if e.state <= Brain.ALERT then
		e.state = Brain.ALERT
		e.aware = 1
		e.lastX, e.lastZ, e.seenAt = x, z, now
		e.fireAt = math.max(e.fireAt, now + 0.5 + math.random() * 0.5)
	end
end

function Brain.noise(list: { Enemy }, x: number, z: number, radius: number, now: number, full: boolean)
	for _, e in list do
		if (e.x - x) ^ 2 + (e.z - z) ^ 2 < radius * radius and e.state < Brain.ALERT then
			if full then
				Brain.alarm(e, x, z, now)
			else
				e.state = Brain.CURIOUS
				e.aware = math.max(e.aware, 0.45)
				e.lastX, e.lastZ, e.seenAt = x, z, now
			end
		end
	end
end

local function look(world: World, e: Enemy, dt: number, now: number)
	local best: Target? = nil
	local bestD = math.huge
	for _, t in world.targets do
		local dx, dz = t.pos.X - e.x, t.pos.Z - e.z
		local d = math.sqrt(dx * dx + dz * dz)
		local reach = if e.state == Brain.ALERT then 130 else 75
		local facing = (-math.sin(e.yaw) * dx - math.cos(e.yaw) * dz) / math.max(d, 0.01)
		local inView = e.state == Brain.ALERT or facing > 0.6 or (d < 6 and not t.crouched)
		local hidden = t.hidden and (e.state < Brain.ALERT or d > 9)
		if d < reach and d < bestD and inView and not hidden and Brain.canSee(world.map, e, t) then
			best, bestD = t, d
		end
	end
	e.visible = best ~= nil
	if best then
		e.target = best
		e.lastX, e.lastZ, e.seenAt = best.pos.X, best.pos.Z, now
		if e.state < Brain.ALERT then
			local rate = (1.9 - bestD / 60) * (if best.crouched then 0.45 else 1)
			local before = e.aware
			e.aware = math.min(1, e.aware + math.max(0.25, rate) * dt)
			if e.aware >= 1 then
				Brain.alarm(e, e.lastX, e.lastZ, now)
				world.bark(e, "spot")
			elseif e.aware > 0.45 and before <= 0.45 then
				e.state = Brain.CURIOUS
				world.bark(e, "curious")
			end
		end
	elseif e.state < Brain.ALERT then
		e.aware = math.max(0, e.aware - 0.16 * dt)
	end
end

-- A recruited guard follows the player and picks fights. Returns the enemy it shoots at.
function Brain.follow(map: Grid.Map, e: Enemy, leader: Vector3, foes: { Enemy }, dt: number, now: number): Enemy?
	local best: Enemy?, bestD = nil, 75
	for _, foe in foes do
		local d = math.sqrt((foe.x - e.x) ^ 2 + (foe.z - e.z) ^ 2)
		if d < bestD and (foe.state == Brain.ALERT or foe.state == Brain.STUNNED) and Grid.clear(map, e.x, eye(e), e.z, foe.x, 4, foe.z) then
			best, bestD = foe, d
		end
	end
	if (leader.X - e.x) ^ 2 + (leader.Z - e.z) ^ 2 > 100 then
		walk(map, e, leader.X, leader.Z, 21, dt, now)
	end
	if best then
		turn(e, best.x - e.x, best.z - e.z, dt, 12)
		if now >= e.fireAt then
			e.fireAt = now + 0.4
			return best
		end
	end
	return nil
end

function Brain.update(world: World, list: { Enemy }, dt: number, now: number)
	local map = world.map
	for _, e in list do
		if e.state == Brain.HELD or e.state == Brain.KNEEL then
			continue
		end
		if e.state == Brain.STUNNED then
			if now < e.stunUntil then
				continue
			end
			e.state = Brain.ALERT
			e.seenAt = now
		end
		e.lookAt -= dt
		if e.lookAt <= 0 then
			look(world, e, 0.15, now)
			e.lookAt += 0.15
		end

		if e.state == Brain.IDLE then
			e.wait -= dt
			local patrol = e.patrol
			if patrol and patrol[1] then
				local gx, gz = Grid.center(patrol[1].x, patrol[1].z)
				if walk(map, e, gx, gz, e.info.speed * 0.42, dt, now) then
					e.patrol = nil
					e.wait = 1.5 + math.random() * 3
				end
			elseif e.wait <= 0 then
				local hx, hz = Grid.cellOf(e.homeX, e.homeZ)
				local x, z = hx + math.random(-3, 3), hz + math.random(-3, 3)
				if Grid.walkable(map, x, z) and Grid.path(map, hx, hz, x, z) then
					e.patrol = { { x = x, z = z } }
					e.path = nil
				else
					e.wait = 0.3
				end
			else
				e.yaw += math.sin(now * 0.7 + e.id) * 0.6 * dt
			end
		elseif e.state == Brain.CURIOUS then
			if e.visible then
				turn(e, e.lastX - e.x, e.lastZ - e.z, dt, 4)
			elseif walk(map, e, e.lastX, e.lastZ, e.info.speed * 0.6, dt, now) then
				e.yaw += 1.6 * dt
				if now - e.seenAt > 6 then
					e.state, e.aware = Brain.IDLE, 0
					e.homeX, e.homeZ = e.x, e.z
				end
			end
		else
			local t = e.target
			if t and not table.find(world.targets, t) then
				t = nil
				e.target = nil
			end
			if t and e.visible then
				local dx, dz = t.pos.X - e.x, t.pos.Z - e.z
				local d = math.sqrt(dx * dx + dz * dz)
				local melee = e.info.pellets == 0
				local charge = e.info.boss and e.phase % 2 == 1
				if e.windup then
					turn(e, dx, dz, dt, 5)
					e.windup -= dt
					if e.windup <= 0 then
						e.windup = nil
						if melee or charge then
							if d < 8 then
								world.melee(e, t)
							end
						else
							e.burst = e.info.burst
						end
					end
				elseif e.burst > 0 then
					turn(e, dx, dz, dt, 5)
					if now >= e.fireAt then
						world.shoot(e, t)
						e.burst -= 1
						e.fireAt = now + (if e.burst > 0 then 0.1 else (0.7 + math.random() * 0.6) / e.info.rate)
					end
				elseif melee or charge then
					if d < 6.5 then
						if now >= e.fireAt then
							e.windup = 0.45
							e.fireAt = now + 1 / e.info.rate
						end
						turn(e, dx, dz, dt, 9)
					else
						walk(map, e, t.pos.X, t.pos.Z, e.info.speed * (if charge then 1.6 else 1), dt, now)
					end
				else
					local want = e.info.range * 0.55
					if d > e.info.range then
						walk(map, e, t.pos.X, t.pos.Z, e.info.speed, dt, now)
					else
						turn(e, dx, dz, dt, 7)
						-- Circle the player to attack from the side.
						local push = math.clamp((d - want) / 10, -1, 1)
						local sx, sz = -dz / d * e.strafe, dx / d * e.strafe
						step(map, e, (dx / d * push + sx * 0.7) * e.info.speed * 0.6 * dt, (dz / d * push + sz * 0.7) * e.info.speed * 0.6 * dt)
						if math.random() < dt * 0.5 then
							e.strafe = -e.strafe
						end
						if now >= e.fireAt then
							e.windup = if e.info.boss then 0.55 else 0.4
						end
					end
				end
			else
				e.windup = nil
				e.burst = 0
				local arrived = walk(map, e, e.lastX, e.lastZ, e.info.speed, dt, now)
				if arrived then
					e.yaw += 2.2 * dt
				end
				if now - e.seenAt > (if e.info.boss then 1e9 else 9) then
					e.state = Brain.CURIOUS
					e.aware = 0.6
					e.seenAt = now
					world.bark(e, "lost")
				elseif e.info.boss and arrived and world.targets[1] then
					e.lastX, e.lastZ = world.targets[1].pos.X, world.targets[1].pos.Z
				end
			end
		end

		for _, other in list do
			if other.id > e.id then
				local dx, dz = other.x - e.x, other.z - e.z
				local d2 = dx * dx + dz * dz
				if d2 < 12 and d2 > 0.01 then
					local d = math.sqrt(d2)
					local push = (3.46 - d) * 0.5
					step(map, e, -dx / d * push, -dz / d * push)
					step(map, other, dx / d * push, dz / d * push)
				end
			end
		end
	end
end

-- Ten bytes per enemy keeps a full level far below the 1000 byte limit of unreliable events.
function Brain.snapshot(list: { Enemy }): buffer
	local b = buffer.create(1 + #list * 10)
	buffer.writeu8(b, 0, #list)
	for i, e in list do
		local o = 1 + (i - 1) * 10
		buffer.writeu8(b, o, e.id)
		buffer.writeu8(b, o + 1, e.kind)
		buffer.writei16(b, o + 2, math.round(e.x * 20))
		buffer.writei16(b, o + 4, math.round(e.z * 20))
		buffer.writeu8(b, o + 6, math.floor(e.yaw % (math.pi * 2) / (math.pi * 2) * 255.9))
		buffer.writeu8(b, o + 7, e.state + (if e.windup then 16 else 0))
		buffer.writeu8(b, o + 8, math.floor(e.aware * 255))
		buffer.writeu8(b, o + 9, math.ceil(math.max(0, e.hp) / e.max * 255))
	end
	return b
end

return Brain
