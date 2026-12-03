-- The Robux purchases, Developer Products all: Roblox's ProcessReceipt adds a gem pack's gems (Config.Gems.Packs) or
-- gives what a pass product buys (Config.Pass.Products and Skips, Shared.Pass.buy) to the buyer's data once and saves it. Every
-- server takes receipts, a match's too: Roblox asks again on the next server the player is on until one says it is
-- granted. A purchase is paid out once, by its PurchaseId in the data's Purchases.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Pass = require(ReplicatedStorage.Shared.Pass)
local ProfileService = require(script.Parent.ProfileService)
local TraceService = require(script.Parent.TraceService)

local GemService = {}

-- How many paid purchases a profile remembers; the oldest go first.
local KEEP = 50

local function packOf(product: number): any
	for _, pack in Config.Gems.Packs do
		if pack.Product == product then
			return pack
		end
	end
	return nil
end

local function forget(purchases: { [string]: number })
	local ids = {}
	for id in purchases do
		table.insert(ids, id)
	end
	if #ids <= KEEP then
		return
	end
	table.sort(ids, function(a, b)
		return purchases[a] < purchases[b]
	end)
	for i = 1, #ids - KEEP do
		purchases[ids[i]] = nil
	end
end

local function receipt(info: any): Enum.ProductPurchaseDecision
	local pack = packOf(info.ProductId)
	local offer = Pass.product(info.ProductId)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not (pack or offer) or not player or not ProfileService.await(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local id = tostring(info.PurchaseId)
	local back = 0
	local paid = ProfileService.update(player, function(data)
		if not data.Purchases[id] then
			if pack then
				data.Gems += pack.Gems
			else
				back = Pass.buy(data, offer)
			end
			data.Purchases[id] = os.time()
			forget(data.Purchases)
		end
		return true
	end)
	if not paid then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	ProfileService.save(player)
	if pack then
		TraceService.mark("gems.bought", { gems = pack.Gems }, player)
	else
		TraceService.mark("pass.bought", { premium = offer.Premium, levels = offer.Levels, back = back }, player)
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function GemService.start()
	MarketplaceService.ProcessReceipt = receipt
end

return GemService
