--!strict
-- The saved player profile: its type, defaults, and the repair pass that runs on every load.
-- Later milestones add sections (vehicles, equipment, permissions, employees) as new fields;
-- additive fields need no migration because normalize() fills them from defaults.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Progression = require(ReplicatedStorage.Shared.Logic.Progression)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.Settings)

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
	MAX_COMPANY_NAME_LENGTH = 32,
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
		},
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
