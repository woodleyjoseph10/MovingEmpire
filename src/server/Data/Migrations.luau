--!strict
-- Ordered schema migrations. STEPS[n] upgrades a profile from version n to n + 1, in place.
-- Rules:
--   * Never edit a step once it has shipped; add a new one.
--   * Additive fields do not need a step (Schema.normalize fills them).
--   * Steps are for renames, moves, unit changes and removals.
-- When adding a step, bump Schema.VERSION to match.

local Types = require(game:GetService("ReplicatedStorage").Shared.Types)

type Result<T> = Types.Result<T>
type RawTable = { [unknown]: unknown }
export type Step = (data: RawTable) -> ()

local STEPS: { [number]: Step } = {
	-- [1] = function(data) ... end, -- v1 -> v2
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

return Migrations
