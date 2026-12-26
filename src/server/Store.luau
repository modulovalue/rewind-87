--!strict
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Products = require(ReplicatedStorage.Shared.Products)
local Save = require(script.Parent.Save)

local Store = {}

local pass: Products.Item? = nil
local coinsById: { [number]: number } = {}
for _, item in Products do
	if item.id ~= 0 then
		if item.pass then
			pass = item
		elseif item.coins then
			coinsById[item.id] = item.coins
		end
	end
end

function Store.check(player: Player)
	local item = pass
	if item then
		local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, item.id)
		if ok and owns then
			player:SetAttribute("Director", true)
		end
	end
end

function Store.coins(player: Player, amount: number): number
	return if player:GetAttribute("Director") then amount * 2 else amount
end

function Store.start(changed: (Player) -> ())
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, bought)
		if bought and pass and id == pass.id then
			player:SetAttribute("Director", true)
			changed(player)
		end
	end)
	MarketplaceService.ProcessReceipt = function(receipt)
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		local coins = coinsById[receipt.ProductId]
		if not player or not coins then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		-- Only confirmed once saved. Roblox asks again otherwise, and a receipt never pays out twice.
		if not Save.receipt(player, receipt.PurchaseId, coins) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		changed(player)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
end

return Store
