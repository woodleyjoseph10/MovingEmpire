--!strict
-- Robux purchases (Shared.Config.Shop). Roblox calls ProcessReceipt for every paid product; it hears "granted" only
-- after the goods AND the purchase number are in the saved profile, both written in the same step. If the save does
-- not succeed Roblox asks again later, and the remembered number keeps it from paying out twice.
-- Also runs what the boosts and tows do: XP for a job, and how many tows are left.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local EconomySystem = require(script.Parent.EconomySystem)
local Looks = require(ReplicatedStorage.Shared.Config.Looks)
local NotificationSystem = require(script.Parent.NotificationSystem)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local Receipts = require(ServerScriptService.Server.Logic.Receipts)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local BOOST_TICK_SECONDS = 1

local ShopSystem = {
	-- (player, product id, safely saved), once per paid receipt: for statistics.
	Answered = Signal.new() :: Signal.Signal<Player, string, boolean>,
}

-- Gives the goods and remembers the purchase. No yields in here: nothing may be saved in between.
local function grant(player: Player, product: Shop.ProductDefinition, purchaseId: string): boolean
	local goods = product.grant
	if goods.money then
		local result = EconomySystem.grant(player, goods.money, `shop:{product.id}`)
		if not result.ok then
			warn(`[ShopSystem] {product.id} for {player.UserId} not granted: {result.err}`)
			return false
		end
	end
	local look = Looks.get(goods.look)
	local ok = PlayerDataSystem.update(player, "purchases", function(data)
		local purchases = data.purchases
		if look then
			data.cosmetics.owned[look.id] = true
			data.cosmetics.worn[look.slot] = look.id
		end
		purchases.boostSeconds =
			math.min(purchases.boostSeconds + (goods.boostMinutes or 0) * 60, Shop.MAX_BOOST_SECONDS)
		purchases.tows = math.min(purchases.tows + (goods.tows or 0), Shop.MAX_TOWS)
		Receipts.add(purchases.receipts, purchaseId)
	end)
	if ok and look then
		PlayerDataSystem.update(player, "cosmetics", function() end) -- only tells the others
	end
	return ok
end

-- Handles one paid receipt; true once it is safely saved. Yields.
function ShopSystem.process(userId: number, product: Shop.ProductDefinition, purchaseId: string): boolean
	-- Unanswered receipts arrive right after joining, before the profile is there.
	local player = Players:GetPlayerByUserId(userId)
	while player and player.Parent == Players and not PlayerDataSystem.isReady(player) do
		task.wait(0.5)
	end
	local data = player and PlayerDataSystem.getData(player)
	if player == nil or data == nil then
		return false
	end
	local isNew = not Receipts.has(data.purchases.receipts, purchaseId)
	if isNew then
		if not grant(player, product, purchaseId) then
			ShopSystem.Answered:Fire(player, product.id, false)
			return false
		end
		NotificationSystem.notify(player, "Success", `Thank you! {product.displayName}: {product.details[1]}.`)
	end
	local saved = PlayerDataSystem.saveUntil(player, function(stored)
		return Receipts.has(stored.purchases.receipts, purchaseId)
	end)
	if isNew then
		ShopSystem.Answered:Fire(player, product.id, saved)
	end
	return saved
end

-- Job XP including a running boost.
function ShopSystem.boostXp(player: Player, xp: number): number
	local data = PlayerDataSystem.getData(player)
	if data and data.purchases.boostSeconds > 0 then
		return math.floor(xp * (1 + Shop.XP_BOOST) + 0.5)
	end
	return xp
end

function ShopSystem.getTows(player: Player): number
	local data = PlayerDataSystem.getData(player)
	return if data then data.purchases.tows else 0
end

-- Uses one bought tow. False when there is none.
function ShopSystem.useTow(player: Player): boolean
	return ShopSystem.getTows(player) > 0
		and PlayerDataSystem.update(player, "purchases", function(data)
			data.purchases.tows -= 1
		end)
end

-- Tells the client when its boost ends (server time), for the countdown on the main screen.
local function showBoost(player: Player)
	local data = PlayerDataSystem.getData(player)
	local left = if data then data.purchases.boostSeconds else 0
	player:SetAttribute("BoostEndsAt", if left > 0 then Workspace:GetServerTimeNow() + left else nil)
end

function ShopSystem.init()
	MarketplaceService.ProcessReceipt = function(receipt: { [string]: any }): Enum.ProductPurchaseDecision
		local product = Shop.byProductId(receipt.ProductId)
		if product == nil then
			warn(`[ShopSystem] receipt for unknown product {receipt.ProductId}`)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		return if ShopSystem.process(receipt.PlayerId, product, tostring(receipt.PurchaseId))
			then Enum.ProductPurchaseDecision.PurchaseGranted
			else Enum.ProductPurchaseDecision.NotProcessedYet
	end
	PlayerDataSystem.PlayerReady:Connect(showBoost)
	PlayerDataSystem.DataChanged:Connect(function(player: Player, section: string)
		if section == "purchases" then
			showBoost(player)
		end
	end)
end

-- Boosts count minutes of play, so the time left goes down only while the player is here.
function ShopSystem.start()
	while true do
		local passed = task.wait(BOOST_TICK_SECONDS)
		for _, player in Players:GetPlayers() do
			local data = PlayerDataSystem.getData(player)
			if data and data.purchases.boostSeconds > 0 then
				-- Written directly: the client counts down on its own, so nothing has to be sent every second.
				data.purchases.boostSeconds = math.max(0, data.purchases.boostSeconds - passed)
				if data.purchases.boostSeconds == 0 then
					showBoost(player)
					NotificationSystem.notify(player, "Info", "Your XP boost has ended.")
				end
			end
		end
	end
end

return ShopSystem
