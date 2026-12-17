--!strict
-- Ordered schema migrations. STEPS[n] upgrades a profile from version n to n + 1, in place.
-- Rules:
--   * Never edit a step once it has shipped; add a new one.
--   * Additive fields do not need a step (Schema.normalize fills them).
--   * Steps are for renames, moves, unit changes and removals.
-- When adding a step, bump Schema.VERSION to match.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Progression = require(ReplicatedStorage.Shared.Logic.Progression)
local Types = require(ReplicatedStorage.Shared.Types)

type Result<T> = Types.Result<T>
type RawTable = { [unknown]: unknown }
export type Step = (data: RawTable) -> ()

local STEPS: { [number]: Step } = {
	-- v1 -> v2 (M2): company.xp becomes company.totalXp (lifetime XP, never spent), and the
	-- level is derived from it. Missing or malformed XP becomes 0. Stats are untouched.
	[1] = function(data: RawTable)
		local company = data.company
		if type(company) ~= "table" then
			return -- Schema.normalize rebuilds a missing or broken company section
		end
		local section = company :: RawTable
		local totalXp = Progression.sanitizeXp(section.xp)
		section.totalXp = totalXp
		section.xp = nil
		section.level = Progression.levelFor(totalXp)
	end,
}

local Migrations = {
	STEPS = STEPS,
}

-- Brings `data` up to `targetVersion`. A profile with no version field is treated as v1, the
-- first shipped version. A profile *newer* than the target is refused: loading it would let
-- this (older) server overwrite fields it does not understand.
-- Returns the version the data ended at.
function Migrations.run(data: RawTable, targetVersion: number, steps: { [number]: Step }?): Result<number>
	local useSteps = steps or STEPS
	local raw = data.version
	local version = if raw == nil then 1 else raw
	if type(version) ~= "number" or version ~= version or version < 1 or version % 1 ~= 0 then
		return { ok = false, err = `invalid profile version {tostring(raw)}` }
	end
	local current = version :: number
	if current > targetVersion then
		return { ok = false, err = `profile version {current} is newer than server version {targetVersion}` }
	end
	while current < targetVersion do
		local step = useSteps[current]
		if step == nil then
			return { ok = false, err = `missing migration step from version {current}` }
		end
		local ok, err = pcall(step, data)
		if not ok then
			return { ok = false, err = `migration from version {current} failed: {err}` }
		end
		current += 1
		data.version = current
	end
	data.version = current
	return { ok = true, value = current }
end

local function deepCopy(source: RawTable): RawTable
	local copy: RawTable = {}
	for key, value in source do
		copy[key] = if type(value) == "table" then deepCopy(value :: RawTable) else value
	end
	return copy
end

-- All-or-nothing migration of a loaded profile: runs the steps on a deep copy and only
-- replaces the contents of `raw` if every step succeeded. On failure `raw` is left exactly as
-- it was loaded, so the caller can release the profile without saving a half-migrated one.
function Migrations.apply(raw: RawTable, targetVersion: number, steps: { [number]: Step }?): Result<number>
	local working = deepCopy(raw)
	local result = Migrations.run(working, targetVersion, steps)
	if not result.ok then
		return result
	end
	table.clear(raw)
	for key, value in working do
		raw[key] = value
	end
	return result
end

return Migrations
