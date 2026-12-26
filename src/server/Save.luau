--!strict
local DataStoreService = game:GetService("DataStoreService")

export type Data = { coins: number, level: number, owned: { [string]: boolean }, paint: string, tutorial: boolean, receipts: { string } }

local Save = {}
local data: { [Player]: Data } = {}
local loaded: { [Player]: boolean } = {}

local ok, store = pcall(function()
	return DataStoreService:GetDataStore("killtape-v1")
end)

function Save.load(player: Player): Data
	local fresh: Data = { coins = 0, level = 1, owned = {}, paint = "steel", tutorial = false, receipts = {} }
	if ok then
		local success, saved = pcall(function()
			return store:GetAsync("p" .. player.UserId)
		end)
		loaded[player] = success
		if success and type(saved) == "table" then
			for key, value in saved do
				(fresh :: any)[key] = value
			end
		end
	end
	data[player] = fresh
	return fresh
end

function Save.get(player: Player): Data?
	return data[player]
end

-- Never writes after a failed load, so a hiccup cannot erase progress.
function Save.store(player: Player): boolean
	local current = data[player]
	if current and loaded[player] then
		return (pcall(function()
			store:SetAsync("p" .. player.UserId, current)
		end))
	end
	return false
end

-- Credits a purchase once. True when the coins are safely stored.
function Save.receipt(player: Player, id: string, coins: number): boolean
	local current = data[player]
	if not current or not loaded[player] then
		return false
	end
	if not table.find(current.receipts, id) then
		table.insert(current.receipts, id)
		current.coins += coins
		if #current.receipts > 50 then
			table.remove(current.receipts, 1)
		end
	end
	-- After a failed save the receipt stays noted, so the retry only saves again.
	return Save.store(player)
end

function Save.release(player: Player)
	Save.store(player)
	data[player] = nil
	loaded[player] = nil
end

return Save
