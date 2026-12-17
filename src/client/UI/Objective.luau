--!strict
-- Pure: turns the player's contract view plus a little local context into the objective
-- line and the waypoint target. Display only; the server decides the real state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

export type Target = "property" | "truck" | "destination"

export type Context = {
	carrying: boolean,
	driving: boolean,
	-- Own truck is parked within reach of the property.
	truckNearProperty: boolean,
}

export type Objective = {
	text: string,
	target: Target?,
}

local Objective = {}

function Objective.describe(view: Types.ContractView, context: Context): Objective
	local state = view.state
	if state == "Completed" then
		return { text = `Job complete! Earned ${view.payout}.`, target = nil }
	end
	if state == "InTransit" then
		return { text = `Drive to {view.destinationName}.`, target = "destination" }
	end
	if state == "Unloading" then
		if context.carrying then
			return { text = "Put the box down in the drop-off zone.", target = "destination" }
		elseif context.driving then
			return { text = "Park in the drop-off zone and get out to unload.", target = "destination" }
		end
		return { text = "Unload the boxes from your truck.", target = "truck" }
	end
	-- Accepted / Loading
	if view.loaded >= view.total then
		return { text = `Drive to {view.destinationName}.`, target = "destination" }
	end
	if not context.truckNearProperty then
		if context.driving then
			return { text = `Drive to {view.propertyName}.`, target = "property" }
		end
		return { text = "Get in your truck at the depot.", target = "truck" }
	end
	if context.carrying then
		return { text = "Load the box into your truck.", target = "truck" }
	end
	return { text = "Carry the boxes to your truck.", target = "property" }
end

function Objective.progressText(view: Types.ContractView): string
	return `Collected {view.collected}/{view.total}   Loaded {view.loaded}/{view.total}   Delivered {view.delivered}/{view.total}`
end

return Objective
