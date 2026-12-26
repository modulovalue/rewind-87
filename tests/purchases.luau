-- Run with: lune run tests/purchases. Runs Save.luau and Store.luau against a stand-in for Roblox.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
for _, folder in { "src/client", "src/server", "src/shared" } do
	for _, file in fs.readDir(folder) do
		luau.compile(fs.readFile(folder .. "/" .. file)) -- Fails on anything that does not compile.
	end
end

local disk, online, writes = {}, true, 0
local store = {
	GetAsync = function(_, key) assert(online, "offline") return disk[key] end,
	SetAsync = function(_, key, value)
		assert(online, "offline")
		writes += 1
		local copy = table.clone(value)
		copy.receipts, copy.owned = table.clone(value.receipts), table.clone(value.owned)
		disk[key] = copy
	end,
}
local ownsPass, finished = false, nil
local market = {
	UserOwnsGamePassAsync = function() return ownsPass end,
	PromptGamePassPurchaseFinished = { Connect = function(_, f) finished = f end },
}
local present = {}
local Decision = { NotProcessedYet = "later", PurchaseGranted = "granted" }
local Products = luau.load(fs.readFile("src/shared/Products.luau"))()
local services = {
	DataStoreService = { GetDataStore = function() return store end }, MarketplaceService = market,
	Players = { GetPlayerByUserId = function(_, id) return present[id] end },
	ReplicatedStorage = { Shared = { Products = "Products" } },
}
local modules = { Products = Products }
local function load(name)
	modules[name] = luau.load(fs.readFile("src/server/" .. name .. ".luau"), { debugName = name, injectGlobals = true, environment = {
		game = { GetService = function(_, n) return services[n] end }, Enum = { ProductPurchaseDecision = Decision },
		script = { Parent = { Save = "Save" } }, require = function(key) return modules[key] end,
	} })()
	return modules[name]
end
local Save, Store = load("Save"), load("Store")
local function join(id)
	local p = { UserId = id, attributes = {} }
	function p:SetAttribute(k, v) self.attributes[k] = v end
	function p:GetAttribute(k) return self.attributes[k] end
	present[id] = p
	Save.load(p)
	return p
end
local updates = 0
Store.start(function() updates += 1 end)
local id = {}
for _, item in Products do assert(item.id ~= 0, item.key .. " has no id") id[item.key] = item.id end
local function buy(player, key, receipt) return market.ProcessReceipt({ PlayerId = player.UserId, ProductId = id[key], PurchaseId = receipt }) end

local a = join(1)
assert(buy(a, "coins-1000", "r1") == "granted" and Save.get(a).coins == 1000 and disk.p1.coins == 1000, "first purchase")
assert(buy(a, "coins-1000", "r1") == "granted" and Save.get(a).coins == 1000, "the same receipt never pays twice")
assert(buy(a, "coins-5000", "r2") == "granted" and Save.get(a).coins == 6000, "second product")
online = false
assert(buy(a, "coins-1000", "r3") == "later", "not confirmed while saving fails")
online = true
assert(buy(a, "coins-1000", "r3") == "granted" and Save.get(a).coins == 7000 and disk.p1.coins == 7000, "paid once after the retry")
assert(market.ProcessReceipt({ PlayerId = 99, ProductId = id["coins-1000"], PurchaseId = "x" }) == "later", "player gone")
assert(market.ProcessReceipt({ PlayerId = 1, ProductId = 5, PurchaseId = "y" }) == "later", "unknown product")
Save.release(a)
local again = join(1)
assert(Save.get(again).coins == 7000 and buy(again, "coins-1000", "r3") == "granted" and Save.get(again).coins == 7000, "remembered after rejoining")
online = false
local b = join(2)
online = true
assert(buy(b, "coins-1000", "r9") == "later" and disk.p2 == nil, "no purchase on top of a failed load")
disk.p3 = { coins = 40, level = 4, owned = {}, paint = "steel", tutorial = true }
local old = join(3)
assert(buy(old, "coins-1000", "r10") == "granted" and Save.get(old).coins == 1040 and Save.get(old).level == 4, "saves from before the shop")
assert(Store.coins(b, 50) == 50, "normal coins")
finished(b, id["directors-cut"], false)
assert(not b:GetAttribute("Director"), "cancelled pass")
finished(b, id["directors-cut"], true)
assert(Store.coins(b, 50) == 100 and updates > 0, "pass doubles coins")
ownsPass = true
local c = join(4)
Store.check(c)
assert(c:GetAttribute("Director"), "pass recognised on joining")
print("PURCHASES PASSED")
