--!strict
-- Only uses sounds that ship with Roblox. Put uploaded asset ids into MUSIC to replace the built-in beat.
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local Sound = {}
local MUSIC: { string } = {} -- for example "rbxassetid://123"

local BANG = "rbxasset://sounds/impact_explosion_03.mp3"
local THUD = "rbxasset://sounds/action_jump_land.mp3"
local WHOOSH = "rbxasset://sounds/action_jump.mp3"
local RUSTLE = "rbxasset://sounds/action_get_up.mp3"
local TICK = "rbxasset://sounds/volume_slider.ogg"
local OUCH = "rbxasset://sounds/ouch.ogg"
local OOF = "rbxasset://sounds/oof.ogg"

local group = Instance.new("SoundGroup")
group.Name = "Effects"
group.Parent = SoundService
local musicGroup = Instance.new("SoundGroup")
musicGroup.Name = "Music"
musicGroup.Volume = 0.55
musicGroup.Parent = SoundService
local low = Instance.new("EqualizerSoundEffect")
low.LowGain, low.MidGain, low.HighGain = 8, -6, -30
low.Parent = musicGroup

local function play(id: string, volume: number, speed: number, length: number?, at: BasePart?, target: SoundGroup?)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.RollOffMaxDistance = 260
	s.RollOffMinDistance = 14
	s.SoundGroup = target or group
	s.Parent = at or SoundService
	s:Play()
	Debris:AddItem(s, length or 3)
end

function Sound.shot(pitch: number, silent: boolean, at: BasePart?)
	local wobble = 0.95 + math.random() * 0.1
	if silent then
		play(WHOOSH, 0.5, 3.4 * wobble, 0.3, at)
		play(THUD, 0.35, 3 * wobble, 0.3, at)
	else
		play(BANG, 0.85, pitch * wobble, 0.55, at)
		play(THUD, 0.9, 0.9 * wobble, 0.4, at)
	end
end
function Sound.thud(volume: number, at: BasePart?)
	play(THUD, volume, 0.5 + math.random() * 0.1, 1, at)
	play(BANG, volume * 0.35, 0.8, 0.5, at)
end
function Sound.whoosh(speed: number)
	play(WHOOSH, 0.7, speed, 1.5)
end
function Sound.reload()
	play(RUSTLE, 0.5, 1.9, 1)
	task.delay(0.4, play, TICK, 0.5, 2.4, 0.4)
end
function Sound.tick(speed: number)
	play(TICK, 0.5, speed, 0.5)
end
function Sound.voice(id: number, at: BasePart?)
	play(if id % 2 == 0 then OUCH else OOF, 0.55, 0.62 + (id * 7 % 5) * 0.07, 1, at)
end

-- A slow bass pattern in D minor. It tightens in fights and drags in slow motion.
local BASS = { 1, 0, 1, 0, 0, 1, 0, 1.189, 1, 0, 1, 0, 0.891, 0, 0.794, 0 }
local TENSE = { 1, 1, 0, 1, 1, 0, 1.189, 1, 1, 1, 0, 1, 0.891, 0.891, 0.794, 0.841 }
Sound.intensity = 0
Sound.quiet = false

function Sound.startMusic()
	if MUSIC[1] then
		task.spawn(function()
			local i = 0
			while true do
				local track = Instance.new("Sound")
				track.SoundId = MUSIC[i % #MUSIC + 1]
				track.Volume = 0.5
				track.Parent = SoundService
				track:Play()
				track.Ended:Wait()
				track:Destroy()
				i += 1
			end
		end)
		return
	end
	local step, wait = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		wait -= dt * (workspace:GetAttribute("TimeScale") == 1 and 1 or 0.5)
		if wait > 0 then
			return
		end
		local tense = Sound.intensity > 0.5
		wait += if tense then 0.135 else 0.19
		local i = step % 16 + 1
		local bar = math.floor(step / 16) % 4
		step += 1
		if Sound.quiet then
			return
		end
		local note = (if tense then TENSE else BASS)[i]
		if note > 0 then
			local shift = if bar == 2 then 0.794 elseif bar == 3 then 0.891 else 1
			play(TICK, if tense then 1.6 else 1.1, 0.21 * note * shift, 0.5, nil, musicGroup)
		end
		if i % 4 == 1 and (tense or i == 1 or i == 9) then
			play(THUD, 1.5, 0.42, 0.6, nil, musicGroup)
		end
	end)
end

return Sound
