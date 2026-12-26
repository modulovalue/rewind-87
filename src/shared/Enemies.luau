--!strict
export type Kind = {
	name: string, hp: number, speed: number, range: number, damage: number, rate: number,
	burst: number, pellets: number, spread: number, armor: boolean, scale: number, coins: number, boss: boolean,
	body: Color3, accent: Color3,
}
local rgb = Color3.fromRGB

-- The order is the wire format of the snapshots. Append only.
local kinds: { Kind } = {
	{ name = "GUARD", hp = 65, speed = 11, range = 65, damage = 9, rate = 0.9, burst = 1, pellets = 1, spread = 2.5, armor = false, scale = 1, coins = 10, boss = false, body = rgb(66, 104, 140), accent = rgb(119, 247, 226) },
	{ name = "BRAWLER", hp = 55, speed = 19, range = 5, damage = 18, rate = 0.9, burst = 1, pellets = 0, spread = 0, armor = false, scale = 1, coins = 10, boss = false, body = rgb(198, 66, 58), accent = rgb(255, 180, 90) },
	{ name = "ENFORCER", hp = 230, speed = 7.5, range = 55, damage = 7, rate = 0.45, burst = 6, pellets = 1, spread = 5, armor = true, scale = 1.18, coins = 30, boss = false, body = rgb(70, 74, 92), accent = rgb(255, 73, 46) },
	{ name = "BREACHER", hp = 100, speed = 13, range = 28, damage = 6, rate = 0.6, burst = 1, pellets = 5, spread = 7, armor = false, scale = 1.05, coins = 20, boss = false, body = rgb(164, 128, 62), accent = rgb(255, 210, 90) },
	{ name = "UWE DORN / GATEKEEPER", hp = 1100, speed = 14, range = 32, damage = 7, rate = 0.7, burst = 1, pellets = 7, spread = 8, armor = true, scale = 1.25, coins = 250, boss = true, body = rgb(48, 74, 62), accent = rgb(255, 210, 90) },
	{ name = "BRUNO MAAS / FOREMAN", hp = 1600, speed = 12, range = 70, damage = 7, rate = 0.6, burst = 9, pellets = 1, spread = 5, armor = true, scale = 1.35, coins = 400, boss = true, body = rgb(168, 96, 32), accent = rgb(255, 73, 46) },
}
local byChar: { [string]: number } = { e = 1, r = 2, h = 3, s = 4, U = 5, B = 6 }
return { kinds = kinds, byChar = byChar }
