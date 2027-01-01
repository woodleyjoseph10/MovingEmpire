--!strict
-- Pure: one player's Job Board. It has a place for each job type. A finished job leaves its place empty until
-- `readyAt`; then the next version of that job type comes in, with its own name and load (Contracts.version).
-- An abandoned job keeps its place.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)

export type Offer = {
	id: string,
	template: Contracts.ContractTemplate,
	version: number,
	-- Money this job has already paid for loading. It stays when the job is abandoned, so nothing is paid twice.
	advance: number,
	-- Set while the place is empty: when the next job comes.
	readyAt: number?,
}

local JobBoard = {}

local function put(offer: Offer, version: number)
	offer.id = HttpService:GenerateGUID(false)
	offer.version = version
	offer.template = Contracts.version(offer.template.id, version) or offer.template
	offer.advance = 0
	offer.readyAt = nil
end

-- A job type starts with its first version until the player has done one (`done`: how many of each), then with any.
function JobBoard.new(done: { [string]: number }): { Offer }
	local board: { Offer } = {}
	for _, template in Contracts.list() do
		local offer: Offer = { id = "", template = template, version = 1, advance = 0 }
		put(offer, if (done[template.id] or 0) > 0 then math.random(Contracts.versionCount(template.id)) else 1)
		table.insert(board, offer)
	end
	return board
end

function JobBoard.finish(board: { Offer }, offerId: string, readyAt: number)
	for _, offer in board do
		if offer.id == offerId then
			offer.readyAt = readyAt
		end
	end
end

-- Fills the places whose time has come. With `canTake`, the next job the player can do comes at once when nothing on
-- the board is one: nobody has to wait with nothing to do. True if anything changed.
function JobBoard.restock(board: { Offer }, now: number, canTake: ((Contracts.ContractTemplate) -> boolean)?): boolean
	local changed = false
	local function fill(offer: Offer)
		put(offer, offer.version % Contracts.versionCount(offer.template.id) + 1)
		changed = true
	end
	for _, offer in board do
		if offer.readyAt and now >= offer.readyAt then
			fill(offer)
		end
	end
	if canTake then
		local soonest: Offer? = nil
		for _, offer in board do
			if canTake(offer.template) then
				if offer.readyAt == nil then
					return changed
				elseif soonest == nil or offer.readyAt < (soonest.readyAt :: number) then
					soonest = offer
				end
			end
		end
		if soonest then
			fill(soonest)
		end
	end
	return changed
end

return JobBoard
