--!strict
-- Pure company progression maths, shared so the HUD can show the same numbers the server uses.
-- The server is authoritative: only CompanySystem changes total XP, and the level is always
-- derived from total XP with levelFor (never stored independently).

local ProgressionConfig = require(script.Parent.Parent.Config.Progression)

export type Curve = {
	BASE: number,
	EXPONENT: number,
	ROUND_TO: number,
	MAX_LEVEL: number,
	MAX_TOTAL_XP: number,
}

export type Progress = {
	level: number,
	totalXp: number,
	-- XP earned since reaching `level`.
	xpIntoLevel: number,
	-- XP needed to go from `level` to the next one; 0 at the maximum level.
	xpForLevel: number,
	isMaxLevel: boolean,
}

local Progression = {}

local curve: Curve = ProgressionConfig
-- thresholds[L] = total XP needed to reach level L (thresholds[1] = 0).
local thresholds: { number } = {}

local function isFiniteNumber(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Turns any value into a valid total XP: a whole number in [0, MAX_TOTAL_XP].
-- Non-numbers, NaN, infinities and negatives become 0; fractions are floored.
function Progression.sanitizeXp(value: unknown): number
	if not isFiniteNumber(value) then
		return 0
	end
	return math.clamp(math.floor(value :: number), 0, curve.MAX_TOTAL_XP)
end

local function clampLevel(level: unknown): number
	if not isFiniteNumber(level) then
		return 1
	end
	return math.clamp(math.floor(level :: number), 1, curve.MAX_LEVEL)
end

local function rawXpToNext(level: number): number
	local step = math.max(1, curve.ROUND_TO)
	local value = curve.BASE * level ^ curve.EXPONENT
	return math.max(step, math.floor(value / step + 0.5) * step)
end

-- XP needed to go from `level` to `level + 1`; 0 at (or above) the maximum level.
-- Invalid levels are treated as level 1.
function Progression.xpToNext(level: number): number
	local valid = clampLevel(level)
	if valid >= curve.MAX_LEVEL then
		return 0
	end
	return rawXpToNext(valid)
end

-- Total XP needed to reach `level` from zero.
function Progression.totalXpFor(level: number): number
	return thresholds[clampLevel(level)]
end

-- The level a company with `totalXp` is at. Invalid input counts as 0 XP (level 1).
function Progression.levelFor(totalXp: number): number
	local xp = Progression.sanitizeXp(totalXp)
	-- Binary search for the highest level whose threshold is <= xp.
	local low, high = 1, curve.MAX_LEVEL
	while low < high do
		local mid = (low + high + 1) // 2
		if thresholds[mid] <= xp then
			low = mid
		else
			high = mid - 1
		end
	end
	return low
end

-- Everything the HUD needs about a total XP value.
function Progression.progress(totalXp: number): Progress
	local xp = Progression.sanitizeXp(totalXp)
	local level = Progression.levelFor(xp)
	local isMax = level >= curve.MAX_LEVEL
	return {
		level = level,
		totalXp = xp,
		xpIntoLevel = if isMax then 0 else xp - thresholds[level],
		xpForLevel = Progression.xpToNext(level),
		isMaxLevel = isMax,
	}
end

-- Adds `amount` to `totalXp`. Returns the new total and the levels before and after, so the
-- caller can announce a level-up (newLevel may be several levels above oldLevel).
-- Invalid or non-positive amounts add nothing.
function Progression.award(totalXp: number, amount: number): (number, number, number)
	local before = Progression.sanitizeXp(totalXp)
	local add = if isFiniteNumber(amount) and amount > 0 then math.floor(amount) else 0
	local after = math.min(before + add, curve.MAX_TOTAL_XP)
	return after, Progression.levelFor(before), Progression.levelFor(after)
end

-- Rebuilds the level table from a curve. Used once at load with the shipped config; tests
-- may call it with another curve and must restore the default afterwards.
function Progression.setCurve(newCurve: Curve)
	assert(newCurve.MAX_LEVEL >= 1 and newCurve.MAX_LEVEL % 1 == 0, "MAX_LEVEL must be a whole number >= 1")
	assert(newCurve.BASE > 0 and newCurve.EXPONENT >= 0, "BASE must be positive")
	curve = newCurve
	table.clear(thresholds)
	thresholds[1] = 0
	for level = 2, curve.MAX_LEVEL do
		thresholds[level] = thresholds[level - 1] + rawXpToNext(level - 1)
	end
end

function Progression.getCurve(): Curve
	return curve
end

Progression.DEFAULT_CURVE = ProgressionConfig :: Curve
Progression.setCurve(ProgressionConfig)

return Progression
