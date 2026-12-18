--!strict
-- Owns contracts: offers, accept/abandon, the state machine and the one-time payout.
--
-- The client can only ask to accept an offer it was given or to abandon its own job. Every
-- later state change is derived on the server from what it observes (item states, truck
-- position), so no remote call can move a contract forward or complete it.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CargoSystem = require(script.Parent.CargoSystem)
local CompanySystem = require(script.Parent.CompanySystem)
local ContractLogic = require(ReplicatedStorage.Shared.Logic.ContractLogic)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local DeliverySystem = require(script.Parent.DeliverySystem)
local District = require(ServerScriptService.Server.World.District)
local EconomySystem = require(script.Parent.EconomySystem)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local Net = require(ReplicatedStorage.Shared.Net)
local NotificationSystem = require(script.Parent.NotificationSystem)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local PropertySystem = require(script.Parent.PropertySystem)
local Schemas = require(ReplicatedStorage.Shared.Net.Schemas)
local ServerNet = require(ServerScriptService.Server.Net.ServerNet)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local StateSyncSystem = require(script.Parent.StateSyncSystem)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleSystem = require(script.Parent.VehicleSystem)
local Zones = require(ServerScriptService.Server.Logic.Zones)

type ContractState = ContractLogic.ContractState

export type Contract = {
	id: string,
	owner: Player,
	template: Contracts.ContractTemplate,
	state: ContractState,
	total: number,
	payout: number,
	property: District.Property,
	destination: District.Destination,
	truck: VehicleSystem.Truck,
	-- Set before any money moves; a contract is paid at most once.
	paid: boolean,
	ended: boolean,
	-- Summary of what the client last saw; a Patch is sent only when it changes.
	lastSignature: string,
}

type Offer = {
	id: string,
	template: Contracts.ContractTemplate,
}

local CHECK_INTERVAL = 0.25
-- Players further than this from the depot are brought back after a job ends.
local RETURN_DISTANCE = 60

local active: { [Player]: Contract } = {}
local byId: { [string]: Contract } = {}
local offers: { [Player]: Offer } = {}
local districtReady = false

local ContractSystem = {
	-- (contract, oldState) after every state change.
	StateChanged = Signal.new() :: Signal.Signal<Contract, ContractState>,
}

function ContractSystem.getActive(player: Player): Contract?
	return active[player]
end

function ContractSystem.getById(id: string): Contract?
	return byId[id]
end

-- Every active contract (read-only use: Studio test probe).
function ContractSystem.listActive(): { Contract }
	local result: { Contract } = {}
	for _, contract in byId do
		table.insert(result, contract)
	end
	return result
end

-- Offer availability depends on other players' jobs, so refresh everyone's offer view.
local function markOffersDirty()
	for player in offers do
		StateSyncSystem.markDirty(player, "contracts")
	end
end

local function makeOffer(player: Player)
	offers[player] = {
		id = HttpService:GenerateGUID(false),
		template = Contracts.STARTER,
	}
	StateSyncSystem.markDirty(player, "contracts")
end

local function countItems(contract: Contract): (number, number, number)
	local collected, loaded, delivered = 0, 0, 0
	for _, item in FurnitureSystem.forContract(contract.id) do
		if item.moved then
			collected += 1
		end
		if item.state == "Loaded" then
			loaded += 1
		elseif item.state == "Delivered" then
			delivered += 1
		end
	end
	return collected, loaded, delivered
end

function ContractSystem.buildView(player: Player): Types.ContractsView
	local view: Types.ContractsView = {}
	local contract = active[player]
	if contract then
		local collected, loaded, delivered = countItems(contract)
		view.active = {
			id = contract.id,
			title = contract.template.title,
			state = contract.state,
			payout = contract.payout,
			xp = contract.template.xp,
			total = contract.total,
			collected = collected,
			loaded = loaded,
			delivered = delivered,
			carrying = FurnitureSystem.getCarried(player) ~= nil,
			propertyName = contract.property.displayName,
			propertyPosition = contract.property.zone.Position,
			destinationName = contract.destination.displayName,
			destinationPosition = contract.destination.marker.Position,
			truckId = contract.truck.id,
		}
	end
	local offer = offers[player]
	if offer and contract == nil then
		view.offer = {
			id = offer.id,
			title = offer.template.title,
			payout = ContractLogic.payout(offer.template),
			xp = offer.template.xp,
			total = ContractLogic.itemCount(offer.template),
			available = districtReady and PropertySystem.hasFreeProperty(),
		}
	end
	return view
end

local function sendToDepot(player: Player)
	local returnPoint = District.getReturnPoint()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if returnPoint == nil or character == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	if (root.Position - returnPoint.Position).Magnitude <= RETURN_DISTANCE then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Sit = false
	end
	task.defer(function()
		if character.Parent ~= nil then
			character:PivotTo(returnPoint.CFrame * CFrame.new(0, 3, 0))
		end
	end)
end

-- Removes everything a contract spawned. Safe to call more than once.
local function teardown(contract: Contract, returnPlayer: boolean)
	if contract.ended then
		return
	end
	contract.ended = true
	local owner = contract.owner
	if active[owner] == contract then
		active[owner] = nil
	end
	byId[contract.id] = nil
	FurnitureSystem.destroyContract(contract.id)
	CargoSystem.clear(contract.truck.id)
	VehicleSystem.despawnTruck(contract.truck.id)
	PropertySystem.release(contract.id)
	if owner.Parent ~= nil then
		if returnPlayer then
			sendToDepot(owner)
		end
		makeOffer(owner)
	end
	markOffersDirty()
end

local function complete(contract: Contract)
	if contract.paid then
		return
	end
	contract.paid = true -- before any money moves: a second call can never pay again
	local owner = contract.owner
	local result = EconomySystem.grant(owner, contract.payout, `contract:{contract.template.id}`)
	if result.ok then
		CompanySystem.addXp(owner, contract.template.xp)
		CompanySystem.recordContractCompleted(owner, contract.payout)
		NotificationSystem.notify(
			owner,
			"Success",
			`Job complete! +${contract.payout} and +{contract.template.xp} XP. Heading back to the depot.`
		)
	else
		warn(`[ContractSystem] payout failed for {owner.UserId}: {result.err}`)
		NotificationSystem.notify(owner, "Error", "Job complete, but the payment failed. Please rejoin.")
	end
	task.delay(Contracts.COMPLETION_CLEANUP_SECONDS, function()
		teardown(contract, true)
	end)
end

-- Re-derives the contract's state from what the server observes.
function ContractSystem.refresh(contract: Contract)
	if contract.ended then
		return
	end
	local collected, loaded, delivered = countItems(contract)
	local truckPosition = VehicleSystem.getPosition(contract.truck)
	local facts: ContractLogic.Facts = {
		total = contract.total,
		loaded = loaded,
		delivered = delivered,
		truckAtProperty = Zones.partContains(contract.property.zone, truckPosition),
		truckAtDestination = DeliverySystem.isTruckAtDestination(contract.truck, contract.destination),
	}
	local old = contract.state
	local new = ContractLogic.nextState(old, facts)
	if new ~= old then
		contract.state = new
		ContractSystem.StateChanged:Fire(contract, old)
		if new == "InTransit" then
			NotificationSystem.notify(contract.owner, "Info", `Drive to {contract.destination.displayName}.`)
		elseif new == "Unloading" and old == "InTransit" then
			NotificationSystem.notify(
				contract.owner,
				"Info",
				"You've arrived! Unload the boxes into the drop-off zone."
			)
		end
		if new == "Completed" then
			complete(contract)
		end
	end
	local carrying = FurnitureSystem.getCarried(contract.owner) ~= nil
	local signature = `{contract.state}|{collected}|{loaded}|{delivered}|{carrying}`
	if signature ~= contract.lastSignature then
		contract.lastSignature = signature
		StateSyncSystem.markDirty(contract.owner, "contracts")
	end
end

local function accept(player: Player, offerId: string)
	if not PlayerDataSystem.isReady(player) then
		return
	end
	if active[player] then
		NotificationSystem.notify(player, "Error", "Finish or abandon your current job first.")
		return
	end
	local offer = offers[player]
	if offer == nil or offer.id ~= offerId then
		NotificationSystem.notify(player, "Error", "That job is no longer available.")
		return
	end
	if not districtReady then
		NotificationSystem.notify(player, "Error", "Jobs are unavailable on this server.")
		return
	end
	local destinations = District.getDestinations()
	local destination = destinations[1]
	if destination == nil then
		NotificationSystem.notify(player, "Error", "Jobs are unavailable on this server.")
		return
	end

	local id = HttpService:GenerateGUID(false)
	local property = PropertySystem.reserve(id, player.UserId)
	if property == nil then
		NotificationSystem.notify(player, "Error", "Every house is busy right now. Try again in a moment.")
		return
	end
	local truck, truckErr = VehicleSystem.spawnTruck(player, id, District.getTruckSpawns())
	if truck == nil then
		PropertySystem.release(id)
		warn(`[ContractSystem] truck spawn failed: {truckErr}`)
		NotificationSystem.notify(player, "Error", "No truck is free right now. Try again in a moment.")
		return
	end
	local itemIds = PropertySystem.spawnItems(property, offer.template, id, player.UserId)
	if itemIds == nil then
		VehicleSystem.despawnTruck(truck.id)
		PropertySystem.release(id)
		NotificationSystem.notify(player, "Error", "This job could not be set up. Please try again.")
		return
	end

	local contract: Contract = {
		id = id,
		owner = player,
		template = offer.template,
		state = "Accepted",
		total = #itemIds,
		payout = ContractLogic.payout(offer.template),
		property = property,
		destination = destination,
		truck = truck,
		paid = false,
		ended = false,
		lastSignature = "",
	}
	offers[player] = nil
	active[player] = contract
	byId[id] = contract
	ContractSystem.StateChanged:Fire(contract, "Offered")
	StateSyncSystem.markDirty(player, "contracts")
	markOffersDirty()
	NotificationSystem.notify(
		player,
		"Info",
		`Job accepted! Your truck is at the depot. Collect {contract.total} boxes from {property.displayName}.`
	)
end

local function abandon(player: Player)
	local contract = active[player]
	if contract == nil then
		return
	end
	if contract.state == "Completed" then
		return -- already paid; cleanup is scheduled
	end
	teardown(contract, true)
	NotificationSystem.notify(player, "Info", "Job abandoned.")
end

function ContractSystem.init()
	StateSyncSystem.setContractsProvider(ContractSystem.buildView)

	ServerNet.onEvent(
		Net.Names.ContractAction,
		Schemas.ContractAction,
		function(player: Player, args: Types.ContractActionArgs)
			if args.action == "Accept" then
				accept(player, args.contractId)
			elseif args.action == "Abandon" then
				abandon(player)
			end
		end
	)

	FurnitureSystem.ItemChanged:Connect(function(item)
		local contract = byId[item.contractId]
		if contract then
			ContractSystem.refresh(contract)
		end
	end)

	PlayerDataSystem.PlayerReady:Connect(makeOffer)
	Players.PlayerRemoving:Connect(function(player: Player)
		offers[player] = nil
		local contract = active[player]
		if contract then
			teardown(contract, false)
		end
	end)
end

function ContractSystem.start()
	districtReady = District.validate()
	for _, player in Players:GetPlayers() do
		if PlayerDataSystem.isReady(player) and offers[player] == nil and active[player] == nil then
			makeOffer(player)
		end
	end

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed < CHECK_INTERVAL then
			return
		end
		elapsed = 0
		for _, contract in active do
			ContractSystem.refresh(contract)
		end
	end)
end

return ContractSystem
