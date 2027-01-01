--!strict
-- Tells Roblox how players use the shop (Creator Hub, Analytics, Funnels and Custom events; docs/monetization/9_TELEMETRY.md).
-- What somebody looks at is the client's word (`ShopReport`) and only ever counted. What was sold comes from the receipt
-- (ShopSystem) or from Roblox's answer about a pass (PassSystem). Robux and sales per product are on Roblox's own Monetization pages
-- already, so no price is sent here. Nothing in the game depends on this, no name or id of a player is in it, Studio sends nothing.

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Net)
local PassSystem = require(script.Parent.PassSystem)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local Progression = require(ReplicatedStorage.Shared.Logic.Progression)
local Schemas = require(ReplicatedStorage.Shared.Net.Schemas)
local ServerNet = require(ServerScriptService.Server.Net.ServerNet)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local ShopStats = require(ServerScriptService.Server.Logic.ShopStats)
local ShopSystem = require(script.Parent.ShopSystem)
local Types = require(ReplicatedStorage.Shared.Types)

-- Roblox refuses names with a comma or a quotation mark.
local FUNNEL = "Shop"
local STEPS = { "Shop opened", "Price pressed", "Goods delivered" }

-- The latest time a player opened the shop.
type Visit = { id: string, step: number, seen: { [string]: true } }

local visits: { [Player]: Visit } = {}

local ShopStatsSystem = {}

local function send(what: string, call: () -> ())
	local ok, err = pcall(call)
	if not ok then
		warn(`[ShopStatsSystem] {what}: {err}`)
	end
end

-- `any` is the type Roblox asks for; all values are strings.
local function fieldsOf(player: Player, first: string): { [string]: any }
	local data = PlayerDataSystem.getData(player)
	return {
		[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = first,
		[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = `Level - {ShopStats.group(
			if data then Progression.levelFor(data.company.totalXp) else 1
		)}`,
		[Enum.AnalyticsCustomFieldKeys.CustomField03.Name] = `Jobs - {ShopStats.group(
			if data then data.stats.contractsCompleted else 0
		)}`,
	}
end

local function count(player: Player, event: string, first: string)
	send(event, function()
		AnalyticsService:LogCustomEvent(player, event, 1, fieldsOf(player, first))
	end)
end

-- The next step of this visit. Each is sent once; without a visit (a pass bought on the website) there is none.
local function reach(player: Player, step: number, first: string)
	local visit = visits[player]
	if visit and visit.step == step - 1 then
		visit.step = step
		send(FUNNEL, function()
			AnalyticsService:LogFunnelStepEvent(player, FUNNEL, visit.id, step, STEPS[step], fieldsOf(player, first))
		end)
	end
end

local function onReport(player: Player, args: Types.ShopReportArgs)
	if args.step == "Open" then
		visits[player] = { id = HttpService:GenerateGUID(false), step = 0, seen = {} }
		reach(player, 1, `Tab - {args.id}`)
	end
	local visit = visits[player]
	if visit == nil or not ShopStats.isNew(visit.seen, `{args.step} {args.id}`) then
		return
	end
	if args.step == "Press" then
		reach(player, 2, `Item - {args.id}`)
		count(player, "Price pressed", `Item - {args.id}`)
	elseif Schemas.isShopTab(args.id) then
		if ShopStats.isNew(visit.seen, `Tab {args.id}`) then
			count(player, "Shop tab seen", `Tab - {args.id}`)
		end
	else
		count(player, "Shop look tried", `Item - {args.id}`)
	end
end

local function delivered(player: Player, id: string)
	reach(player, 3, `Item - {id}`)
	count(player, "Goods delivered", `Item - {id}`)
	local data = PlayerDataSystem.getData(player)
	if data and ShopStats.isFirst(#data.purchases.receipts, PassSystem.get(player)) then
		count(player, "First purchase", `Item - {id}`)
	end
end

local function windowClosed(player: Player?, product: Shop.ProductDefinition?, paid: boolean)
	if player and product and not paid then
		count(player, "Purchase window closed", `Item - {product.id}`)
	end
end

function ShopStatsSystem.init()
	ServerNet.onEvent(Net.Names.ShopReport, Schemas.ShopReport, onReport)
	ShopSystem.Answered:Connect(function(player: Player, id: string, ok: boolean)
		if ok then
			delivered(player, id)
		else
			count(player, "Goods not delivered", `Item - {id}`)
		end
	end)
	PassSystem.Bought:Connect(delivered)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, paid: boolean)
		windowClosed(player, Shop.byPassId(passId), paid)
	end)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number, paid: boolean)
		windowClosed(Players:GetPlayerByUserId(userId), Shop.byProductId(productId), paid)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		visits[player] = nil
	end)
end

return ShopStatsSystem
