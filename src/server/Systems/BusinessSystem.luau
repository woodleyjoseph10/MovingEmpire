--!strict
-- Company management: buying and selecting trucks, buying equipment, hiring, training and
-- letting go of employees, building the base up, buying district permits and wearing looks. Owns the CompanyAction remote.
--
-- Every request is re-checked here against the saved profile (Shared.Logic.Business) before
-- money moves. Money is only spent through EconomySystem.trySpend; the purchase is written
-- right after, and refunded through EconomySystem.grant if that write cannot happen.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Base = require(ReplicatedStorage.Shared.Config.Base)
local Bonuses = require(ReplicatedStorage.Shared.Logic.Bonuses)
local Business = require(ReplicatedStorage.Shared.Logic.Business)
local CompanySystem = require(script.Parent.CompanySystem)
local DailyGift = require(ReplicatedStorage.Shared.Logic.DailyGift)
local Dispatch = require(ReplicatedStorage.Shared.Logic.Dispatch)
local Districts = require(ReplicatedStorage.Shared.Config.Districts)
local EconomySystem = require(script.Parent.EconomySystem)
local Employees = require(ReplicatedStorage.Shared.Config.Employees)
local LooksSystem = require(script.Parent.LooksSystem)
local Net = require(ReplicatedStorage.Shared.Net)
local NotificationSystem = require(script.Parent.NotificationSystem)
local ObjectiveLogic = require(ReplicatedStorage.Shared.Logic.ObjectiveLogic)
local Objectives = require(ReplicatedStorage.Shared.Config.Objectives)
local PassSystem = require(script.Parent.PassSystem)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local Progression = require(ReplicatedStorage.Shared.Logic.Progression)
local Schema = require(ServerScriptService.Server.Data.Schema)
local Schemas = require(ReplicatedStorage.Shared.Net.Schemas)
local ServerNet = require(ServerScriptService.Server.Net.ServerNet)
local StateSyncSystem = require(script.Parent.StateSyncSystem)
local Types = require(ReplicatedStorage.Shared.Types)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

type ProfileData = Schema.ProfileData

-- Set by ContractSystem: true while the player has a job in progress.
local hasActiveJob: ((Player) -> boolean)? = nil

-- Set by FleetSystem: true while the player's truck stands at the base (or is not out).
local isTruckHome: ((Player) -> boolean)? = nil

-- Set by DispatchSystem: answers a Dispatch request with nil, or a player-facing reason against it.
local dispatcher: ((Player, string) -> string?)? = nil

local BusinessSystem = {}

function BusinessSystem.setDispatcher(handler: (Player, string) -> string?)
	assert(dispatcher == nil, "dispatcher already set")
	dispatcher = handler
end

function BusinessSystem.setActiveJobCheck(check: (Player) -> boolean)
	assert(hasActiveJob == nil, "active job check already set")
	hasActiveJob = check
end

function BusinessSystem.setTruckHomeCheck(check: (Player) -> boolean)
	assert(isTruckHome == nil, "truck home check already set")
	isTruckHome = check
end

local function levelOf(data: ProfileData): number
	return Progression.levelFor(data.company.totalXp)
end

-- Open districts (Residential plus every bought permit) as an id set.
local function openDistricts(data: ProfileData): { [string]: boolean }
	local open: { [string]: boolean } = {}
	for _, district in Districts.list() do
		if Business.isDistrictOpen(data.districts, district.id) then
			open[district.id] = true
		end
	end
	return open
end

local function countSet(set: { [string]: boolean }): number
	local count = 0
	for _, flag in set do
		if flag then
			count += 1
		end
	end
	return count
end

local function sortedIds(set: { [string]: boolean }): { string }
	local ids: { string } = {}
	for id, flag in set do
		if flag then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

function BusinessSystem.bonusesFor(data: ProfileData): Bonuses.Totals
	-- A driver who is out helps nobody here, and costs no wage for this job.
	return Bonuses.compute(data.equipment, Dispatch.present(data.employees, data.dispatches), data.base)
end

-- The player's current bonuses (empty if their data is not loaded).
function BusinessSystem.getBonuses(player: Player): Bonuses.Totals
	local data = PlayerDataSystem.getData(player)
	return if data then BusinessSystem.bonusesFor(data) else Bonuses.empty()
end

-- Equipment the player's company owns (id -> true); empty if their data is not loaded.
function BusinessSystem.getEquipment(player: Player): { [string]: boolean }
	local data = PlayerDataSystem.getData(player)
	return if data then table.clone(data.equipment) else {}
end

-- The vehicle id the player's next contract uses.
function BusinessSystem.getSelectedVehicle(player: Player): string
	local data = PlayerDataSystem.getData(player)
	return if data then data.fleet.selected else Vehicles.STARTER_ID
end

function BusinessSystem.getOpenDistricts(player: Player): { [string]: boolean }
	local data = PlayerDataSystem.getData(player)
	return if data then openDistricts(data) else { [Districts.DEFAULT_ID] = true }
end

function BusinessSystem.objectiveFacts(data: ProfileData): ObjectiveLogic.Facts
	return {
		contracts = data.stats.contractsCompleted,
		byTemplate = data.stats.contractsByTemplate,
		special = data.stats.specialOrders,
		level = levelOf(data),
		vehicles = countSet(data.fleet.owned),
		equipment = countSet(data.equipment),
		employees = #data.employees,
		districts = openDistricts(data),
	}
end

-- Today's dice, for the scene: they are thrown and paid before anyone sees them.
local random = Random.new()
local rolls: { [Player]: DailyGift.Roll } = {}

local function giftOf(data: ProfileData): DailyGift.Offer?
	return DailyGift.offer(data.daily, DailyGift.today(os.time()), levelOf(data), data.stats.contractsCompleted)
end

function BusinessSystem.buildView(player: Player, data: ProfileData): Types.BusinessView
	local objective: Types.ObjectiveView? = nil
	local current = ObjectiveLogic.current(data.objectives)
	if current then
		local progress, goal = ObjectiveLogic.progress(current, BusinessSystem.objectiveFacts(data))
		objective = {
			id = current.id,
			text = current.text,
			progress = progress,
			goal = goal,
			rewardMoney = current.rewardMoney,
			rewardXp = current.rewardXp,
		}
	end
	local employees: { Types.EmployeeView } = {}
	for _, employee in data.employees do
		table.insert(employees, table.clone(employee))
	end
	return {
		ownedVehicles = sortedIds(data.fleet.owned),
		selectedVehicle = data.fleet.selected,
		equipment = sortedIds(data.equipment),
		employees = employees,
		employeeCapacity = Business.employeeCapacity(levelOf(data), Base.crew(data.base)),
		trips = table.clone(data.dispatches),
		gift = giftOf(data),
		roll = rolls[player],
		base = table.clone(data.base),
		districts = sortedIds(openDistricts(data)),
		looks = {
			owned = sortedIds(PassSystem.ownedLooks(player)),
			worn = table.clone(data.cosmetics.worn),
			passes = sortedIds(PassSystem.get(player)),
		},
		bonuses = BusinessSystem.bonusesFor(data),
		objective = objective,
		objectivesDone = ObjectiveLogic.countDone(data.objectives),
		objectivesTotal = #Objectives.LIST,
	}
end

-- Spends `price`, then applies the purchase. Returns false (with nothing changed) if either
-- step fails; a failed write after a successful spend is refunded.
local function purchase(
	player: Player,
	price: number,
	reason: string,
	section: PlayerDataSystem.WritableSection,
	apply: (data: ProfileData) -> ()
): boolean
	local spent = EconomySystem.trySpend(player, price, reason)
	if not spent.ok then
		NotificationSystem.notify(player, "Error", "You can't afford that.")
		return false
	end
	if not PlayerDataSystem.update(player, section, apply) then
		local refund = EconomySystem.grant(player, price, `{reason}:refund`)
		if not refund.ok then
			warn(`[BusinessSystem] refund failed for {player.UserId} ({reason}): {refund.err}`)
		end
		return false
	end
	return true
end

local function findEmployee(data: ProfileData, id: string): (Bonuses.EmployeeRecord?, number?)
	for index, employee in data.employees do
		if employee.id == id then
			return employee, index
		end
	end
	return nil, nil
end

local function newEmployeeName(data: ProfileData): string
	local taken: { [string]: boolean } = {}
	for _, employee in data.employees do
		taken[employee.name] = true
	end
	local names = Employees.FIRST_NAMES
	local start = math.random(1, #names)
	for offset = 0, #names - 1 do
		local candidate = names[(start + offset - 1) % #names + 1]
		if not taken[candidate] then
			return candidate
		end
	end
	return `{names[start]} {#data.employees + 1}`
end

local function denied(player: Player, err: string)
	NotificationSystem.notify(player, "Error", err)
end

local function onCompanyAction(player: Player, args: Types.CompanyActionArgs)
	local data = PlayerDataSystem.getData(player)
	if data == nil then
		return
	end
	local level = levelOf(data)
	local action = args.action
	local id = args.id

	if action == "BuyVehicle" then
		local check = Business.checkVehiclePurchase(level, data.money, data.fleet.owned, Base.bays(data.base), id)
		if not check.ok then
			return denied(player, check.err)
		end
		local vehicle = check.value
		-- Trucks change at the base only, so the one you drive never vanishes under you.
		local busy = (hasActiveJob ~= nil and hasActiveJob(player)) or (isTruckHome ~= nil and not isTruckHome(player))
		local ok = purchase(player, vehicle.price, `vehicle:{vehicle.id}`, "fleet", function(d)
			d.fleet.owned[vehicle.id] = true
			if not busy then
				d.fleet.selected = vehicle.id
			end
		end)
		if ok then
			NotificationSystem.notify(
				player,
				"Success",
				if busy
					then `Bought the {vehicle.displayName}! It waits at your base: select it in your fleet when you're back.`
					else `Bought the {vehicle.displayName}! It's parked in your bay.`
			)
		end
	elseif action == "SelectVehicle" then
		local check = Business.checkVehicleSelect(data.fleet.owned, id)
		if not check.ok then
			return denied(player, check.err)
		end
		if hasActiveJob ~= nil and hasActiveJob(player) then
			return denied(player, "Finish or abandon your current job before switching trucks.")
		end
		if data.fleet.selected == id then
			return
		end
		if Dispatch.isTruckOut(data.dispatches, id) then
			return denied(player, "One of your drivers is out with that truck.")
		end
		if isTruckHome ~= nil and not isTruckHome(player) then
			return denied(player, "Return to base to switch trucks.")
		end
		PlayerDataSystem.update(player, "fleet", function(d)
			d.fleet.selected = id
		end)
		NotificationSystem.notify(player, "Info", `The {check.value.displayName} is parked in your bay.`)
	elseif action == "BuyEquipment" then
		local check = Business.checkEquipmentPurchase(level, data.money, data.equipment, id)
		if not check.ok then
			return denied(player, check.err)
		end
		local item = check.value
		if
			purchase(player, item.price, `equipment:{item.id}`, "equipment", function(d)
				d.equipment[item.id] = true
			end)
		then
			NotificationSystem.notify(player, "Success", `Bought the {item.displayName}: {item.description}`)
		end
	elseif action == "Hire" then
		local check = Business.checkHire(level, data.money, #data.employees, Base.crew(data.base), id)
		if not check.ok then
			return denied(player, check.err)
		end
		local role = check.value
		local name = newEmployeeName(data)
		if
			purchase(player, role.hireCost, `hire:{role.id}`, "employees", function(d)
				table.insert(d.employees, {
					id = HttpService:GenerateGUID(false),
					role = role.id,
					name = name,
					skill = 1,
				})
			end)
		then
			NotificationSystem.notify(player, "Success", `{name} joined your crew as a {role.displayName}!`)
		end
	elseif action == "Train" then
		local employee = findEmployee(data, id)
		if employee == nil then
			return denied(player, "That employee isn't on your roster.")
		end
		local check = Business.checkTrain(data.money, employee.skill)
		if not check.ok then
			return denied(player, check.err)
		end
		local employeeId = employee.id
		if
			purchase(player, check.value, `train:{employee.role}`, "employees", function(d)
				local target = findEmployee(d, employeeId)
				if target then
					target.skill = math.min(target.skill + 1, Employees.MAX_SKILL)
				end
			end)
		then
			NotificationSystem.notify(player, "Success", `{employee.name} trained to skill {employee.skill}.`)
		end
	elseif action == "Fire" then
		local employee, index = findEmployee(data, id)
		if employee == nil or index == nil then
			return denied(player, "That employee isn't on your roster.")
		end
		if Dispatch.tripOf(data.dispatches, id) then
			return denied(player, `{employee.name} is out on a job. Wait until they are back.`)
		end
		local name = employee.name
		PlayerDataSystem.update(player, "employees", function(d)
			local _, at = findEmployee(d, id)
			if at then
				table.remove(d.employees, at)
			end
		end)
		NotificationSystem.notify(player, "Info", `{name} has left the company.`)
	elseif action == "UnlockDistrict" then
		local check = Business.checkDistrictUnlock(level, data.money, data.districts, id)
		if not check.ok then
			return denied(player, check.err)
		end
		local district = check.value
		if
			purchase(player, district.permitCost, `permit:{district.id}`, "districts", function(d)
				d.districts[district.id] = true
			end)
		then
			NotificationSystem.notify(player, "Success", `{district.displayName} unlocked! New jobs are on the board.`)
		end
	elseif action == "UpgradeBase" then
		local check = Business.checkBaseUpgrade(level, data.money, data.base, id)
		if not check.ok then
			return denied(player, check.err)
		end
		local step = check.value
		if
			purchase(player, step.price, `base:{step.id}`, "base", function(d)
				d.base[step.track] = step.index
			end)
		then
			NotificationSystem.notify(player, "Success", `{step.displayName} built! {step.description}`)
		end
	elseif action == "WearLook" then
		LooksSystem.wear(player, id)
	elseif action == "Dispatch" then
		local err = if dispatcher then dispatcher(player, id) else "Drivers can't leave right now."
		if err then
			return denied(player, err)
		end
	elseif action == "OpenGift" then
		local gift = giftOf(data)
		if gift == nil then
			return denied(player, "You have rolled today's dice. Come back tomorrow!")
		end
		local roll = DailyGift.roll(gift, random)
		rolls[player] = roll
		-- Taken before it is paid: no roll comes twice.
		local taken = PlayerDataSystem.update(player, "daily", function(d)
			d.daily = { day = DailyGift.today(os.time()), streak = gift.streak }
		end)
		if taken then
			EconomySystem.grant(player, roll.money, "dailyGift")
		end
	elseif action == "Rename" then
		local err = CompanySystem.rename(player, id)
		if err then
			return denied(player, err)
		end
		NotificationSystem.notify(player, "Success", `Your company is now called {CompanySystem.getName(player)}!`)
	end
end

function BusinessSystem.init()
	StateSyncSystem.setBusinessProvider(BusinessSystem.buildView)
	ServerNet.onEvent(Net.Names.CompanyAction, Schemas.CompanyAction, onCompanyAction)
	Players.PlayerRemoving:Connect(function(player: Player)
		rolls[player] = nil
	end)
end

function BusinessSystem.start()
	-- A new day brings a new roll, also to who is here already.
	while true do
		task.wait(86400 - os.time() % 86400 + 1)
		for _, player in Players:GetPlayers() do
			StateSyncSystem.markDirty(player, "business")
		end
	end
end

return BusinessSystem
