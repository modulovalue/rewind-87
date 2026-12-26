--!strict
export type Weapon = {
	id: string,
	name: string,
	damage: number,
	head: number,
	rate: number, -- shots per second
	mag: number,
	reload: number,
	spread: number, -- degrees
	pellets: number,
	recoil: number,
	range: number,
	auto: boolean,
	silent: boolean,
	zoom: number, -- field of view while aiming
	level: number?, -- unlocked when this level is reached
	price: number?,
	pitch: number,
}

local list: { Weapon } = {
	{ id = "pistol", name = "K-9 PISTOL", damage = 24, head = 2.5, rate = 5, mag = 12, reload = 1.1, spread = 0.7, pellets = 1, recoil = 1.1, range = 220, auto = false, silent = false, zoom = 52, level = 1, pitch = 2.1 },
	{ id = "whisper", name = "WHISPER .22", damage = 22, head = 4, rate = 3.5, mag = 9, reload = 1.2, spread = 0.4, pellets = 1, recoil = 0.6, range = 180, auto = false, silent = true, zoom = 48, level = 3, pitch = 3.6 },
	{ id = "pump", name = "DOCKHAND PUMP", damage = 15, head = 1.5, rate = 1.1, mag = 6, reload = 2, spread = 4.2, pellets = 8, recoil = 5.5, range = 70, auto = false, silent = false, zoom = 60, level = 6, pitch = 1.15 },
	{ id = "smg", name = "FOREMAN SMG", damage = 15, head = 2, rate = 12, mag = 30, reload = 1.6, spread = 1.9, pellets = 1, recoil = 0.75, range = 150, auto = true, silent = false, zoom = 54, level = 9, pitch = 2.6 },
	{ id = "rifle", name = "CLOVER RIFLE", damage = 30, head = 2.2, rate = 7, mag = 24, reload = 1.9, spread = 0.8, pellets = 1, recoil = 1.7, range = 260, auto = true, silent = false, zoom = 38, price = 2000, pitch = 1.6 },
	{ id = "lynx", name = "LYNX SNIPER", damage = 130, head = 3, rate = 0.8, mag = 5, reload = 2.3, spread = 0.05, pellets = 1, recoil = 7, range = 400, auto = false, silent = false, zoom = 16, price = 3000, pitch = 0.9 },
}

local byId: { [string]: Weapon } = {}
for _, weapon in list do
	byId[weapon.id] = weapon
end

local paints = {
	{ id = "steel", name = "STEEL", price = 0, color = Color3.fromRGB(52, 60, 70) },
	{ id = "mint", name = "NIGHT MINT", price = 1000, color = Color3.fromRGB(88, 214, 190) },
	{ id = "tape", name = "TAPE RED", price = 1000, color = Color3.fromRGB(226, 58, 38) },
	{ id = "gold", name = "GOLD RECORD", price = 2500, color = Color3.fromRGB(232, 178, 62) },
}

return { list = list, byId = byId, paints = paints }
