--!strict
-- Passes of the shop (Shared.Config.Shop, category "Passes"): asked from Roblox on every join and never saved, so a
-- refund or a trial ends by itself. A pass gives the looks of Shared.Config.Looks that name it.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.Config.Looks)
local NotificationSystem = require(script.Parent.NotificationSystem)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local Progression = require(ReplicatedStorage.Shared.Logic.Progression)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local ATTEMPTS, RETRY_SECONDS = 4, 10

local held: { [Player]: { [string]: boolean } } = {}

local PassSystem = {
	-- (player, pass id): bought just now in the game, for statistics.
	Bought = Signal.new() :: Signal.Signal<Player, string>,
}

-- Ids of the player's passes. Read-only.
function PassSystem.get(player: Player): { [string]: boolean }
	return held[player] or {}
end

-- Every look the player owns: bought ones, those of their passes and those their level brought.
function PassSystem.ownedLooks(player: Player): { [string]: boolean }
	local data = PlayerDataSystem.getData(player)
	if data == nil then
		return {}
	end
	return Looks.allOwned(data.cosmetics.owned, PassSystem.get(player), Progression.levelFor(data.company.totalXp))
end

-- What Roblox said about a pass. Without it the player takes off what came with it.
function PassSystem.set(player: Player, id: string, has: boolean)
	if player.Parent ~= Players then
		return
	end
	local passes = held[player] or {}
	held[player] = passes
	passes[id] = has
	PlayerDataSystem.update(player, "cosmetics", function(data)
		if not has then
			Looks.takeOff(data.cosmetics.worn, id)
		end
	end)
end

local function check(player: Player, product: Shop.ProductDefinition)
	if product.productId == 0 then
		-- Not on Roblox yet: only the debug hook hands it out.
		if not PassSystem.get(player)[product.id] then
			PassSystem.set(player, product.id, false)
		end
		return
	end
	for _ = 1, ATTEMPTS do
		local ok, has = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, product.productId)
		end)
		if ok then
			-- A pass bought while this was on its way stays.
			PassSystem.set(player, product.id, has or PassSystem.get(player)[product.id] == true)
			return
		end
		task.wait(RETRY_SECONDS)
	end
	-- Nobody loses what they wear because Roblox did not answer.
	warn(`[PassSystem] no answer about {product.id} for {player.UserId}`)
end

function PassSystem.init()
	PlayerDataSystem.PlayerReady:Connect(function(player: Player)
		for _, product in Shop.PRODUCTS do
			if product.grant.pass then
				task.spawn(check, player, product)
			end
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, paid: boolean)
		for _, product in Shop.PRODUCTS do
			if paid and product.grant.pass and product.productId ~= 0 and product.productId == passId then
				PassSystem.set(player, product.id, true)
				PassSystem.Bought:Fire(player, product.id)
				NotificationSystem.notify(
					player,
					"Success",
					`Thank you! {product.displayName}: press "Put it all on" in the shop to wear it.`
				)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		held[player] = nil
	end)
end

return PassSystem
