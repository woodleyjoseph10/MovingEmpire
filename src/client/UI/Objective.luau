--!strict
-- Pure: turns the player's contract view plus a little local context into the objective
-- line, a how-to hint for the player's input device, the step number and the waypoint target.
-- Display only; the server decides the real state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

export type Target = "property" | "truck" | "destination"

export type Context = {
	carrying: boolean,
	driving: boolean,
	-- Own truck is parked within reach of the property.
	truckNearProperty: boolean,
	-- Device the hints are written for (keyboard when nil).
	input: Enum.PreferredInput?,
}

export type Objective = {
	text: string,
	target: Target?,
	-- One short "how to" line for the current step.
	hint: string,
	-- 1..STEPS: get in the truck, drive there, load, deliver run, unload, done.
	step: number,
}

local Objective = {
	STEPS = 5,
}

type Keys = { interact: string, drop: string, exit: string, drive: string }

local KEYS: { [Enum.PreferredInput]: Keys } = {
	[Enum.PreferredInput.KeyboardAndMouse] = {
		interact = "press E",
		drop = "press G",
		exit = "press Space",
		drive = "press F",
	},
	[Enum.PreferredInput.Gamepad] = { interact = "press X", drop = "press B", exit = "press A", drive = "press Y" },
	[Enum.PreferredInput.Touch] = {
		interact = "tap the prompt",
		drop = "tap Put down",
		exit = "tap Jump",
		drive = "tap Drive",
	},
}

local function keysFor(input: Enum.PreferredInput?): Keys
	return (input and KEYS[input]) or KEYS[Enum.PreferredInput.KeyboardAndMouse]
end

local function make(text: string, target: Target?, hint: string, step: number): Objective
	return { text = text, target = target, hint = hint, step = step }
end

function Objective.describe(view: Types.ContractView, context: Context): Objective
	local keys = keysFor(context.input)
	local state = view.state
	if state == "Completed" then
		return make(`Job complete! Earned ${view.payout}.`, nil, "Your next job is on the Job Board.", 5)
	end
	if state == "Unloading" then
		if context.carrying then
			return make("Put it down on the pad.", "destination", `On the glowing pad: {keys.drop}.`, 5)
		elseif context.driving then
			return make("Park on the pad and get out.", "destination", `Stop, then {keys.exit}.`, 5)
		elseif view.loaded == 0 then
			-- The truck is empty but the job is not done: something was put down off the pad.
			return make("Move the items onto the pad.", "destination", `Item off the pad: {keys.interact}.`, 5)
		end
		return make("Unload your truck.", "truck", `Back of the truck: {keys.interact}.`, 5)
	end
	if state == "InTransit" or view.loaded >= view.total then
		if context.driving then
			return make(`Drive to {view.destinationName}.`, "destination", "Follow the yellow arrows.", 4)
		end
		return make("Get back in your truck.", "truck", `Driver's door: {keys.drive}.`, 4)
	end
	-- Accepted / Loading, with items still to load.
	if not context.truckNearProperty then
		if context.driving then
			return make(`Drive to {view.propertyName}.`, "property", "Follow the yellow arrows.", 2)
		end
		return make("Get in your truck.", "truck", `Driver's door: {keys.drive}.`, 1)
	end
	if context.driving then
		return make("Park and get out to load.", "property", `Stop near the house, then {keys.exit}.`, 3)
	end
	if context.carrying then
		return make("Load it into your truck.", "truck", `Back of the truck: {keys.interact}.`, 3)
	end
	return make(
		`Pick up the items at {view.propertyName}.`,
		"property",
		`Glowing item: {keys.interact}. Big pieces first.`,
		3
	)
end

-- Only the count that is moving: loading before the drive, deliveries after it.
function Objective.progressText(view: Types.ContractView): string
	if view.state == "Unloading" or view.state == "Completed" then
		return `Delivered {view.delivered}/{view.total}`
	end
	return `Loaded {view.loaded}/{view.total}   ·   Truck {math.floor(view.cargoUsed * 100 + 0.5)}% full`
end

-- How far the job has come, in [0, 1]: an item counts half once moved, fully once delivered.
function Objective.progressFraction(view: Types.ContractView): number
	if view.total <= 0 then
		return 0
	end
	return math.clamp((view.collected + view.delivered) / (2 * view.total), 0, 1)
end

return Objective
