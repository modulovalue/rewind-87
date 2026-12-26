-- Run with: lune run tests/music. Runs Sound.luau against a minimal stand-in for Roblox.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local beat
local made = {}
local scale = 1
local function instance(class)
	local o = { ClassName = class, Volume = 1, PlaybackSpeed = 1 }
	function o:Play() self.Playing = true end
	if class == "Sound" then table.insert(made, o) end
	return o
end
local services = {
	SoundService = {}, Debris = { AddItem = function() end },
	RunService = { Heartbeat = { Connect = function(_, f) beat = f end } },
}
local env = {
	game = { GetService = function(_, name) return services[name] end },
	workspace = { GetAttribute = function() return scale end },
	Instance = { new = instance }, task = { spawn = function(f, ...) f(...) end, delay = function() end },
}
local Sound = luau.load(fs.readFile("src/client/Sound.luau"), { debugName = "Sound", environment = env, injectGlobals = true })()
Sound.startMusic()
local by = {}
for _, s in made do by[s.Name] = s end
local function run(seconds) for _ = 1, seconds * 60 do beat(1 / 60) end end
local function only(name)
	for key, s in by do
		assert(if key == name then s.Volume > 0.45 else s.Volume < 0.05, name .. " expected, " .. key .. " at " .. s.Volume)
	end
end
assert(by.calm and by.fight and by.boss and by.calm.Playing and by.calm.Looped, "three looping tracks")
run(3) only("calm")
Sound.intensity = 1 run(3) only("fight")
Sound.intensity = 0 run(3) only("fight")
run(6) only("calm")
Sound.boss = true run(3) only("boss")
scale = 0.32 run(1) assert(math.abs(by.boss.PlaybackSpeed - 0.72) < 0.01, "drags in slow motion")
scale = 1 run(1) assert(by.boss.PlaybackSpeed > 0.99, "returns to normal speed")
print("MUSIC PASSED")
