--!strict
-- Which house a new contract gets. Pure bookkeeping (no instances), so it can be unit tested:
-- PropertySystem owns one book and applies the result to the world.
--
-- A house is held by at most one contract. `reserve` picks uniformly at random among the
-- houses that are free right now, so a solo player is not always sent to the same house.
-- The random choice comes from `pick`, which tests replace with a fixed sequence.

-- Returns an index in 1..count.
export type Pick = (count: number) -> number

export type Book = {
	holders: { [string]: string }, -- house name -> contract id
	pick: Pick,
}

local HouseReservations = {}

local function randomPick(): Pick
	local rng = Random.new()
	return function(count: number): number
		return rng:NextInteger(1, count)
	end
end

function HouseReservations.new(pick: Pick?): Book
	return {
		holders = {},
		pick = pick or randomPick(),
	}
end

function HouseReservations.isFree(book: Book, name: string): boolean
	return book.holders[name] == nil
end

function HouseReservations.holder(book: Book, name: string): string?
	return book.holders[name]
end

-- The free houses among `names`, in the given order.
function HouseReservations.freeNames(book: Book, names: { string }): { string }
	local free: { string } = {}
	for _, name in names do
		if book.holders[name] == nil then
			table.insert(free, name)
		end
	end
	return free
end

-- Reserves one free house from `names` for `contractId` and returns its name, or nil when every
-- house is held. A held house is never handed out again until it is released.
function HouseReservations.reserve(book: Book, names: { string }, contractId: string): string?
	local free = HouseReservations.freeNames(book, names)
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
	local name = free[index]
	book.holders[name] = contractId
	return name
end

-- Frees every house held by `contractId` and returns their names (empty if it held none).
function HouseReservations.release(book: Book, contractId: string): { string }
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
