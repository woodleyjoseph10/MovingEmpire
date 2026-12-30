--!strict
-- Studio-only, read-only view of the live job state for multiplayer tests (used through
-- DebugHooks "snapshot"). It reads the systems' own registries (the truth), not the display
-- attributes, runs Logic.WorldInvariants over them, and counts server errors and warnings
-- since the hooks were installed. It changes nothing.

local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Server = ServerScriptService.Server
local CargoSystem = require(Server.Systems.CargoSystem)
local ContractSystem = require(Server.Systems.ContractSystem)
local District = require(Server.World.District)
local EconomySystem = require(Server.Systems.EconomySystem)
local FurnitureSystem = require(Server.Systems.FurnitureSystem)
local PlayerDataSystem = require(Server.Systems.PlayerDataSystem)
local VehicleSystem = require(Server.Systems.VehicleSystem)
local WorldInvariants = require(Server.Logic.WorldInvariants)

local MAX_LOG_LINES = 40

export type LogLine = { kind: string, text: string, at: number }

local logLines: { LogLine } = {}
local logCounts = { errors = 0, warnings = 0 }
local logConnection: RBXScriptConnection? = nil

local WorldProbe = {}

-- Starts counting server errors and warnings (idempotent).
function WorldProbe.watchLogs()
	if logConnection then
		return
	end
	logConnection = LogService.MessageOut:Connect(function(text: string, kind: Enum.MessageType)
		local label: string
		if kind == Enum.MessageType.MessageError then
			logCounts.errors += 1
			label = "error"
		elseif kind == Enum.MessageType.MessageWarning then
			logCounts.warnings += 1
			label = "warning"
		else
			return
		end
		table.insert(logLines, { kind = label, text = text, at = os.clock() })
		if #logLines > MAX_LOG_LINES then
			table.remove(logLines, 1)
		end
	end)
end

local function idsIn(folderName: string, attribute: string): { string }
	local ids: { string } = {}
	local folder = Workspace:FindFirstChild(folderName)
	if folder then
		for _, child in folder:GetChildren() do
			local id = child:GetAttribute(attribute)
			table.insert(ids, if type(id) == "string" then id else `<{child.Name} without {attribute}>`)
		end
	end
	return ids
end

function WorldProbe.facts(): WorldInvariants.Facts
	local players: { number } = {}
	for _, player in Players:GetPlayers() do
		table.insert(players, player.UserId)
	end

	local contracts: { WorldInvariants.ContractFact } = {}
	for _, contract in ContractSystem.listActive() do
		table.insert(contracts, {
			id = contract.id,
			ownerUserId = contract.owner.UserId,
			state = contract.state,
			house = contract.property.name,
			truckId = contract.truck.id,
			total = contract.total,
			paid = contract.paid,
		})
	end

	local trucks: { WorldInvariants.TruckFact } = {}
	for _, truck in VehicleSystem.listAll() do
		-- Cargo is a packed layout now; "slot" n is the n-th item loaded.
		local slots: { [number]: string } = CargoSystem.loadedIds(truck)
		table.insert(trucks, {
			id = truck.id,
			ownerUserId = truck.ownerUserId,
			contractId = truck.contractId,
			slots = slots,
			driverUserId = if truck.driver then truck.driver.UserId else nil,
		})
	end

	local items: { WorldInvariants.ItemFact } = {}
	for _, item in FurnitureSystem.listAll() do
		table.insert(items, {
			id = item.id,
			ownerUserId = item.ownerUserId,
			contractId = item.contractId,
			state = item.state,
			holderUserId = if item.holder then item.holder.UserId else nil,
			crew = item.crew,
		})
	end

	local houses: { WorldInvariants.HouseFact } = {}
	for _, property in District.getProperties() do
		local contractId = property.model:GetAttribute("ActiveContractId")
		local ownerUserId = property.model:GetAttribute("ActiveOwnerUserId")
		table.insert(houses, {
			name = property.name,
			contractId = if type(contractId) == "string" then contractId else nil,
			ownerUserId = if type(ownerUserId) == "number" then ownerUserId else nil,
		})
	end

	-- A first job is collected at the company's own base (PropertySystem.atBase), not at a house.
	for _, contract in ContractSystem.listActive() do
		if contract.firstJob then
			table.insert(houses, {
				name = contract.property.name,
				contractId = contract.id,
				ownerUserId = contract.owner.UserId,
			})
		end
	end

	return {
		players = players,
		contracts = contracts,
		trucks = trucks,
		items = items,
		houses = houses,
		workspaceTruckIds = idsIn("Vehicles", "TruckId"),
		workspaceItemIds = idsIn("Furniture", "ItemId"),
	}
end

-- Everything a test step needs: the facts, the invariant violations, each player's money,
-- XP, stats and money log, and the error/warning counts.
function WorldProbe.snapshot(): { [string]: unknown }
	local facts = WorldProbe.facts()
	local players = {}
	for _, player in Players:GetPlayers() do
		local data = PlayerDataSystem.getData(player)
		local ledger = {}
		for _, entry in EconomySystem.getRecentTransactions(player) do
			table.insert(ledger, table.clone(entry))
		end
		players[tostring(player.UserId)] = {
			name = player.Name,
			ready = PlayerDataSystem.isReady(player),
			money = if data then data.money else nil,
			totalXp = if data then data.company.totalXp else nil,
			completed = if data then data.stats.contractsCompleted else nil,
			earned = if data then data.stats.lifetimeEarnings else nil,
			ledger = ledger,
			carrying = if FurnitureSystem.getCarried(player)
				then (FurnitureSystem.getCarried(player) :: FurnitureSystem.Item).id
				else nil,
		}
	end
	-- Sparse slot tables do not survive a BindableFunction call, so cargo is also given as
	-- "slot=itemId" strings per truck.
	local cargo: { [string]: { string } } = {}
	for _, truck in facts.trucks do
		local list: { string } = {}
		for slot, itemId in truck.slots do
			table.insert(list, `{slot}={itemId}`)
		end
		table.sort(list)
		cargo[truck.id] = list
	end
	return {
		facts = facts,
		cargo = cargo,
		violations = WorldInvariants.check(facts),
		players = players,
		logs = { errors = logCounts.errors, warnings = logCounts.warnings, lines = table.clone(logLines) },
	}
end

return WorldProbe
