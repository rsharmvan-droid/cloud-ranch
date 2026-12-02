--[[
	Monetization: game passes and developer products.

	Game pass and product IDs go in Shared/Config. Purchases in Studio are
	test purchases and never charge real Robux.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)

local Monetization = {}

local owned = {} -- owned[player][passName] = true

function Monetization.loadPasses(player: Player)
	owned[player] = owned[player] or {}
	for name, pass in Config.GamePasses do
		if RunService:IsStudio() and Config.StudioGiveAllPasses then
			owned[player][name] = true
		elseif pass.id and pass.id > 0 then
			local ok, has = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
			end)
			if ok and has then
				owned[player][name] = true
			end
		end
	end
end

function Monetization.owns(player: Player, passName: string): boolean
	local list = owned[player]
	return list ~= nil and list[passName] == true
end

function Monetization.forget(player: Player)
	owned[player] = nil
end

--[[
	callbacks.onPassChanged(player)                        after a pass purchase
	callbacks.grantProduct(player, data, productName) -> boolean
]]
function Monetization.init(callbacks)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for name, pass in Config.GamePasses do
			if pass.id == passId then
				owned[player] = owned[player] or {}
				owned[player][name] = true
				callbacks.onPassChanged(player, name)
			end
		end
	end)

	MarketplaceService.ProcessReceipt = function(receipt)
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local data = DataService.get(player)
		if not data then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		-- Already granted (Roblox can send the same receipt again).
		if table.find(data.receipts, receipt.PurchaseId) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end

		local productName = nil
		for name, product in Config.DevProducts do
			if product.id == receipt.ProductId then
				productName = name
			end
		end
		if not productName then
			warn("[Monetization] Unknown product id " .. tostring(receipt.ProductId))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local ok, granted = pcall(callbacks.grantProduct, player, data, productName)
		if not ok or not granted then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		table.insert(data.receipts, receipt.PurchaseId)
		while #data.receipts > 50 do
			table.remove(data.receipts, 1)
		end
		task.spawn(DataService.save, player)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
end

return Monetization
