--!strict
-- The purchase numbers a profile remembers, so a receipt that Roblox sends again is never paid twice.
-- Roblox repeats a receipt only until it is answered, so the latest ones are enough.

local KEEP = 200

local Receipts = { KEEP = KEEP }

function Receipts.has(list: { string }, purchaseId: string): boolean
	return table.find(list, purchaseId) ~= nil
end

function Receipts.add(list: { string }, purchaseId: string)
	table.insert(list, purchaseId)
	while #list > KEEP do
		table.remove(list, 1)
	end
end

return Receipts
