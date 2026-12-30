--!strict
-- Studio-only test hooks. Creates ServerStorage.MovingEmpireDebug (a BindableFunction) so a
-- tester can drive server systems from the Studio command bar or MCP during Play.
-- ServerStorage never replicates and BindableFunctions cannot be called by clients; install()
-- also refuses to run outside Studio, so none of this exists on live servers.
--
-- Usage (server context): ServerStorage.MovingEmpireDebug:Invoke(command, ...)
--   "status"                     -> per-player readiness, money, settings, company, stats, backend
--   "grant", userId, amount      -> EconomySystem.grant result
--   "spend", userId, amount      -> EconomySystem.trySpend result
--   "transactions", userId       -> recent transactions
--   "buy", userId, productId, purchaseId -> a paid receipt for that Config.Shop id, handled as on a live server
--                                   (the same purchaseId again must not pay twice); returns when it is saved
--   "pass", userId, passId, has  -> has (true) or takes away (false) a pass, as if Roblox had said so
--   "xp", userId, amount         -> CompanySystem.addXp result (same path as a contract award)
--   "holdProperties", count      -> reserve `count` free properties (chosen at random, like real
--                                   jobs) with placeholder ids; returns the ids and house names.
--                                   Holding all but one forces the next real job onto that one
--   "releaseProperty", id        -> release a placeholder reservation
--   "reload", userId             -> release and reload the profile (save/load round trip)
--   "resetProfile", userId       -> Local Server test players only: money 0 and a brand-new
--                                   company (level, stats, fleet, crew, permits, goals)
--   "failLoads", enabled         -> make subsequent profile loads fail
--   "testTruck", userId, vehicleId -> spawns that fleet truck for the player at a bay of their lot with
--                                   no contract, ownership change or reward (handling tests);
--                                   returns its truck id. Remove it with "removeTruck", truckId
--   "snapshot"                   -> read-only job state for multiplayer tests (WorldProbe):
--                                   contracts, houses, trucks, cargo, items, invariant
--                                   violations, per-player money/XP/ledger, error counts

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local CompanySystem = require(ServerScriptService.Server.Systems.CompanySystem)
local EconomySystem = require(ServerScriptService.Server.Systems.EconomySystem)
local LotSystem = require(ServerScriptService.Server.Systems.LotSystem)
local PassSystem = require(ServerScriptService.Server.Systems.PassSystem)
local PlayerDataSystem = require(ServerScriptService.Server.Systems.PlayerDataSystem)
local ProfileRepository = require(ServerScriptService.Server.Data.ProfileRepository)
local PropertySystem = require(ServerScriptService.Server.Systems.PropertySystem)
local Schema = require(ServerScriptService.Server.Data.Schema)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local ShopSystem = require(ServerScriptService.Server.Systems.ShopSystem)
local VehicleSystem = require(ServerScriptService.Server.Systems.VehicleSystem)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local WorldProbe = require(script.Parent.WorldProbe)

local DebugHooks = {}

local function findPlayer(userId: unknown): Player?
	if type(userId) ~= "number" then
		return nil
	end
	return Players:GetPlayerByUserId(userId)
end

local function handle(command: unknown, a: unknown, b: unknown, c: unknown): unknown
	if command == "status" then
		local players = {}
		for _, player in Players:GetPlayers() do
			local data = PlayerDataSystem.getData(player)
			table.insert(players, {
				userId = player.UserId,
				ready = PlayerDataSystem.isReady(player),
				money = if data then data.money else nil,
				settings = if data then table.clone(data.settings) else nil,
				company = if data then table.clone(data.company) else nil,
				stats = if data then table.clone(data.stats) else nil,
				hasCharacter = player.Character ~= nil,
			})
		end
		return { backend = ProfileRepository.getBackendState(), players = players }
	end

	if command == "snapshot" then
		return WorldProbe.snapshot()
	end

	if command == "holdProperties" then
		local held: { { id: string, property: string } } = {}
		local count = if type(a) == "number" then math.clamp(math.floor(a), 0, 16) else 0
		for index = 1, count do
			local id = `debug-hold-{index}-{os.clock()}`
			local property = PropertySystem.reserve(id, 0)
			if property == nil then
				break
			end
			table.insert(held, { id = id, property = property.name })
		end
		return { ok = true, held = held }
	elseif command == "releaseProperty" then
		if type(a) == "string" then
			PropertySystem.release(a)
		end
		return { ok = true }
	end

	if command == "removeTruck" then
		if type(a) == "string" then
			VehicleSystem.despawnTruck(a)
		end
		return { ok = true }
	end

	if command == "failLoads" then
		ProfileRepository.setSimulatedLoadFailure(a == true)
		return { ok = true }
	end

	local player = findPlayer(a)
	if player == nil then
		return { ok = false, err = "player not found" }
	end

	if command == "grant" then
		return EconomySystem.grant(player, b :: number, "Debug:Grant")
	elseif command == "spend" then
		return EconomySystem.trySpend(player, b :: number, "Debug:Spend")
	elseif command == "buy" then
		local product = if type(b) == "string" then Shop.get(b) else nil
		if product == nil or product.grant.pass or type(c) ~= "string" then
			return { ok = false, err = "needs a Config.Shop id and a purchase id" }
		end
		local saved = ShopSystem.process(player.UserId, product, c)
		local data = PlayerDataSystem.getData(player)
		return { ok = saved, purchases = if data then table.clone(data.purchases) else nil }
	elseif command == "pass" then
		local product = if type(b) == "string" then Shop.get(b) else nil
		if product == nil or product.grant.pass == nil then
			return { ok = false, err = "needs a pass of Config.Shop" }
		end
		PassSystem.set(player, product.id, c == true)
		return { ok = true, passes = PassSystem.get(player) }
	elseif command == "xp" then
		return { ok = CompanySystem.addXp(player, b :: number) }
	elseif command == "transactions" then
		return EconomySystem.getRecentTransactions(player)
	elseif command == "testTruck" then
		local definition = if type(b) == "string" then Vehicles.get(b) else nil
		if definition == nil then
			return { ok = false, err = "unknown vehicle" }
		end
		local lot = LotSystem.get(player)
		local truck, err = VehicleSystem.spawnTruck(player, if lot then lot.bays else {}, {
			vehicleId = definition.id,
			cargo = { width = definition.cargo.width, length = definition.cargo.length, stack = definition.cargo.stack },
			speedMultiplier = 1,
		})
		return if truck then { ok = true, truckId = truck.id } else { ok = false, err = err }
	elseif command == "reload" then
		return { ok = PlayerDataSystem.debugReload(player) }
	elseif command == "resetProfile" then
		-- Local Server test players only (negative ids): back to a brand-new company.
		if player.UserId >= 0 then
			return { ok = false, err = "resetProfile is for Local Server test players only" }
		end
		local balance = EconomySystem.getBalance(player) or 0
		if balance > 0 then
			EconomySystem.trySpend(player, balance, "Debug:Reset")
		end
		local fresh = Schema.defaults()
		PlayerDataSystem.update(player, "company", function(data)
			data.company = fresh.company
			data.stats = fresh.stats
			data.fleet = fresh.fleet
			data.equipment = fresh.equipment
			data.employees = fresh.employees
			data.base = fresh.base
			data.districts = fresh.districts
			data.objectives = fresh.objectives
			data.recentPlaces = fresh.recentPlaces
			data.purchases = fresh.purchases
			data.cosmetics = fresh.cosmetics
			data.tutorial = fresh.tutorial
			data.dispatches = fresh.dispatches
			data.daily = fresh.daily
		end)
		local alsoChanged: { PlayerDataSystem.WritableSection } =
			{ "stats", "fleet", "employees", "base", "objectives", "purchases", "cosmetics", "dispatches", "daily" }
		for _, section in alsoChanged do
			PlayerDataSystem.update(player, section, function() end)
		end
		return { ok = true }
	end
	return { ok = false, err = "unknown command" }
end

function DebugHooks.install()
	if not RunService:IsStudio() then
		return
	end
	local existing = ServerStorage:FindFirstChild("MovingEmpireDebug")
	if existing then
		existing:Destroy()
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "MovingEmpireDebug"
	bindable.OnInvoke = handle
	bindable.Parent = ServerStorage
	WorldProbe.watchLogs()
	print("[DebugHooks] Studio debug hooks installed at ServerStorage.MovingEmpireDebug")
end

return DebugHooks
