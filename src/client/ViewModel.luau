--!strict
-- First-person arms and weapons, assembled from blocks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local ViewModel = {}
local rgb = Color3.fromRGB
local V, C = Vector3.new, CFrame.new

type Piece = { size: Vector3, at: CFrame, color: Color3?, material: Enum.Material? } -- no color means paint
local BLACK, WOOD, STEEL = rgb(18, 20, 24), rgb(112, 70, 38), rgb(120, 128, 138)

-- Barrels point along -Z. The grip sits at the origin.
local shapes: { [string]: { Piece } } = {
	pistol = {
		{ size = V(0.2, 0.26, 1.25), at = C(0, 0.3, -0.35) },
		{ size = V(0.17, 0.62, 0.3), at = C(0, -0.05, 0.12) * CFrame.Angles(0.22, 0, 0), color = BLACK },
		{ size = V(0.05, 0.08, 0.06), at = C(0, 0.47, -0.9), color = rgb(255, 73, 46), material = Enum.Material.Neon },
	},
	whisper = {
		{ size = V(0.17, 0.22, 0.95), at = C(0, 0.3, -0.25) },
		{ size = V(0.24, 0.24, 1.15), at = C(0, 0.3, -1.25), color = BLACK },
		{ size = V(0.15, 0.6, 0.28), at = C(0, -0.05, 0.1) * CFrame.Angles(0.25, 0, 0), color = WOOD },
	},
	pump = {
		{ size = V(0.2, 0.2, 2.6), at = C(0, 0.36, -1.35), color = STEEL },
		{ size = V(0.3, 0.26, 0.85), at = C(0, 0.16, -1.45), color = WOOD },
		{ size = V(0.26, 0.42, 1), at = C(0, 0.26, -0.2) },
		{ size = V(0.24, 0.46, 1.1), at = C(0, 0, 0.75) * CFrame.Angles(-0.16, 0, 0), color = WOOD },
	},
	smg = {
		{ size = V(0.26, 0.36, 1.35), at = C(0, 0.28, -0.4) },
		{ size = V(0.13, 0.13, 0.65), at = C(0, 0.3, -1.35), color = BLACK },
		{ size = V(0.17, 1, 0.3), at = C(0, -0.35, -0.68) * CFrame.Angles(-0.2, 0, 0), color = BLACK },
		{ size = V(0.17, 0.52, 0.26), at = C(0, -0.08, 0.15) * CFrame.Angles(0.25, 0, 0), color = BLACK },
		{ size = V(0.08, 0.08, 0.9), at = C(0, 0.34, 0.6), color = STEEL },
	},
	rifle = {
		{ size = V(0.26, 0.4, 1.5), at = C(0, 0.26, -0.3) },
		{ size = V(0.3, 0.3, 1.1), at = C(0, 0.3, -1.5), color = BLACK },
		{ size = V(0.11, 0.11, 0.9), at = C(0, 0.32, -2.4), color = STEEL },
		{ size = V(0.18, 0.8, 0.36), at = C(0, -0.25, -0.55) * CFrame.Angles(-0.28, 0, 0), color = BLACK },
		{ size = V(0.2, 0.42, 0.95), at = C(0, 0.14, 0.95), color = BLACK },
		{ size = V(0.1, 0.24, 0.5), at = C(0, 0.58, -0.3), color = BLACK },
	},
	lynx = {
		{ size = V(0.26, 0.36, 1.7), at = C(0, 0.24, -0.3) },
		{ size = V(0.13, 0.13, 2.3), at = C(0, 0.32, -2.2), color = STEEL },
		{ size = V(0.24, 0.24, 1), at = C(0, 0.66, -0.35), color = BLACK },
		{ size = V(0.18, 0.18, 0.04), at = C(0, 0.66, 0.17), color = rgb(119, 247, 226), material = Enum.Material.Neon },
		{ size = V(0.24, 0.5, 1.2), at = C(0, 0.06, 1), color = WOOD },
	},
}

local folder = Instance.new("Folder")
folder.Name = "ViewModel"
ViewModel.folder = folder

local function block(size: Vector3, color: Color3, material: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.Color, p.Material = size, color, material or Enum.Material.SmoothPlastic
	p.Parent = folder
	return p
end

local gun: { { part: BasePart, at: CFrame, paint: boolean } } = {}
local sleeveR, handR = block(V(0.42, 0.42, 1.7), rgb(196, 186, 170), Enum.Material.SmoothPlastic), block(V(0.36, 0.36, 0.5), rgb(134, 82, 52))
local sleeveL, handL = block(V(0.42, 0.42, 1.7), rgb(196, 186, 170), Enum.Material.SmoothPlastic), block(V(0.36, 0.36, 0.5), rgb(134, 82, 52))
local watch = block(V(0.46, 0.14, 0.3), rgb(214, 168, 62), Enum.Material.Metal)
local flash = block(V(0.5, 0.5, 0.5), rgb(255, 214, 120), Enum.Material.Neon)
flash.Shape = Enum.PartType.Ball
local flashLight = Instance.new("PointLight")
flashLight.Color, flashLight.Range, flashLight.Brightness, flashLight.Enabled = rgb(255, 190, 100), 22, 4, false
flashLight.Parent = flash
flash.Transparency = 1

ViewModel.current = "pistol"
local muzzle = C()
local two = false
local kick, flashFor, swapT, reloadT, reloadLength, punchT = 0, 0, 0, 0, 1, 0
local punchLeft = false
local aimBlend, sprintBlend, sway = 0, 0, Vector2.zero
local bob = 0

function ViewModel.equip(id: string, paint: Color3)
	for _, g in gun do
		g.part:Destroy()
	end
	table.clear(gun)
	ViewModel.current = id
	local front = 0
	for _, piece in shapes[id] do
		table.insert(gun, { part = block(piece.size, piece.color or paint, piece.material or Enum.Material.Metal), at = piece.at, paint = piece.color == nil })
		front = math.min(front, piece.at.Z - piece.size.Z / 2)
	end
	muzzle = C(0, 0.32, front - 0.2)
	two = id ~= "pistol" and id ~= "whisper"
	swapT = 1
end

function ViewModel.shoot()
	local weapon = Weapons.byId[ViewModel.current]
	kick = math.min(1.6, kick + 0.4 + weapon.recoil * 0.13)
	flashFor = if weapon.silent then 0 else 0.045
end
function ViewModel.reload(length: number)
	reloadT, reloadLength = 1, length
end
function ViewModel.punch()
	punchT = 1
	punchLeft = not punchLeft
end
function ViewModel.muzzle(): Vector3
	return flash.Position
end

function ViewModel.update(dt: number, camera: CFrame, aiming: boolean, sprinting: boolean, speed: number, look: Vector2, hidden: boolean, scene: number?, variant: number?)
	folder.Parent = if hidden then nil else workspace.CurrentCamera
	if hidden then
		return
	end
	local b = 1 - math.exp(-14 * dt)
	aimBlend += ((if aiming then 1 else 0) - aimBlend) * b
	sprintBlend += ((if sprinting then 1 else 0) - sprintBlend) * b
	sway = sway:Lerp(look * 0.004, b)
	kick = math.max(0, kick - dt * (4 + kick * 5))
	swapT = math.max(0, swapT - dt * 4)
	reloadT = math.max(0, reloadT - dt / reloadLength)
	punchT = math.max(0, punchT - dt * 3.4)
	flashFor -= dt
	bob += speed * dt * 0.62
	local walk = math.clamp(speed / 20, 0, 1) * (1 - aimBlend * 0.85)
	local sights = if ViewModel.current == "lynx" then 0.66 elseif ViewModel.current == "rifle" then 0.72 else 0.5
	local hip, aim = V(0.85, -1, -1.95), V(0, -sights, -1.25)
	local at = hip:Lerp(aim, aimBlend) + V(math.sin(bob) * 0.06, math.abs(math.cos(bob)) * 0.06, 0) * walk
	local dip = math.sin(reloadT * math.pi)
	local base = camera
		* C(at + V(-sway.X, sway.Y, 0))
		* C(0, -swapT * 1.1 - dip * 0.55, kick * 0.28)
		* CFrame.Angles(kick * 0.16 - sprintBlend * 0.35 - swapT * 0.7 - dip * 0.6, sprintBlend * 0.7 + sway.X, dip * 0.5 - sway.X * 1.5)
	local right = base * C(0, -0.12, 0.2)
	local left = if two then base * C(-0.08, 0.05, -1.35) else base * C(-0.2, -0.16, 0.18)
	local armR = CFrame.lookAt(right.Position, (camera * C(1.15, -1.75, 0.7)).Position)
	local armL = CFrame.lookAt(left.Position, (camera * C(-1.05, -1.7, 0.5)).Position)

	local showGun = true
	if scene then
		showGun = false
		local t = scene
		local function reach(from: number, peak: number, to: number): number
			if t < from or t > to then
				return 0
			end
			return if t < peak then (t - from) / (peak - from) else 1 - (t - peak) / (to - peak)
		end
		local l, r
		if variant == 1 then
			local hold = math.clamp(t * 5, 0, 1)
			l = V(-0.9 + 0.75 * hold, -0.7 + 0.45 * hold, -2.1)
			r = V(0.9 - 0.75 * hold, -0.8 + 0.35 * hold, -1.9)
		elseif variant == 2 then
			local up = math.clamp(t * 4, 0, 1)
			local down = math.clamp((t - 0.48) * 8, 0, 1)
			l = V(-0.6, -0.8 + 0.9 * up - 1.6 * down, -2.2)
			r = V(0.6, -0.8 + 0.9 * up - 1.6 * down, -2.2)
		else
			local a, c, d = reach(0.02, 0.16, 0.3), reach(0.28, 0.42, 0.56), reach(0.56, 0.74, 0.98)
			l = V(-0.7 + 0.6 * a, -0.75 + 0.55 * a, -1.3 - 1.6 * a)
			r = V(0.7 - 0.6 * math.max(c, d), -0.75 + 0.5 * c + 0.95 * d, -1.3 - 1.6 * math.max(c, d))
		end
		armL = CFrame.lookAt((camera * C(l)).Position, (camera * C(-1.1, -1.7, 0.6)).Position)
		armR = CFrame.lookAt((camera * C(r)).Position, (camera * C(1.1, -1.7, 0.6)).Position)
	elseif punchT > 0 then
		local p = math.sin(punchT * math.pi)
		local fist = camera * C(V(-0.75 + 0.6 * p, -0.75 + 0.5 * p, -1.1 - 1.7 * p))
		armL = CFrame.lookAt(fist.Position, (camera * C(-1.1, -1.7, 0.6)).Position)
	end
	handR.CFrame, sleeveR.CFrame = armR, armR * C(0, 0, -1)
	handL.CFrame, sleeveL.CFrame = armL, armL * C(0, 0, -1)
	watch.CFrame = armL * C(0, 0.18, -0.4)
	for _, g in gun do
		g.part.CFrame = base * g.at
		g.part.Transparency = if showGun then 0 else 1
	end
	flash.CFrame = base * muzzle
	flash.Transparency = if flashFor > 0 and showGun then 0.1 else 1
	flashLight.Enabled = flashFor > 0
end

return ViewModel
