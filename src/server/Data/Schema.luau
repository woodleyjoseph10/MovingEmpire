--!strict
-- The saved player profile: its type, defaults, and the repair pass that runs on every load.
-- Later milestones add sections (vehicles, equipment, permissions, employees) as new fields;
-- additive fields need no migration because normalize() fills them from defaults.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(ReplicatedStorage.Shared.Config.Base)
local Bonuses = require(ReplicatedStorage.Shared.Logic.Bonuses)
local CompanyName = require(ReplicatedStorage.Shared.Logic.CompanyName)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local DailyGift = require(ReplicatedStorage.Shared.Logic.DailyGift)
local Dispatch = require(ReplicatedStorage.Shared.Logic.Dispatch)
local Districts = require(ReplicatedStorage.Shared.Config.Districts)
local Employees = require(ReplicatedStorage.Shared.Config.Employees)
local Equipment = require(ReplicatedStorage.Shared.Config.Equipment)
local HouseReservations = require(script.Parent.Parent.Logic.HouseReservations)
local Looks = require(ReplicatedStorage.Shared.Config.Looks)
local Objectives = require(ReplicatedStorage.Shared.Config.Objectives)
local Progression = require(ReplicatedStorage.Shared.Logic.Progression)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.Settings)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

export type ProfileData = {
	version: number,
	money: number,
	company: {
		name: string,
		-- Derived from totalXp on every load and every award (Shared.Logic.Progression);
		-- stored only so the saved profile is readable. Never set it directly.
		level: number,
		-- Lifetime company XP. Only CompanySystem adds to it; it is never spent.
		totalXp: number,
		foundedAt: number,
	},
	stats: {
		contractsCompleted: number,
		contractsFailed: number,
		lifetimeEarnings: number,
		-- Completed contracts per template id (M3).
		contractsByTemplate: { [string]: number },
		-- Special orders finished, with or without the tip.
		specialOrders: number,
		-- Most seconds left in a rush order, per template id.
		bestRush: { [string]: number },
	},
	-- M3 business sections. All additive: normalize() fills them for older profiles.
	fleet: {
		-- Vehicle ids owned (the starter truck always is).
		owned: { [string]: boolean },
		-- The truck spawned for the next contract; always an owned id.
		selected: string,
	},
	-- Equipment ids owned.
	equipment: { [string]: boolean },
	employees: { Bonuses.EmployeeRecord },
	-- Drivers out on jobs of their own (DispatchSystem).
	dispatches: { Dispatch.Trip },
	daily: DailyGift.Saved,
	-- Step reached on the office and the yard of the company base (Shared.Config.Base).
	base: Base.Progress,
	-- Districts whose permit was bought.
	districts: { [string]: boolean },
	-- Goal ids completed (and paid).
	objectives: { [string]: boolean },
	-- Names of the places this player's jobs went to, the latest last (HouseReservations).
	recentPlaces: { string },
	-- Bought with Robux (ShopSystem): purchase numbers already paid out, XP boost time left, tows left.
	purchases: {
		receipts: { string },
		boostSeconds: number,
		tows: number,
	},
	-- Looks (Shared.Config.Looks): ids bought, and the one worn per slot (always an owned or free one).
	cosmetics: {
		owned: { [string]: boolean },
		worn: { [string]: string },
	},
	tutorial: {
		step: number,
		completed: boolean,
		skipped: boolean,
	},
	settings: SettingsConfig.Settings,
}

type RawTable = { [unknown]: unknown }

local Schema = {
	VERSION = 2,
	MAX_MONEY = 1e12,
	-- In bytes: some letters take up to four.
	MAX_COMPANY_NAME_LENGTH = CompanyName.MAX * 4,
}

function Schema.defaults(): ProfileData
	return {
		version = Schema.VERSION,
		money = 0,
		company = {
			name = "",
			level = 1,
			totalXp = 0,
			foundedAt = 0,
		},
		stats = {
			contractsCompleted = 0,
			contractsFailed = 0,
			lifetimeEarnings = 0,
			contractsByTemplate = {},
			specialOrders = 0,
			bestRush = {},
		},
		fleet = {
			owned = { [Vehicles.STARTER_ID] = true },
			selected = Vehicles.STARTER_ID,
		},
		equipment = {},
		employees = {},
		dispatches = {},
		daily = { day = 0, streak = 0 },
		base = Base.start(),
		districts = {},
		objectives = {},
		recentPlaces = {},
		purchases = { receipts = {}, boostSeconds = 0, tows = 0 },
		cosmetics = { owned = {}, worn = {} },
		tutorial = {
			step = 1,
			completed = false,
			skipped = false,
		},
		settings = SettingsConfig.defaults(),
	}
end

local function isFiniteNumber(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Each fix* helper writes a repaired value back into `t` and records what it changed.
local function fixInteger(
	t: RawTable,
	key: string,
	default: number,
	min: number,
	max: number,
	path: string,
	repairs: { string }
)
	local value = t[key]
	if value == nil then
		t[key] = default
		return
	end
	if not isFiniteNumber(value) then
		t[key] = default
		table.insert(repairs, `{path}.{key}: not a number, reset to {default}`)
		return
	end
	local number = value :: number
	local fixed = math.clamp(math.floor(number), min, max)
	if fixed ~= number then
		t[key] = fixed
		table.insert(repairs, `{path}.{key}: {number} -> {fixed}`)
	end
end

local function fixNumber(
	t: RawTable,
	key: string,
	default: number,
	min: number,
	max: number,
	path: string,
	repairs: { string }
)
	local value = t[key]
	if value == nil then
		t[key] = default
		return
	end
	if not isFiniteNumber(value) then
		t[key] = default
		table.insert(repairs, `{path}.{key}: not a number, reset to {default}`)
		return
	end
	local number = value :: number
	local fixed = math.clamp(number, min, max)
	if fixed ~= number then
		t[key] = fixed
		table.insert(repairs, `{path}.{key}: {number} -> {fixed}`)
	end
end

local function fixBoolean(t: RawTable, key: string, default: boolean, path: string, repairs: { string })
	if t[key] == nil then
		t[key] = default
	elseif type(t[key]) ~= "boolean" then
		t[key] = default
		table.insert(repairs, `{path}.{key}: not a boolean, reset to {default}`)
	end
end

local function fixString(
	t: RawTable,
	key: string,
	default: string,
	maxLength: number,
	path: string,
	repairs: { string }
)
	local value = t[key]
	if value == nil then
		t[key] = default
	elseif type(value) ~= "string" then
		t[key] = default
		table.insert(repairs, `{path}.{key}: not a string, reset`)
	elseif #(value :: string) > maxLength then
		t[key] = string.sub(value :: string, 1, maxLength)
		table.insert(repairs, `{path}.{key}: truncated`)
	end
end

-- Keeps only `[knownId] = true` entries of an id -> boolean set.
local function fixIdSet(t: RawTable, key: string, isKnown: (string) -> boolean, path: string, repairs: { string })
	local value = t[key]
	if value == nil then
		t[key] = {}
		return
	end
	if type(value) ~= "table" then
		t[key] = {}
		table.insert(repairs, `{path}.{key}: not a table, reset`)
		return
	end
	local set = value :: RawTable
	for id, flag in set do
		if type(id) ~= "string" or not isKnown(id :: string) or flag ~= true then
			set[id] = nil
			table.insert(repairs, `{path}.{key}: dropped {tostring(id)}`)
		end
	end
end

local function fixEmployees(t: RawTable, repairs: { string })
	local value = t.employees
	if value == nil then
		t.employees = {}
		return
	end
	if type(value) ~= "table" then
		t.employees = {}
		table.insert(repairs, "employees: not a table, reset")
		return
	end
	local kept: { Bonuses.EmployeeRecord } = {}
	local seen: { [string]: boolean } = {}
	for _, raw in value :: RawTable do
		local entry = if type(raw) == "table" then raw :: RawTable else nil
		local id = entry and entry.id
		local role = entry and entry.role
		local name = entry and entry.name
		local skill = entry and entry.skill
		if
			entry
			and type(id) == "string"
			and #(id :: string) > 0
			and #(id :: string) <= 64
			and not seen[id :: string]
			and type(role) == "string"
			and Employees.getRole(role :: string) ~= nil
			and #kept < Employees.MAX_ROSTER
		then
			seen[id :: string] = true
			local fixedSkill = if isFiniteNumber(skill)
				then math.clamp(math.floor(skill :: number), 1, Employees.MAX_SKILL)
				else 1
			table.insert(kept, {
				id = id :: string,
				role = role :: string,
				name = if type(name) == "string" then string.sub(name :: string, 1, 32) else "Employee",
				skill = fixedSkill,
			})
		else
			table.insert(repairs, "employees: dropped an invalid entry")
		end
	end
	t.employees = kept
end

-- After the employees and the fleet: a trip needs its driver and its truck.
local function fixDispatches(t: RawTable, repairs: { string })
	local value = t.dispatches
	local kept: { Dispatch.Trip } = {}
	local latest = os.time() + Dispatch.MAX_SECONDS
	for _, raw in if type(value) == "table" then value :: RawTable else {} do
		local trip: any = if type(raw) == "table" then raw else {}
		local driver, template = nil, nil
		for _, employee in t.employees :: { Bonuses.EmployeeRecord } do
			if employee.id == trip.employeeId and employee.role == Dispatch.ROLE then
				driver = employee
			end
		end
		if type(trip.templateId) == "string" then
			template = Contracts.get(trip.templateId)
		end
		if
			driver
			and template
			and Dispatch.tripOf(kept, driver.id) == nil
			and type(trip.vehicleId) == "string"
			and (t.fleet :: any).owned[trip.vehicleId] == true
			and not Dispatch.isTruckOut(kept, trip.vehicleId)
			and isFiniteNumber(trip.startedAt)
			and isFiniteNumber(trip.endsAt)
		then
			-- The pay is worked out anew: a saved number is never money by itself.
			local terms = Dispatch.terms(template, driver.skill)
			table.insert(kept, {
				employeeId = driver.id,
				vehicleId = trip.vehicleId,
				templateId = template.id,
				startedAt = math.min(trip.startedAt, latest),
				endsAt = math.min(trip.endsAt, latest),
				pay = terms.pay,
				xp = terms.xp,
				again = trip.again == true,
			})
		else
			table.insert(repairs, "dispatches: dropped an invalid entry")
		end
	end
	t.dispatches = kept
end

local function fixRecentPlaces(t: RawTable, repairs: { string })
	local value = t.recentPlaces
	local kept: { string } = {}
	if type(value) == "table" then
		for _, name in value :: RawTable do
			if type(name) == "string" and #(name :: string) <= 64 then
				HouseReservations.remember(kept, name :: string)
			else
				table.insert(repairs, "recentPlaces: dropped an invalid entry")
			end
		end
	elseif value ~= nil then
		table.insert(repairs, "recentPlaces: not a table, reset")
	end
	t.recentPlaces = kept
end

local function fixReceipts(t: RawTable, repairs: { string })
	local value = t.receipts
	local kept: { string } = {}
	if type(value) == "table" then
		for _, id in value :: RawTable do
			if type(id) == "string" then
				table.insert(kept, id :: string)
			else
				table.insert(repairs, "purchases.receipts: dropped an invalid entry")
			end
		end
	elseif value ~= nil then
		table.insert(repairs, "purchases.receipts: not a table, reset")
	end
	t.receipts = kept
end

local function section(t: RawTable, key: string, repairs: { string }): RawTable
	local value = t[key]
	if type(value) ~= "table" then
		local fresh: RawTable = {}
		t[key] = fresh
		if value ~= nil then
			table.insert(repairs, `{key}: not a table, reset`)
		end
		return fresh
	end
	return value :: RawTable
end

-- Repairs `data` in place so it matches ProfileData: fills missing fields from defaults,
-- resets wrong types, clamps numbers into range. Unknown extra fields are left alone so
-- that data written by a newer server version is not destroyed.
-- Returns the same table, now typed, and a list of human-readable repairs (empty when the
-- data was already valid; missing fields that were filled are not counted as repairs).
function Schema.normalize(data: RawTable): (ProfileData, { string })
	local repairs: { string } = {}
	local defaults = Schema.defaults()

	fixInteger(data, "version", Schema.VERSION, 1, math.huge, "", repairs)
	fixInteger(data, "money", defaults.money, 0, Schema.MAX_MONEY, "", repairs)

	local company = section(data, "company", repairs)
	fixString(company, "name", defaults.company.name, Schema.MAX_COMPANY_NAME_LENGTH, "company", repairs)
	fixInteger(company, "totalXp", 0, 0, Progression.getCurve().MAX_TOTAL_XP, "company", repairs)
	-- The level always follows total XP (also after a curve change in config).
	local derivedLevel = Progression.levelFor(company.totalXp :: number)
	if company.level ~= nil and company.level ~= derivedLevel then
		table.insert(repairs, `company.level: {tostring(company.level)} -> {derivedLevel} (from totalXp)`)
	end
	company.level = derivedLevel
	fixInteger(company, "foundedAt", defaults.company.foundedAt, 0, math.huge, "company", repairs)

	local stats = section(data, "stats", repairs)
	fixInteger(stats, "contractsCompleted", 0, 0, math.huge, "stats", repairs)
	fixInteger(stats, "contractsFailed", 0, 0, math.huge, "stats", repairs)
	fixInteger(stats, "lifetimeEarnings", 0, 0, math.huge, "stats", repairs)
	fixInteger(stats, "specialOrders", 0, 0, math.huge, "stats", repairs)
	for _, name in { "contractsByTemplate", "bestRush" } do
		local byTemplate = section(stats, name, repairs)
		for id, count in byTemplate do
			if type(id) ~= "string" or not isFiniteNumber(count) or (count :: number) < 0 then
				byTemplate[id] = nil
				table.insert(repairs, `stats.{name}: dropped {tostring(id)}`)
			else
				byTemplate[id] = math.floor(count :: number)
			end
		end
	end

	local fleet = section(data, "fleet", repairs)
	fixIdSet(fleet, "owned", function(id: string): boolean
		return Vehicles.get(id) ~= nil
	end, "fleet", repairs)
	local owned = fleet.owned :: RawTable
	owned[Vehicles.STARTER_ID] = true
	local selected = fleet.selected
	if type(selected) ~= "string" or owned[selected] ~= true then
		if selected ~= nil then
			table.insert(repairs, `fleet.selected: {tostring(selected)} -> {Vehicles.STARTER_ID}`)
		end
		fleet.selected = Vehicles.STARTER_ID
	end

	fixIdSet(data, "equipment", function(id: string): boolean
		return Equipment.get(id) ~= nil
	end, "", repairs)
	fixEmployees(data, repairs)
	fixDispatches(data, repairs)
	local daily = section(data, "daily", repairs)
	fixInteger(daily, "day", 0, 0, 1e6, "daily", repairs)
	fixInteger(daily, "streak", 0, 0, 1e6, "daily", repairs)
	local base = section(data, "base", repairs)
	for _, track in Base.TRACKS do
		fixInteger(base, track, 1, 1, #Base.STEPS[track], "base", repairs)
	end
	-- A bay for every truck the company already owns (nobody loses a truck to the yard).
	local trucks = 0
	for _ in owned do
		trucks += 1
	end
	base.Yard = math.max(base.Yard :: number, Base.yardFor(trucks))
	fixIdSet(data, "districts", function(id: string): boolean
		return Districts.get(id) ~= nil
	end, "", repairs)
	fixIdSet(data, "objectives", function(id: string): boolean
		return Objectives.get(id) ~= nil
	end, "", repairs)

	fixRecentPlaces(data, repairs)

	local purchases = section(data, "purchases", repairs)
	fixReceipts(purchases, repairs)
	fixNumber(purchases, "boostSeconds", 0, 0, Shop.MAX_BOOST_SECONDS, "purchases", repairs)
	fixInteger(purchases, "tows", 0, 0, Shop.MAX_TOWS, "purchases", repairs)

	local cosmetics = section(data, "cosmetics", repairs)
	-- Paid with Robux: a look this version does not know stays in the profile.
	fixIdSet(cosmetics, "owned", function(): boolean
		return true
	end, "cosmetics", repairs)
	local worn = section(cosmetics, "worn", repairs)
	for slot, id in worn do
		local look = if type(id) == "string" then Looks.get(id :: string) else nil
		-- Who has a pass is known only after the profile (PassSystem takes off what is not theirs). Levels never go down.
		local theirs = look and (look.pass ~= nil or look.level ~= nil or Looks.owns(cosmetics.owned :: any, look.id))
		if look == nil or look.slot ~= slot or not theirs then
			worn[slot] = nil
			table.insert(repairs, `cosmetics.worn: dropped {tostring(id)}`)
		end
	end

	local tutorial = section(data, "tutorial", repairs)
	fixInteger(tutorial, "step", defaults.tutorial.step, 1, 1000, "tutorial", repairs)
	fixBoolean(tutorial, "completed", defaults.tutorial.completed, "tutorial", repairs)
	fixBoolean(tutorial, "skipped", defaults.tutorial.skipped, "tutorial", repairs)

	local settings = section(data, "settings", repairs)
	for key, definition in SettingsConfig.DEFINITIONS do
		if definition.kind == "number" then
			fixNumber(settings, key, definition.default, definition.min, definition.max, "settings", repairs)
		else
			fixBoolean(settings, key, definition.default, "settings", repairs)
		end
	end

	return (data :: unknown) :: ProfileData, repairs
end

return Schema
