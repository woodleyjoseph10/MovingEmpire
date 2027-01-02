--!strict
-- Pure rules of a special order: has the player still earned the tip? The server runs them (ContractSystem, CrashSystem).
-- Rush: everything delivered before the time is over. Fragile: fewer than HITS hits. Losing costs the tip, nothing else.

local SpecialOrders = require(script.Parent.Parent.Config.SpecialOrders)

export type Kind = "Rush" | "Fragile"

export type Order = {
	kind: Kind,
	-- Rush: how long there is, and when it ends (server time) once the first item was picked up.
	seconds: number,
	endsAt: number?,
	-- Fragile: hits that are left.
	hitsLeft: number,
	missed: boolean,
}

-- How a rush order that was made in time went: seconds left, and the player's record before it (nil: the first one).
export type Record = { left: number, best: number? }

-- Speeds of a truck in the last moment, oldest first.
export type Track = { { at: number, speed: number } }

local SpecialOrder = {}

-- Time for a rush order. `drive`: seconds of the way by road (Route.find).
function SpecialOrder.rushSeconds(items: number, drive: number, truckSpeed: number): number
	local slower = math.max(1, SpecialOrders.RUSH_TRUCK_SPEED / truckSpeed)
	return math.ceil(
		SpecialOrders.RUSH_SECONDS
			+ SpecialOrders.RUSH_ITEM_SECONDS * items
			+ SpecialOrders.RUSH_DRIVE_FACTOR * drive * slower
	)
end

function SpecialOrder.new(kind: Kind, seconds: number): Order
	return { kind = kind, seconds = seconds, endsAt = nil, hitsLeft = SpecialOrders.HITS, missed = false }
end

-- Runs the clock of a rush order. `started`: an item was picked up; `done`: all are delivered. True when the time has
-- just run out.
function SpecialOrder.tick(order: Order, now: number, started: boolean, done: boolean): boolean
	if order.kind ~= "Rush" or order.missed or done or not started then
		return false
	end
	local endsAt = order.endsAt or now + order.seconds
	order.endsAt = endsAt
	order.missed = now >= endsAt
	return order.missed
end

-- Something hit the load. True if that counted.
function SpecialOrder.hit(order: Order): boolean
	if order.kind ~= "Fragile" or order.missed then
		return false
	end
	order.hitsLeft -= 1
	order.missed = order.hitsLeft <= 0
	return true
end

-- What comes on top of `pay` when the job is done.
function SpecialOrder.tip(order: Order?, pay: number): number
	return if order and not order.missed then pay * SpecialOrders.TIP_PERCENT // 100 else 0
end

-- Whole seconds left on the clock of a rush order that was just made, as the job card shows them; nil for any other.
function SpecialOrder.left(order: Order?, now: number): number?
	if order == nil or order.kind ~= "Rush" or order.missed or order.endsAt == nil then
		return nil
	end
	return math.max(1, math.ceil(order.endsAt - now))
end

-- Notes the speed of a truck; true if it lost so much at once that this was a crash and no braking.
function SpecialOrder.isCrash(track: Track, now: number, speed: number): boolean
	while track[1] and now - track[1].at > SpecialOrders.CRASH_SECONDS do
		table.remove(track, 1)
	end
	local fastest = speed
	for _, past in track do
		fastest = math.max(fastest, past.speed)
	end
	table.insert(track, { at = now, speed = speed })
	return fastest - speed >= SpecialOrders.CRASH_SPEED
end

return SpecialOrder
