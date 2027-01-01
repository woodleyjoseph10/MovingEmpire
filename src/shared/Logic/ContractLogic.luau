--!strict
-- Pure contract rules shared by server (authoritative) and client (display).

local Contracts = require(script.Parent.Parent.Config.Contracts)
local Furniture = require(script.Parent.Parent.Config.Furniture)

export type ContractState = "Offered" | "Accepted" | "Loading" | "InTransit" | "Unloading" | "Completed"

-- What the server observes about an active contract.
export type Facts = {
	total: number,
	loaded: number,
	delivered: number,
	truckAtProperty: boolean,
	truckAtDestination: boolean,
}

local ORDER: { [ContractState]: number } = {
	Offered = 1,
	Accepted = 2,
	Loading = 3,
	InTransit = 4,
	Unloading = 5,
	Completed = 6,
}

local ContractLogic = {
	ORDER = ORDER,
}

-- Next state for an accepted contract. States only move forward: once a contract is in
-- transit it does not drop back to Loading if a box is taken off the truck.
-- Offered is left alone (accepting is an explicit player action) and Completed is final.
function ContractLogic.nextState(current: ContractState, facts: Facts): ContractState
	if ORDER[current] == ORDER.Offered or ORDER[current] == ORDER.Completed then
		return current
	end

	local candidate: ContractState
	if facts.total > 0 and facts.delivered >= facts.total then
		candidate = "Completed"
	elseif facts.delivered > 0 or (ORDER[current] >= ORDER.InTransit and facts.truckAtDestination) then
		candidate = "Unloading"
	elseif facts.total > 0 and facts.loaded >= facts.total and not facts.truckAtProperty then
		candidate = "InTransit"
	elseif facts.loaded > 0 then
		candidate = "Loading"
	else
		candidate = "Accepted"
	end

	if ORDER[candidate] > ORDER[current] then
		return candidate
	end
	return current
end

-- Whether the job's next move is at the back of the truck: put in what you carry, or take the next item out.
function ContractLogic.tailgateNext(state: ContractState, carrying: boolean, loaded: number): boolean
	if ORDER[state] < ORDER.Unloading then
		return carrying
	end
	return state == "Unloading" and not carrying and loaded > 0
end

-- Whether the back door of a first job's truck, which works itself, is open: while there is something to put in, and at
-- the drop-off.
function ContractLogic.selfDoor(state: ContractState, loaded: number, total: number): boolean
	return state == "Unloading" or (ORDER[state] < ORDER.InTransit and loaded < total)
end

-- The customer's rating, 5 down to 1, after `damage`: 1 for each item that fell off the truck, half for a wrapped one.
function ContractLogic.stars(damage: number): number
	return math.max(1, 5 - math.floor(damage))
end

-- What is left of a job's pay with this rating: a tenth less for every star lost.
function ContractLogic.ratedPay(pay: number, stars: number): number
	return math.floor(pay * (1 - 0.1 * (5 - stars)) + 0.5)
end

-- What a job of `count` items has paid once `loaded` of them have been on the truck; the rest comes on delivery.
function ContractLogic.loadPay(payout: number, count: number, loaded: number): number
	return payout * Contracts.LOADING_PERCENT * loaded // (100 * count)
end

function ContractLogic.itemCount(template: Contracts.ContractTemplate): number
	local count = 0
	for _, item in template.items do
		count += item.count
	end
	return count
end

-- Sum of the items' pay weights (a box is 1, a sofa 3; unknown items count 1).
function ContractLogic.itemWeight(template: Contracts.ContractTemplate): number
	local weight = 0
	for _, item in template.items do
		local definition = Furniture.get(item.furnitureId)
		weight += (if definition then definition.payWeight else 1) * item.count
	end
	return weight
end

-- Base pay for completing a template whose pickup and drop-off are `distance` studs apart
-- (before equipment and employee bonuses). Distance defaults to 0.
function ContractLogic.payout(template: Contracts.ContractTemplate, distance: number?): number
	local studs = math.max(0, distance or 0)
	local travel = math.floor(template.payPerStud * studs + 0.5)
	local items = math.floor(template.payPerItem * ContractLogic.itemWeight(template) + 0.5)
	return template.basePay + items + travel
end

return ContractLogic
