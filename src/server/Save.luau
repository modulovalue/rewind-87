--!strict
local DataStoreService = game:GetService("DataStoreService")

export type Data = { coins: number, level: number, owned: { [string]: boolean }, paint: string, tutorial: boolean }

local Save = {}
local data: { [Player]: Data } = {}
local loaded: { [Player]: boolean } = {}

local ok, store = pcall(function()
	return DataStoreService:GetDataStore("killtape-v1")
end)

function Save.load(player: Player): Data
	local fresh: Data = { coins = 0, level = 1, owned = {}, paint = "steel", tutorial = false }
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
function Save.store(player: Player)
	local current = data[player]
	if current and loaded[player] then
		pcall(function()
			store:SetAsync("p" .. player.UserId, current)
		end)
	end
end

function Save.release(player: Player)
	Save.store(player)
	data[player] = nil
	loaded[player] = nil
end

return Save
