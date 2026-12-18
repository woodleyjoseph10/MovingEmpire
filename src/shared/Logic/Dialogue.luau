--!strict
-- What a job's customer says. Pure: JobNpcSystem picks the line for the contract's state and
-- shows it in the customer's speech bubble.

local ContractLogic = require(script.Parent.ContractLogic)

export type Context = {
	customerName: string,
	itemCount: number,
	destinationName: string,
	-- "box", "crate"...: the job's main item, singular.
	itemNoun: string,
}

local Dialogue = {}

-- First names for customers (and new hires' fallback), picked by Dialogue.pickName.
Dialogue.NAMES = {
	"Maya",
	"Leo",
	"Priya",
	"Sam",
	"Rosa",
	"Kenji",
	"Ada",
	"Omar",
	"Nina",
	"Theo",
	"Zara",
	"Felix",
}

function Dialogue.pickName(seed: number): string
	return Dialogue.NAMES[(math.abs(math.floor(seed)) % #Dialogue.NAMES) + 1]
end

local function plural(count: number, noun: string): string
	return if count == 1 then `1 {noun}` else `{count} {noun}{if string.sub(noun, -1) == "x" then "es" else "s"}`
end

-- Spoken when the customer appears at the pickup house.
function Dialogue.greeting(context: Context): string
	return `Over here! I'm {context.customerName}. Thanks for coming!`
end

-- Spoken when a player talks to the customer (the Talk prompt).
function Dialogue.talk(state: ContractLogic.ContractState, context: Context): string
	local items = plural(context.itemCount, context.itemNoun)
	if state == "Accepted" or state == "Loading" then
		return `I need {items} moved to {context.destinationName}. Please handle them with care!`
	elseif state == "InTransit" then
		return `See you at {context.destinationName}!`
	elseif state == "Unloading" then
		return "You made it! Just put everything on the drop-off pad."
	elseif state == "Completed" then
		return "Everything's here. Thank you so much!"
	end
	return "Hello!"
end

-- Spoken when the job moves to a new state; nil = stay quiet.
function Dialogue.reaction(state: ContractLogic.ContractState, context: Context): string?
	if state == "Loading" then
		return "Careful, those are heavy!"
	elseif state == "InTransit" then
		return `That's everything! I'll meet you at {context.destinationName}.`
	elseif state == "Unloading" then
		return "There's my stuff! Right onto the pad, please."
	elseif state == "Completed" then
		return "Perfect, not a scratch! Thank you!"
	end
	return nil
end

return Dialogue
