--!strict
-- Which places a new contract gets. Pure bookkeeping (no instances), so it can be unit tested:
-- PropertySystem owns one book and applies the result to the world.
--
-- A pickup is held by at most one contract. Contracts may share a drop-off, but a place is never
-- a pickup and a drop-off at the same time. Among the places allowed, the player gets one they
-- have never seen or, once they know them all, one of the POOL they have gone longest without seeing
-- (`recent`): always taking the very oldest would replay the same trips in the same order.
-- The random choice comes from `pick`, which tests replace with a fixed sequence.

-- Returns an index in 1..count.
export type Pick = (count: number) -> number

export type Book = {
	holders: { [string]: string }, -- pickup name -> contract id
	dropOffs: { [string]: string }, -- contract id -> drop-off name
	pick: Pick,
}

local HouseReservations = {
	-- Places remembered per player; more than any map has, so a renamed place drops out in time.
	MAX_RECENT = 100,
	-- Studs between a job's pickup and its drop-off, where the map allows it.
	MIN_DISTANCE = 150,
	-- How many of the longest unseen places the next one is drawn from. Measured on the M8 map: 1 repeats every
	-- trip in order, 2 cuts that to 1 in 8 (homes), 3 is no better and brings places back sooner.
	POOL = 2,
}

local function randomPick(): Pick
	local rng = Random.new()
	return function(count: number): number
		return rng:NextInteger(1, count)
	end
end

function HouseReservations.new(pick: Pick?): Book
	return {
		holders = {},
		dropOffs = {},
		pick = pick or randomPick(),
	}
end

function HouseReservations.isFree(book: Book, name: string): boolean
	if book.holders[name] ~= nil then
		return false
	end
	for _, dropOff in book.dropOffs do
		if dropOff == name then
			return false
		end
	end
	return true
end

function HouseReservations.holder(book: Book, name: string): string?
	return book.holders[name]
end

-- The free houses among `names`, in the given order.
function HouseReservations.freeNames(book: Book, names: { string }): { string }
	local free: { string } = {}
	for _, name in names do
		if HouseReservations.isFree(book, name) then
			table.insert(free, name)
		end
	end
	return free
end

-- Moves `name` to the end of `recent` (place names, the latest last).
function HouseReservations.remember(recent: { string }, name: string)
	local index = table.find(recent, name)
	if index then
		table.remove(recent, index)
	end
	table.insert(recent, name)
	while #recent > HouseReservations.MAX_RECENT do
		table.remove(recent, 1)
	end
end

-- One of `names`, chosen by `pick` among those never seen, or else among the POOL longest unseen.
local function choose(book: Book, names: { string }, recent: { string }?): string?
	local free: { string } = {}
	for _, name in names do
		if recent == nil or table.find(recent, name) == nil then
			table.insert(free, name)
		end
	end
	if #free == 0 and recent then
		for _, name in recent do
			if #free < HouseReservations.POOL and table.find(names, name) then
				table.insert(free, name)
			end
		end
	end
	local count = #free
	if count == 0 then
		return nil
	end
	-- Out-of-range, fractional or NaN picks are clamped, so a bad picker can never leave the
	-- free list.
	local picked = book.pick(count)
	if picked ~= picked then
		picked = 1
	end
	local index = math.clamp(math.floor(picked), 1, count)
	return free[index]
end

-- Reserves one free pickup from `names` for `contractId` and returns its name, or nil when none
-- is free. A held pickup is never handed out again until it is released.
function HouseReservations.reserve(book: Book, names: { string }, contractId: string, recent: { string }?): string?
	local name = choose(book, HouseReservations.freeNames(book, names), recent)
	if name then
		book.holders[name] = contractId
	end
	return name
end

-- The same for the drop-off, which other contracts may share but nobody may be collecting from.
function HouseReservations.reserveDropOff(
	book: Book,
	names: { string },
	contractId: string,
	recent: { string }?
): string?
	local open: { string } = {}
	for _, name in names do
		if book.holders[name] == nil then
			table.insert(open, name)
		end
	end
	local name = choose(book, open, recent)
	if name then
		book.dropOffs[contractId] = name
	end
	return name
end

-- Frees everything `contractId` holds and returns its pickups' names (empty if it held none).
function HouseReservations.release(book: Book, contractId: string): { string }
	book.dropOffs[contractId] = nil
	local released: { string } = {}
	for name, holder in book.holders do
		if holder == contractId then
			table.insert(released, name)
		end
	end
	for _, name in released do
		book.holders[name] = nil
	end
	table.sort(released)
	return released
end

return HouseReservations
