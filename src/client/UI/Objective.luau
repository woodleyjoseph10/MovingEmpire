--!strict
-- Pure: turns the player's contract view plus a little local context into the objective
-- line, a how-to hint for the player's input device, the step number and the waypoint target.
-- Display only; the server decides the real state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

export type Target = "property" | "truck" | "destination" | "fallen"

export type Context = {
	carrying: boolean,
	driving: boolean,
	-- Own truck is parked within reach of the property.
	truckNearProperty: boolean,
	-- Own truck is on (or right beside) the drop-off pad.
	truckNearDestination: boolean,
	-- The back door of the truck is open.
	doorOpen: boolean,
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

type Keys = { interact: string, drop: string, exit: string, drive: string, door: string }

local KEYS: { [Enum.PreferredInput]: Keys } = {
	[Enum.PreferredInput.KeyboardAndMouse] = {
		interact = "press E",
		drop = "press G",
		exit = "press Space",
		drive = "press F",
		door = "press R",
	},
	[Enum.PreferredInput.Gamepad] = {
		interact = "press X",
		drop = "press B",
		exit = "press A",
		drive = "press Y",
		door = "press D-pad down",
	},
	[Enum.PreferredInput.Touch] = {
		interact = "tap the prompt",
		drop = "tap Put down",
		exit = "tap Jump",
		drive = "tap Drive",
		door = "tap the prompt",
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
	local function atDoor(text: string, step: number): Objective
		return make(text, "truck", `Back of the truck: {keys.door}.`, step)
	end
	if state == "Completed" then
		return make(`Job complete! Earned ${view.payout}.`, nil, "Your next job is on the Job Board.", 5)
	end
	local loading = state == "Accepted" or state == "Loading"
	local arrived = state == "Unloading" and context.truckNearDestination
	if context.driving and context.doorOpen and view.loaded > 0 and not arrived then
		return make(
			"Stop! The back door is open.",
			"truck",
			`Stop, {keys.exit} and close it.`,
			if loading then 3 else 4
		)
	end
	-- What fell off the truck goes back on it first.
	if context.carrying and view.mustLoad then
		return if context.doorOpen
			then make("Load it back into your truck.", "truck", `Back of the truck: {keys.interact}.`, 4)
			else atDoor("Open the back of your truck.", 4)
	elseif view.fallen and not context.carrying then
		if context.driving then
			return make("Your load fell off! Go back for it.", "fallen", `Stop next to it, then {keys.exit}.`, 4)
		end
		return make("Pick up what fell off the truck.", "fallen", `Glowing item: {keys.interact}.`, 4)
	end
	if
		state == "InTransit"
		or (loading and view.loaded >= view.total)
		or (state == "Unloading" and view.loaded > 0 and not context.carrying and not context.truckNearDestination)
	then
		if context.driving then
			return make(`Drive to {view.destinationName}.`, "destination", "Follow the yellow arrows.", 4)
		elseif context.doorOpen and view.loaded > 0 then
			return atDoor("Close the back door first.", 4)
		end
		return make("Get back in your truck.", "truck", `Driver's door: {keys.drive}.`, 4)
	end
	if state == "Unloading" then
		if context.carrying then
			return make("Put it down on the pad.", "destination", `On the glowing pad: {keys.drop}.`, 5)
		elseif context.driving then
			return make("Park by the pad and get out.", "destination", `Stop, then {keys.exit}.`, 5)
		elseif view.loaded == 0 then
			-- The truck is empty but the job is not done: something was put down off the pad.
			return make("Move the items onto the pad.", "destination", `Item off the pad: {keys.interact}.`, 5)
		end
		if not context.doorOpen then
			return atDoor("Open the back of your truck.", 5)
		end
		return make("Unload your truck.", "truck", `Back of the truck: {keys.interact}.`, 5)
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
	if not context.doorOpen then
		return atDoor("Open the back of your truck.", 3)
	end
	if context.carrying then
		return make("Load it into your truck.", "truck", `Back of the truck: {keys.interact}.`, 3)
	end
	return make(
		`Pick up the items at {view.propertyName}.`,
		"property",
		if #view.cargo > 1 then `Glowing item: {keys.interact}. Big pieces first.` else `Glowing item: {keys.interact}.`,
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
