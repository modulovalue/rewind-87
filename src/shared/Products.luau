--!strict
-- Things sold for Robux. An id of 0 hides the item, so nothing is for sale until it exists on Roblox.
-- No random rewards, nothing needed to finish the game.
export type Item = { id: number, key: string, name: string, coins: number?, pass: boolean }
local items: { Item } = {
	{ id = 0, key = "directors-cut", name = "DIRECTOR'S CUT  /  2x COINS + GOLDEN ECHO", pass = true },
	{ id = 0, key = "coins-1000", name = "1,000 COINS", coins = 1000, pass = false },
	{ id = 0, key = "coins-5000", name = "5,000 COINS", coins = 5000, pass = false },
}
return items
