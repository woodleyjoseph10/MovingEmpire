--!strict
-- What a job's customer says. Pure: JobNpcSystem picks the line for the contract's state and
-- shows it in the customer's speech bubble.

local ContractLogic = require(script.Parent.ContractLogic)

-- One kind of item the customer asks for: lower-case singular noun ("sofa") and how many.
export type ItemLine = { noun: string, count: number }

export type Context = {
	customerName: string,
	destinationName: string,
	-- What has to move, in job order.
	items: { ItemLine },
	-- True when any piece is furniture (not only boxes): the customer adds a packing tip.
	furniture: boolean,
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
	if count == 1 then
		return `1 {noun}`
	elseif string.sub(noun, -1) == "x" then
		return `{count} {noun}es`
	elseif string.sub(noun, -1) == "f" then
		return `{count} {string.sub(noun, 1, -2)}ves`
	end
	return `{count} {noun}s`
end

-- "3 boxes" / "a sofa, an armchair and 4 boxes". Single furniture pieces read "a sofa".
function Dialogue.listItems(items: { ItemLine }, furniture: boolean): string
	local parts: { string } = {}
	for _, line in items do
		if furniture and line.count == 1 then
			local article = if string.find(string.sub(line.noun, 1, 1), "[aeiou]") then "an" else "a"
			table.insert(parts, `{article} {line.noun}`)
		else
			table.insert(parts, plural(line.count, line.noun))
		end
	end
	if #parts <= 1 then
		return parts[1] or "a few things"
	end
	return `{table.concat(parts, ", ", 1, #parts - 1)} and {parts[#parts]}`
end

-- Spoken when the customer appears at the pickup house.
function Dialogue.greeting(context: Context): string
	return `Over here! I'm {context.customerName}. Thanks for coming!`
end

-- Spoken when a player talks to the customer (the Talk prompt).
function Dialogue.talk(state: ContractLogic.ContractState, context: Context): string
	local items = Dialogue.listItems(context.items, context.furniture)
	if state == "Accepted" or state == "Loading" then
		local tip = if context.furniture
			then "Load the big pieces first, they take the most room!"
			else "Please handle them with care!"
		return `I need {items} moved to {context.destinationName}. {tip}`
	elseif state == "InTransit" then
		return `See you at {context.destinationName}!`
	elseif state == "Unloading" then
		return if context.furniture
			then "You made it! Bring everything onto the drop-off pad, the furniture too."
			else "You made it! Just put everything on the drop-off pad."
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
