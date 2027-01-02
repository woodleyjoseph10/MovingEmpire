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
local Workspace = game:GetService("Workspace")

local Bonuses = require(ReplicatedStorage.Shared.Logic.Bonuses)
local Business = require(ReplicatedStorage.Shared.Logic.Business)
local BusinessSystem = require(script.Parent.BusinessSystem)
local CargoSystem = require(script.Parent.CargoSystem)
local CompanySystem = require(script.Parent.CompanySystem)
local ContractLogic = require(ReplicatedStorage.Shared.Logic.ContractLogic)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local DeliverySystem = require(script.Parent.DeliverySystem)
local District = require(ServerScriptService.Server.World.District)
local Districts = require(ReplicatedStorage.Shared.Config.Districts)
local EconomySystem = require(script.Parent.EconomySystem)
local FleetSystem = require(script.Parent.FleetSystem)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local HouseReservations = require(ServerScriptService.Server.Logic.HouseReservations)
local JobBoard = require(ServerScriptService.Server.Logic.JobBoard)
local LotSystem = require(script.Parent.LotSystem)
local Net = require(ReplicatedStorage.Shared.Net)
local NotificationSystem = require(script.Parent.NotificationSystem)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local Progression = require(ReplicatedStorage.Shared.Logic.Progression)
local PropertySystem = require(script.Parent.PropertySystem)
local Schemas = require(ReplicatedStorage.Shared.Net.Schemas)
local ServerNet = require(ServerScriptService.Server.Net.ServerNet)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local ShopSystem = require(script.Parent.ShopSystem)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local SpecialOrder = require(ReplicatedStorage.Shared.Logic.SpecialOrder)
local SpecialOrders = require(ReplicatedStorage.Shared.Config.SpecialOrders)
local StateSyncSystem = require(script.Parent.StateSyncSystem)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleSystem = require(script.Parent.VehicleSystem)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Zones = require(ServerScriptService.Server.Logic.Zones)

type ContractState = ContractLogic.ContractState

export type Contract = {
	id: string,
	-- Its place on the owner's Job Board.
	offer: JobBoard.Offer,
	owner: Player,
	template: Contracts.ContractTemplate,
	-- The company's very first job: its boxes wait behind the truck and the back door works itself.
	firstJob: boolean,
	state: ContractState,
	total: number,
	-- Net pay on completion (base + bonus - wages) and XP, fixed when the job is accepted.
	payout: number,
	xp: number,
	grossPay: number,
	bonusPay: number,
	wages: number,
	-- What fell off the truck so far (ContractLogic.stars).
	damage: number,
	-- The challenge of a special order, the tip it paid, and how a rush order compares with the player's record.
	special: SpecialOrder.Order?,
	tip: number,
	record: SpecialOrder.Record?,
	property: District.Property,
	destination: District.Destination,
	truck: VehicleSystem.Truck,
	-- Set before the payment on delivery; it comes at most once.
	paid: boolean,
	ended: boolean,
	-- Summary of what the client last saw; a Patch is sent only when it changes.
	lastSignature: string,
}

local CHECK_INTERVAL = 0.25

local active: { [Player]: Contract } = {}
local byId: { [string]: Contract } = {}
-- Each player's job board; it stays while they are on a job.
local offers: { [Player]: { JobBoard.Offer } } = {}
local specials: { [Player]: JobBoard.Specials } = {}
-- Server time from which the player's next tow is free again.
local freeTowAt: { [Player]: number } = {}
local districtReady = false

local ContractSystem = {
	-- (contract, oldState) after every state change.
	StateChanged = Signal.new() :: Signal.Signal<Contract, ContractState>,
	-- (contract) once, when everything the contract spawned has been removed.
	Ended = Signal.new() :: Signal.Signal<Contract>,
}

function ContractSystem.getActive(player: Player): Contract?
	return active[player]
end

function ContractSystem.getById(id: string): Contract?
	return byId[id]
end

-- Something of the job got hurt: the customer's rating and the pay go down (ContractLogic.stars).
function ContractSystem.addDamage(contract: Contract, amount: number)
	if not contract.paid then
		contract.damage += amount
	end
	ContractSystem.addHit(contract)
end

-- The load of a fragile order was hit: a crash (CrashSystem) or an item that fell off.
function ContractSystem.addHit(contract: Contract)
	local special = contract.special
	if special == nil or contract.paid or not SpecialOrder.hit(special) then
		return
	end
	NotificationSystem.notify(
		contract.owner,
		if special.missed then "Info" else "Error",
		if special.missed
			then "Too many bumps: no tip this time. The job still pays."
			elseif special.hitsLeft == 1 then "Ouch! One more bump and the tip is gone."
			else "Ouch! That was a fragile load. Drive gently."
	)
	StateSyncSystem.markDirty(contract.owner, "contracts")
end

-- What the job pays with the rating it has now.
local function payNow(contract: Contract): number
	return ContractLogic.ratedPay(contract.payout, ContractLogic.stars(contract.damage))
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
		if active[player] == nil then
			StateSyncSystem.markDirty(player, "contracts")
		end
	end
end

local function makeBoard(player: Player)
	local data = PlayerDataSystem.getData(player)
	offers[player] = JobBoard.new(if data then data.stats.contractsByTemplate else {})
	specials[player] = { nextAt = 0, last = nil }
	StateSyncSystem.markDirty(player, "contracts")
end

-- Where a template's items are delivered.
local function destinationDistrictOf(template: Contracts.ContractTemplate): string
	return template.destinationDistrict or template.district
end

local function destinationsFor(template: Contracts.ContractTemplate): { District.Destination }
	local wanted = destinationDistrictOf(template)
	local result: { District.Destination } = {}
	for _, destination in District.getDestinations() do
		if destination.district == wanted then
			table.insert(result, destination)
		end
	end
	return result
end

-- What the player's company could bring to a job right now.
local function contractFacts(player: Player): Business.ContractFacts
	local data = PlayerDataSystem.getData(player)
	local level = if data then Progression.levelFor(data.company.totalXp) else 1
	local bonuses = BusinessSystem.getBonuses(player)
	local vehicleId = BusinessSystem.getSelectedVehicle(player)
	local vehicle = Vehicles.get(vehicleId)
	return {
		level = level,
		districts = BusinessSystem.getOpenDistricts(player),
		cargo = Business.truckCargo(vehicleId, bonuses.extraStack),
		truckName = if vehicle then vehicle.displayName else "truck",
	}
end

-- Gives the player's next special order to a job they can do now, when it is time.
local function tagBoard(player: Player, now: number)
	local board, waiting = offers[player], specials[player]
	if board == nil or waiting == nil or waiting.nextAt == nil or now < waiting.nextAt or active[player] then
		return
	end
	local facts = contractFacts(player)
	if
		facts.level >= SpecialOrders.LEVEL
		and JobBoard.tag(board, waiting, now, function(template: Contracts.ContractTemplate): boolean
			return Business.checkContract(facts, template).ok
		end)
	then
		StateSyncSystem.markDirty(player, "contracts")
	end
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

-- Required cargo per furniture type (job order) with how many are loaded and delivered.
local function cargoLines(contract: Contract): { Types.CargoLine }
	local lines: { Types.CargoLine } = {}
	local byType: { [string]: Types.CargoLine } = {}
	for _, entry in contract.template.items do
		local line = byType[entry.furnitureId]
		if line == nil then
			line = { furnitureId = entry.furnitureId, total = 0, loaded = 0, delivered = 0 }
			byType[entry.furnitureId] = line
			table.insert(lines, line)
		end
		line.total += entry.count
	end
	for _, item in FurnitureSystem.forContract(contract.id) do
		local line = byType[item.definition.id]
		if line then
			if item.state == "Loaded" then
				line.loaded += 1
			elseif item.state == "Delivered" then
				line.delivered += 1
			end
		end
	end
	return lines
end

-- Where the first item lies that fell off the truck and is not back on it.
local function fallenAt(contract: Contract): Vector3?
	for _, item in FurnitureSystem.forContract(contract.id) do
		if item.fell and item.state == "Dropped" then
			return item.restCFrame.Position
		end
	end
	return nil
end

function ContractSystem.buildView(player: Player): Types.ContractsView
	local view: Types.ContractsView = {
		offers = {},
		newJobs = 0,
		nextJobAt = 0,
		freeTowAt = freeTowAt[player] or 0,
		tows = ShopSystem.getTows(player),
	}
	local contract = active[player]
	if contract then
		local collected, loaded, delivered = countItems(contract)
		local carried = FurnitureSystem.getCarried(player)
		view.active = {
			id = contract.id,
			title = contract.template.title,
			templateId = contract.template.id,
			state = contract.state,
			payout = payNow(contract),
			advance = contract.offer.advance,
			xp = contract.xp,
			grossPay = contract.grossPay,
			bonusPay = contract.bonusPay,
			wages = contract.wages,
			stars = ContractLogic.stars(contract.damage),
			fallen = fallenAt(contract),
			total = contract.total,
			collected = collected,
			loaded = loaded,
			delivered = delivered,
			carrying = carried ~= nil,
			mustLoad = carried ~= nil and carried.fell,
			cargo = cargoLines(contract),
			cargoUsed = CargoSystem.used(contract.truck),
			propertyName = contract.property.displayName,
			propertyPosition = contract.property.zone.Position,
			destinationName = contract.destination.displayName,
			destinationPosition = contract.destination.marker.Position,
			truckId = contract.truck.id,
			special = if contract.special then table.clone(contract.special) else nil,
			tip = contract.tip,
			record = contract.record,
		}
	end
	local board = offers[player]
	if board and contract == nil then
		local facts = contractFacts(player)
		local data = PlayerDataSystem.getData(player)
		for _, offer in board do
			-- Jobs above the player's level stay off the board; a missing permit or too small a truck still shows.
			if facts.level < offer.template.requiredLevel then
				continue
			end
			if offer.readyAt then
				view.nextJobAt = if view.newJobs == 0 then offer.readyAt else math.min(view.nextJobAt, offer.readyAt)
				view.newJobs += 1
				continue
			end
			local template = offer.template
			local check = Business.checkContract(facts, template)
			local district = Districts.get(template.district)
			table.insert(view.offers, {
				id = offer.id,
				templateId = template.id,
				version = offer.version,
				title = template.title,
				description = template.description,
				tier = template.tier,
				districtName = if district then district.displayName else template.district,
				basePay = ContractLogic.payout(template),
				payPerStud = template.payPerStud,
				xp = template.xp,
				total = ContractLogic.itemCount(template),
				requiredLevel = template.requiredLevel,
				special = offer.special,
				bestRush = if data then data.stats.bestRush[template.id] else nil,
				locked = if check.ok then nil else check.err,
				available = districtReady and PropertySystem.hasFreeProperty(template.district) and #destinationsFor(
					template
				) > 0,
			})
		end
	end
	return view
end

-- Removes everything a contract spawned and gives the truck back to its owner. Safe to call more than once.
local function teardown(contract: Contract)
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
	VehicleSystem.setContract(contract.truck, nil)
	CargoSystem.clear(contract.truck.id)
	PropertySystem.release(contract.id)
	ContractSystem.Ended:Fire(contract)
	local board = offers[owner]
	if board then
		local now = Workspace:GetServerTimeNow()
		if contract.paid then
			JobBoard.finish(board, contract.offer.id, now + math.random(Contracts.NEW_JOB_MIN, Contracts.NEW_JOB_MAX))
		end
		local waiting = specials[owner]
		if contract.special and waiting then
			waiting.nextAt = now + math.random(SpecialOrders.NEXT_MIN, SpecialOrders.NEXT_MAX)
		end
		local facts = contractFacts(owner)
		JobBoard.restock(board, now, function(template: Contracts.ContractTemplate): boolean
			return Business.checkContract(facts, template).ok
		end)
	end
	markOffersDirty()
end

-- A part of the pay comes while loading. `loaded`: how many items are or were on the truck.
local function payLoading(contract: Contract, loaded: number)
	local offer = contract.offer
	local due = ContractLogic.loadPay(contract.payout, contract.total, loaded) - offer.advance
	if due <= 0 or contract.paid then
		return
	end
	offer.advance += due -- before the money moves, like `paid`
	local result = EconomySystem.grant(contract.owner, due, `loading:{contract.template.id}`)
	if not result.ok then
		offer.advance -= due
	end
end

local function complete(contract: Contract)
	if contract.paid then
		return
	end
	contract.paid = true -- before any money moves: a second call can never pay again
	local owner = contract.owner
	local payout = payNow(contract)
	local rest = payout - contract.offer.advance
	local result: Types.Result<number> = if rest > 0
		then EconomySystem.grant(owner, rest, `contract:{contract.template.id}`)
		else { ok = true, value = EconomySystem.getBalance(owner) or 0 }
	if result.ok then
		-- Kept on the contract: the completion screens show what was really given.
		contract.xp = ShopSystem.boostXp(owner, contract.xp)
		CompanySystem.addXp(owner, contract.xp)
		local tip = SpecialOrder.tip(contract.special, payout)
		if tip > 0 and EconomySystem.grant(owner, tip, `tip:{contract.template.id}`).ok then
			contract.tip = tip
		end
		local templateId = contract.template.id
		local left = SpecialOrder.left(contract.special, Workspace:GetServerTimeNow())
		local data = PlayerDataSystem.getData(owner)
		local best = if data then data.stats.bestRush[templateId] else nil
		CompanySystem.recordContractCompleted(owner, payout + contract.tip, templateId, contract.special ~= nil, left)
		if data and left then
			contract.record = { left = left, best = best }
		end
	else
		warn(`[ContractSystem] payout failed for {owner.UserId}: {result.err}`)
		NotificationSystem.notify(owner, "Error", "Job complete, but the payment failed. Please rejoin.")
	end
	task.delay(Contracts.COMPLETION_CLEANUP_SECONDS, function()
		teardown(contract)
	end)
end

-- Re-derives the contract's state from what the server observes.
function ContractSystem.refresh(contract: Contract)
	if contract.ended then
		return
	end
	local collected, loaded, delivered = countItems(contract)
	payLoading(contract, loaded + delivered)
	local special = contract.special
	if
		special
		and SpecialOrder.tick(special, Workspace:GetServerTimeNow(), collected > 0, delivered >= contract.total)
	then
		NotificationSystem.notify(contract.owner, "Info", "Time is up: no tip this time. The job still pays.")
	end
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
			NotificationSystem.notify(contract.owner, "Info", "You've arrived! Carry each item onto the drop-off pad.")
		end
		if new == "Completed" then
			complete(contract)
		end
	end
	if contract.firstJob and VehicleSystem.isStationary(contract.truck) then
		local open = ContractLogic.selfDoor(new, loaded, contract.total)
		if contract.truck.doorOpen ~= open then
			VehicleSystem.setDoor(contract.truck, open)
		end
	end
	local carrying = FurnitureSystem.getCarried(contract.owner) ~= nil
	local signature = `{contract.state}|{collected}|{loaded}|{delivered}|{carrying}|{CargoSystem.countLoaded(
		contract.truck
	)}|{contract.damage}|{fallenAt(contract)}|{if special then special.endsAt else nil}|{special ~= nil and special.missed}`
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
	local offer: JobBoard.Offer? = nil
	for _, candidate in offers[player] or {} do
		if candidate.id == offerId and candidate.readyAt == nil then
			offer = candidate
		end
	end
	if offer == nil then
		NotificationSystem.notify(player, "Error", "That job is no longer available.")
		return
	end
	if not districtReady then
		NotificationSystem.notify(player, "Error", "Jobs are unavailable on this server.")
		return
	end
	local template = offer.template
	-- Re-checked here: the board's lock state is only a display.
	local check = Business.checkContract(contractFacts(player), template)
	if not check.ok then
		NotificationSystem.notify(player, "Error", check.err)
		return
	end
	local destinations = destinationsFor(template)
	if #destinations == 0 then
		NotificationSystem.notify(player, "Error", "There is no drop-off for this job on this server.")
		return
	end
	local data = PlayerDataSystem.getData(player)
	if data == nil then
		return
	end
	-- A new company's first job is a short trip near its own lot.
	local firstJob = template.id == Contracts.STARTER.id and (data.stats.contractsByTemplate[template.id] or 0) == 0
	local lot = LotSystem.get(player)
	local near = if firstJob and lot then lot.returnPoint.Position else nil
	-- Only while its truck still stands in its bay.
	local parked = if firstJob and lot then FleetSystem.ensure(player) else nil
	if parked and (VehicleSystem.getPosition(parked) - parked.spawnPart.Position).Magnitude > 4 then
		parked = nil
	end

	local id = HttpService:GenerateGUID(false)
	-- Parked trucks stay where their owners left them: send this job somewhere else.
	local function isClear(zone: BasePart): boolean
		for _, other in VehicleSystem.listAll() do
			if other.ownerUserId ~= player.UserId and Zones.partContains(zone, VehicleSystem.getPosition(other)) then
				return false
			end
		end
		return true
	end
	local property = if parked and lot
		then PropertySystem.atBase(id, player.UserId, parked.spawnPart, lot.folder)
		else PropertySystem.reserve(id, player.UserId, template.district, data.recentPlaces, near, isClear)
	local destination = if property
		then PropertySystem.reserveDropOff(id, property, destinations, data.recentPlaces, near, isClear)
		else nil
	if property == nil or destination == nil then
		PropertySystem.release(id)
		NotificationSystem.notify(player, "Error", "Every job site for this job is busy. Try again in a moment.")
		return
	end
	local truck, truckErr = FleetSystem.ensure(player)
	if truck == nil then
		PropertySystem.release(id)
		warn(`[ContractSystem] no truck for the job: {truckErr}`)
		NotificationSystem.notify(player, "Error", "Your truck can't get out right now. Try again in a moment.")
		return
	end
	local itemIds = PropertySystem.spawnItems(property, template, id, player.UserId)
	if itemIds == nil then
		PropertySystem.release(id)
		NotificationSystem.notify(player, "Error", "This job could not be set up. Please try again.")
		return
	end

	VehicleSystem.setContract(truck, id)

	local offset = property.zone.Position - destination.marker.Position
	local distance = Vector2.new(offset.X, offset.Z).Magnitude
	local bonuses = BusinessSystem.getBonuses(player)
	local pay = Bonuses.applyPay(ContractLogic.payout(template, distance), bonuses)
	local contract: Contract = {
		id = id,
		offer = offer,
		owner = player,
		template = template,
		firstJob = parked ~= nil,
		state = "Accepted",
		total = #itemIds,
		payout = pay.net,
		xp = Bonuses.applyXp(template.xp, bonuses),
		grossPay = pay.gross,
		bonusPay = pay.bonus,
		wages = pay.wages,
		damage = 0,
		special = nil,
		tip = 0,
		record = nil,
		property = property,
		destination = destination,
		truck = truck,
		paid = false,
		ended = false,
		lastSignature = "",
	}
	if offer.special then
		contract.special = SpecialOrder.new(
			offer.special,
			SpecialOrder.rushSeconds(
				#itemIds,
				PropertySystem.drive(property.zone.Position, destination.marker.Position),
				truck.definition.maxSpeed * truck.speedMultiplier
			)
		)
		offer.special = nil
	end
	PlayerDataSystem.update(player, "recentPlaces", function(profile)
		if parked == nil then
			HouseReservations.remember(profile.recentPlaces, property.name)
		end
		HouseReservations.remember(profile.recentPlaces, destination.name)
	end)
	active[player] = contract
	byId[id] = contract
	ContractSystem.StateChanged:Fire(contract, "Offered")
	StateSyncSystem.markDirty(player, "contracts")
	markOffersDirty()
	NotificationSystem.notify(
		player,
		"Info",
		`Job accepted! Collect {contract.total} items from {property.displayName}.`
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
	teardown(contract)
	NotificationSystem.notify(player, "Info", "Job abandoned.")
end

-- Brings a stuck truck and its driver back to the base during a job, load included. Free once in a while; in between
-- it takes a tow from the shop.
local function tow(player: Player)
	local contract = active[player]
	if contract == nil or contract.state == "Completed" then
		return
	end
	if FurnitureSystem.getCarried(player) then
		NotificationSystem.notify(player, "Error", "Put the item down first.")
		return
	end
	if FleetSystem.isHome(player) then
		NotificationSystem.notify(player, "Info", "Your truck is already at your base.")
		return
	end
	local now = Workspace:GetServerTimeNow()
	if now >= (freeTowAt[player] or 0) then
		freeTowAt[player] = now + Shop.FREE_TOW_SECONDS - BusinessSystem.getBonuses(player).towSeconds
	elseif not ShopSystem.useTow(player) then
		NotificationSystem.notify(player, "Error", "Your next free tow isn't ready yet.")
		return
	end
	FleetSystem.returnToBase(player)
	NotificationSystem.notify(player, "Info", "Your truck was towed to your base.")
	StateSyncSystem.markDirty(player, "contracts")
end

function ContractSystem.init()
	StateSyncSystem.setContractsProvider(ContractSystem.buildView)
	BusinessSystem.setActiveJobCheck(function(player: Player): boolean
		return active[player] ~= nil
	end)

	ServerNet.onEvent(
		Net.Names.ContractAction,
		Schemas.ContractAction,
		function(player: Player, args: Types.ContractActionArgs)
			if args.action == "Accept" then
				accept(player, args.contractId)
			elseif args.action == "Abandon" then
				abandon(player)
			elseif args.action == "Tow" then
				tow(player)
			elseif args.action == "ReturnToBase" then
				if active[player] then
					NotificationSystem.notify(player, "Error", "Finish or abandon your current job first.")
				else
					FleetSystem.returnToBase(player)
				end
			end
		end
	)

	FurnitureSystem.ItemChanged:Connect(function(item)
		local contract = byId[item.contractId]
		if contract then
			ContractSystem.refresh(contract)
		end
	end)

	PlayerDataSystem.PlayerReady:Connect(makeBoard)
	Players.PlayerRemoving:Connect(function(player: Player)
		offers[player] = nil
		specials[player] = nil
		freeTowAt[player] = nil
		local contract = active[player]
		if contract then
			teardown(contract)
		end
	end)
end

function ContractSystem.start()
	districtReady = District.validate()
	for _, player in Players:GetPlayers() do
		if PlayerDataSystem.isReady(player) and offers[player] == nil then
			makeBoard(player)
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
		local now = Workspace:GetServerTimeNow()
		for player, board in offers do
			if JobBoard.restock(board, now) then
				StateSyncSystem.markDirty(player, "contracts")
			end
			tagBoard(player, now)
		end
	end)
end

return ContractSystem
