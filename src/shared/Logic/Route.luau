--!strict
-- Pure: the fastest way for a truck over the roads of the city plan, as a line on the right-hand side of the road.
-- Points are on the ground plane as (x, z). Trucks may use every road, alleys and dead ends too, and turn round anywhere.

local CityLayout = require(script.Parent.Parent.Config.CityLayout)
local CityPath = require(script.Parent.CityPath)
local TrafficLogic = require(script.Parent.TrafficLogic)

-- A road between two junctions, in one direction. `twin` is the other direction.
export type Edge = {
	from: number,
	to: number,
	twin: number,
	class: CityLayout.RoadClass,
	points: { Vector2 },
	length: number,
}
type Station = { node: number, at: number }
type Leg = { edge: Edge, first: number, last: number }

-- Studs per second a truck keeps up on each kind of road.
local SPEED: { [CityLayout.RoadClass]: number } = { Avenue = 40, Street = 38, Home = 34, Alley = 20 }
-- Seconds lost by a turn at a junction, by turning round there, and by turning round or crossing an avenue at the start.
local TURN, TURN_BACK, TURN_FIRST = 2.5, 10, 6
-- The line leaves its lane this far before a junction and rounds the corner.
local TRIM = 20
-- Anything further than this from its lane (a driveway, a lot) gets a line to the road.
local BESIDE = 14

local Route = {}

-- The part of a line between two distances along it.
local function cut(points: { Vector2 }, first: number, last: number): { Vector2 }
	local result = { TrafficLogic.at(points, first) }
	local walked = 0
	for index = 2, #points do
		walked += (points[index] - points[index - 1]).Magnitude
		if walked > first + 0.01 and walked < last - 0.01 then
			table.insert(result, points[index])
		end
	end
	table.insert(result, TrafficLogic.at(points, last))
	return result
end

-- Distance along a line of the place nearest to a point, and how far away that is.
local function nearest(points: { Vector2 }, point: Vector2): (number, number)
	local along, best, walked = 0, math.huge, 0
	for index = 2, #points do
		local step = points[index] - points[index - 1]
		local t = math.clamp((point - points[index - 1]):Dot(step) / step:Dot(step), 0, 1)
		local distance = (points[index - 1] + step * t - point).Magnitude
		if distance < best then
			along, best = walked + step.Magnitude * t, distance
		end
		walked += step.Magnitude
	end
	return along, best
end

local function heading(points: { Vector2 }, along: number): Vector2
	return (TrafficLogic.at(points, along + 1) - TrafficLogic.at(points, along - 1)).Unit
end

-- Every road of the plan, cut at its junctions, in both directions.
function Route.network(): { Edge }
	local lines: { { CityPath.Piece } } = {}
	for index, road in CityLayout.ROADS do
		lines[index] = CityPath.centreline(road.points, road.bend)
	end
	local nodes: { Vector2 } = {}
	local function node(at: Vector2)
		for _, known in nodes do
			if (known - at).Magnitude < 4 then
				return
			end
		end
		table.insert(nodes, at)
	end
	for i, line in lines do
		node(line[1].from)
		node(line[#line].to)
		for j = i + 1, #lines do
			for _, at in CityPath.meetings(line, lines[j]) do
				node(at)
			end
		end
	end

	local edges: { Edge } = {}
	for index, line in lines do
		local centre = { line[1].from }
		for _, piece in line do
			table.insert(centre, piece.to)
		end
		-- Where this road passes its junctions; City Square passes its first one twice.
		local stations: { Station } = {}
		local walked = 0
		for _, piece in line do
			local length = (piece.to - piece.from).Magnitude
			for number, at in nodes do
				local along, distance = nearest({ piece.from, piece.to }, at)
				if distance < 1.5 then
					table.insert(stations, { node = number, at = walked + along })
				end
			end
			walked += length
		end
		table.sort(stations, function(a: Station, b: Station): boolean
			return a.at < b.at
		end)
		local last = stations[1]
		for k = 2, #stations do
			local station = stations[k]
			if station.at - last.at < 4 then
				continue
			end
			local points = cut(centre, last.at, station.at)
			local back: { Vector2 } = {}
			for p = #points, 1, -1 do
				table.insert(back, points[p])
			end
			local class, length = CityLayout.ROADS[index].class, station.at - last.at
			for _, one in
				{
					{ from = last.node, to = station.node, twin = #edges + 2, points = points },
					{ from = station.node, to = last.node, twin = #edges + 1, points = back },
				}
			do
				table.insert(edges, {
					from = one.from,
					to = one.to,
					twin = one.twin,
					class = class,
					points = one.points,
					length = length,
				})
			end
			last = station
		end
	end
	return edges
end

local function turn(edges: { Edge }, a: number, b: number): number
	local into, out = heading(edges[a].points, edges[a].length), heading(edges[b].points, 0)
	local straight = into:Dot(out)
	return if edges[a].twin == b or straight < -0.7 then TURN_BACK elseif straight > 0.7 then 0 else TURN
end

-- A place on a company lot is reached through the lot's gate.
local function gate(point: Vector2): Vector2?
	for _, lot in CityLayout.LOTS do
		local from = point - lot.center
		if math.abs(from.X) < lot.size.X / 2 and math.abs(from.Y) < lot.size.Y / 2 then
			return lot.center + Vector2.new(CityLayout.GATE_X, 2 - lot.size.Y / 2)
		end
	end
	return nil
end

local function closest(edges: { Edge }, point: Vector2): (number, number)
	local edge, along, best = 1, 0, math.huge
	for number, one in edges do
		local at, distance = nearest(one.points, point)
		if distance < best - 0.01 then
			edge, along, best = number, at, distance
		end
	end
	return edge, along
end

-- The legs of the way in lanes, with rounded corners.
local function draw(legs: { Leg }): { Vector2 }
	local result: { Vector2 } = {}
	local before: Vector2? = nil -- the heading at the end of the last leg
	for number, leg in legs do
		local edge = leg.edge
		local room = (leg.last - leg.first) / 2
		local first = leg.first + (if number > 1 then math.min(TRIM, room) else 0)
		local last = leg.last - (if number < #legs then math.min(TRIM, room) else 0)
		local offset = CityLayout.LANES[edge.class][1]
		local count = math.max(math.ceil((last - first) / 6), 1)
		for step = 0, count do
			local along = first + (last - first) * step / count
			local direction = heading(edge.points, along)
			local point = TrafficLogic.at(edge.points, along) + TrafficLogic.rightOf(direction) * offset
			if step == 0 and before then
				local a = result[#result]
				local cross = before:Cross(direction)
				local corner = (a + point) / 2
				if math.abs(cross) > 0.3 then
					corner = a + before * math.clamp((point - a):Cross(direction) / cross, 0, TRIM * 2)
				elseif before:Dot(direction) < 0 then
					corner += before * TRIM * 1.5
				end
				for part = 1, 7 do
					local t = part / 8
					table.insert(result, a:Lerp(corner, t):Lerp(corner:Lerp(point, t), t))
				end
			end
			table.insert(result, point)
		end
		before = heading(edge.points, last)
	end
	return result
end

-- The fastest way and the seconds it takes. `facing`: where the truck points, so that turning round counts.
function Route.find(edges: { Edge }, start: Vector2, goal: Vector2, facing: Vector2?): ({ Vector2 }, number)
	local startGate, goalGate = gate(start), gate(goal)
	local from, to = startGate or start, goalGate or goal
	local startEdge, startAt = closest(edges, from)
	local goalEdge, goalAt = closest(edges, to)

	-- Seconds until the end of each edge, and the edge before it.
	local seconds: { [number]: number } = {}
	local previous: { [number]: number } = {}
	local begin: { [number]: { at: number, seconds: number } } = {}
	for _, number in { startEdge, edges[startEdge].twin } do
		local edge = edges[number]
		local at = if number == startEdge then startAt else edge.length - startAt
		local direction = heading(edge.points, at)
		local side = (from - TrafficLogic.at(edge.points, at)):Dot(TrafficLogic.rightOf(direction))
		local across = edge.class == "Avenue" and side < -4 -- beyond the grass in the middle
		local lost = if across or (facing and facing:Dot(direction) < -0.5) then TURN_FIRST else 0
		begin[number] = { at = at, seconds = lost }
		seconds[number] = lost + (edge.length - at) / SPEED[edge.class]
	end

	local best, final = math.huge, 0
	local ends = { [goalEdge] = goalAt, [edges[goalEdge].twin] = edges[goalEdge].length - goalAt }
	-- Straight there, without a junction.
	for number, at in ends do
		local first = begin[number]
		if first and first.at <= at then
			local total = first.seconds + (at - first.at) / SPEED[edges[number].class]
			if total < best then
				best, final = total, number
			end
		end
	end
	local direct = final ~= 0
	local done: { [number]: boolean } = {}
	while true do
		local now: number? = nil
		for number, time in seconds do
			if not done[number] and (now == nil or time < seconds[now]) then
				now = number
			end
		end
		if now == nil or seconds[now] >= best then
			break
		end
		done[now] = true
		for number, edge in edges do
			if edge.from == edges[now].to then
				local time = seconds[now] + turn(edges, now, number)
				local at = ends[number]
				if at and time + at / SPEED[edge.class] < best then
					best, final, direct = time + at / SPEED[edge.class], number, false
					previous[-number] = now -- the last leg, which stops at the goal
				end
				time += edge.length / SPEED[edge.class]
				if time < (seconds[number] or math.huge) then
					seconds[number], previous[number] = time, now
				end
			end
		end
	end

	local legs: { Leg } = {}
	if direct then
		legs = { { edge = edges[final], first = begin[final].at, last = ends[final] } }
	else
		table.insert(legs, { edge = edges[final], first = 0, last = ends[final] })
		local number: number? = previous[-final]
		while number do
			local before = previous[number]
			local first = if before then 0 else begin[number].at
			table.insert(legs, 1, { edge = edges[number], first = first, last = edges[number].length })
			number = before
		end
	end

	local points = draw(legs)
	if (points[1] - from).Magnitude > BESIDE then
		-- Joins its lane at an angle.
		legs[1].first += math.min(TRIM, (legs[1].last - legs[1].first) / 2)
		points = draw(legs)
		table.insert(points, 1, from)
	end
	if startGate then
		table.insert(points, 1, start)
	end
	if goalGate then
		table.insert(points, goalGate)
		table.insert(points, goal)
	end
	return points, best
end

-- Points at an even distance along a line, and the way it goes at each.
function Route.spaced(points: { Vector2 }, step: number): { { at: Vector2, heading: Vector2 } }
	local result = {}
	local left = step
	for index = 2, #points do
		local along = points[index] - points[index - 1]
		local length = along.Magnitude
		while left <= length do
			table.insert(result, { at = points[index - 1] + along.Unit * left, heading = along.Unit })
			left += step
		end
		left -= length
	end
	return result
end

return Route
