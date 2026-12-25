--!strict
-- What a company can build on its lot (docs/COMPANY_BASE.md): the office gives crew places and better pay, the
-- truck yard gives room for more trucks. Steps are bought one after another; a step's numbers are its totals, not
-- what it adds to the step before. The saved profile holds the step reached per track (`base`).
-- What a step looks like is in ServerStorage.CompanyLots (tools/city/BuildCityRoads.luau), `<track><index>` per lot.

local Equipment = require(script.Parent.Equipment)

export type Step = {
	id: string,
	track: string,
	index: number,
	displayName: string,
	description: string,
	price: number,
	requiredLevel: number,
	-- Crew places on top of what the company level gives (Employees.CAPACITY).
	crew: number,
	-- Trucks the company can own.
	bays: number,
	effect: Equipment.Effect,
}

-- Track id -> step reached (1 = what every company starts with).
export type Progress = { [string]: number }

local function step(
	track: string,
	index: number,
	name: string,
	description: string,
	level: number,
	price: number,
	crew: number,
	bays: number,
	effect: Equipment.Effect
): Step
	return {
		id = track .. index,
		track = track,
		index = index,
		displayName = name,
		description = description,
		requiredLevel = level,
		price = price,
		crew = crew,
		bays = bays,
		effect = effect,
	}
end

-- Prices are 4 to 10 jobs of the tier where the step unlocks, like everything else (docs/M3_PROGRESSION.md).
local OFFICE: { Step } = {
	step("Office", 1, "Small Office", "Where every company starts.", 1, 0, 0, 0, {}),
	step("Office", 2, "Bigger Office", "Crew places +1 · Pay +5%", 4, 5000, 1, 0, { payoutBonus = 0.05 }),
	step("Office", 3, "Two-Floor Office", "Crew places +2 · Pay +10%", 8, 14000, 2, 0, { payoutBonus = 0.10 }),
	step("Office", 4, "Headquarters", "Crew places +3 · Pay +15%", 13, 35000, 3, 0, { payoutBonus = 0.15 }),
}
local YARD: { Step } = {
	step("Yard", 1, "Two-Bay Yard", "Room for 2 trucks.", 1, 0, 0, 2, {}),
	step("Yard", 2, "Three-Bay Yard", "Room for 3 trucks.", 2, 1500, 0, 3, {}),
	step("Yard", 3, "Four-Bay Yard", "Room for 4 trucks.", 5, 5000, 0, 4, {}),
	step("Yard", 4, "Five-Bay Yard", "Room for 5 trucks.", 8, 9000, 0, 5, {}),
	step(
		"Yard",
		5,
		"Truck Garage",
		"A roof over 5 trucks · Truck speed +5%",
		14,
		30000,
		0,
		5,
		{ truckSpeedBonus = 0.05 }
	),
}

local Base = {
	TRACKS = { "Office", "Yard" },
	STEPS = { Office = OFFICE, Yard = YARD } :: { [string]: { Step } },
}

function Base.start(): Progress
	return { Office = 1, Yard = 1 }
end

-- The step a company has reached on a track.
function Base.current(progress: Progress, track: string): Step
	local steps = Base.STEPS[track]
	return steps[math.clamp(progress[track] or 1, 1, #steps)]
end

-- The step that comes after it, or nil at the end of the track.
function Base.next(progress: Progress, track: string): Step?
	return Base.STEPS[track][Base.current(progress, track).index + 1]
end

function Base.get(id: string): Step?
	for _, steps in Base.STEPS do
		for _, candidate in steps do
			if candidate.id == id then
				return candidate
			end
		end
	end
	return nil
end

function Base.crew(progress: Progress): number
	return Base.current(progress, "Office").crew
end

function Base.bays(progress: Progress): number
	return Base.current(progress, "Yard").bays
end

-- The first yard with room for `trucks`: companies from before the yard had steps keep a bay for every truck.
function Base.yardFor(trucks: number): number
	for _, candidate in YARD do
		if candidate.bays >= trucks then
			return candidate.index
		end
	end
	return #YARD
end

return Base
