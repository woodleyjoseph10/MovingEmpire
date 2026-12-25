--!strict
-- Pure rules for moving cars: the city plan as one-way lanes joined at junctions, and how a car drives along them.
-- Points are on the ground plane as (x, z). Nothing here touches the world, so a test can drive for minutes at once.
--
-- A junction belongs to the cars of one lane at a time, and a car enters only if there is room behind it, so cars never
-- meet inside one. A car stops for whatever is in its path and never swerves; one that waits too long gives up (`gone`).

local CityLayout = require(script.Parent.Parent.Config.CityLayout)
local CityPath = require(script.Parent.CityPath)
local Driving = require(script.Parent.Driving)

export type Lane = {
	points: { Vector2 },
	class: CityLayout.RoadClass,
	-- The road between two junctions; its lanes in both directions share it.
	stretch: number,
	-- 1 is nearest to the middle of the road, out of `lanes` in this direction.
	index: number,
	lanes: number,
	-- Junctions it comes from and goes to.
	from: number,
	to: number,
	exits: { number },
	-- Where its traffic light stands, if its end has one, and the light's direction (for `light`).
	post: CFrame?,
	alongX: boolean,
}
-- Something to stop for. `car`: which car it is part of, nil for people, trucks and furniture.
export type Obstacle = { at: Vector2, radius: number, car: Car? }
export type Car = {
	lane: number,
	next: number,
	-- The way ahead: the lane, the turn after it and the lane after that.
	points: { Vector2 },
	-- Distances along `points`: the car's middle, the end of its lane, the start of the next one.
	s: number,
	stop: number,
	clear: number,
	-- Where its nose has to stop, or math.huge.
	target: number,
	speed: number,
	-- The junction ahead (or under it) is this car's.
	inside: boolean,
	patience: number,
	-- Seconds behind a person, truck or furniture; waiting at a red light does not count.
	blocked: number,
	noRoom: number,
	gone: boolean,
}
type Junctions = { [number]: { lane: number, count: number } }
export type Light = "Green" | "Amber" | "Red"

-- Half the car's length and width, and the space it keeps in front.
local HALF, SIDE, GAP = 7.8, 3.2, 3.5
local LIMIT: { [CityLayout.RoadClass]: number } = { Avenue = 30, Street = 24, Home = 17, Alley = 10 }
local TURN_SPEED = 13
local ACCELERATION, BRAKING = 12, 26
-- Seconds behind something that is not traffic; a queue takes four times as long.
local PATIENCE = 12
-- Cars stop this far before the kerb of the crossing road: behind the zebra crossing, if there is one.
local SETBACK, SETBACK_HOME = 11, 5
-- Two junctions with less road than this between them count as one: a waiting car would not fit.
local ROOM = 24
local GREEN, AMBER, ALL_RED = 10, 2, 1

local TrafficLogic = { HALF = HALF, SIDE = SIDE, ROOM = ROOM }

local function rightOf(direction: Vector2): Vector2
	return Vector2.new(-direction.Y, direction.X)
end

-- The point `distance` along a line, clamped to its ends.
function TrafficLogic.at(points: { Vector2 }, distance: number): Vector2
	local left = math.max(distance, 0)
	for index = 2, #points do
		local step = (points[index] - points[index - 1]).Magnitude
		if left <= step and step > 0 then
			return points[index - 1]:Lerp(points[index], left / step)
		end
		left -= step
	end
	return points[#points]
end

function TrafficLogic.length(points: { Vector2 }): number
	local total = 0
	for index = 2, #points do
		total += (points[index] - points[index - 1]).Magnitude
	end
	return total
end

-- Which light a direction has at a time (the server's clock, so every player sees the same).
function TrafficLogic.light(alongX: boolean, now: number): Light
	local half = GREEN + AMBER + ALL_RED
	local t = (now + if alongX then 0 else half) % (half * 2)
	return if t < GREEN then "Green" elseif t < GREEN + AMBER then "Amber" else "Red"
end

-- Where two lines meet, ends included.
local function meetings(a: { CityPath.Piece }, b: { CityPath.Piece }): { Vector2 }
	local result: { Vector2 } = {}
	for _, p in a do
		local u = p.to - p.from
		for _, q in b do
			local v, between = q.to - q.from, q.from - p.from
			local cross = u:Cross(v)
			if math.abs(cross) > 0.001 then
				local alongP, alongQ = between:Cross(v) / cross, between:Cross(u) / cross
				local slackP, slackQ = 1 / u.Magnitude, 1 / v.Magnitude
				if alongP > -slackP and alongP < 1 + slackP and alongQ > -slackQ and alongQ < 1 + slackQ then
					table.insert(result, p.from + u * alongP)
				end
			else
				for _, point in { q.from, q.to } do
					if (point - p.from).Magnitude < 1 or (point - p.to).Magnitude < 1 then
						table.insert(result, point)
					end
				end
			end
		end
	end
	return result
end

-- All lanes of the plan. Alleys and dead ends get no traffic: there is no way out of them without turning round.
function TrafficLogic.network(): { Lane }
	type Node = { at: Vector2, roads: { [number]: boolean }, group: number }
	type Station = { node: Node, at: number }
	local lines: { { CityPath.Piece } } = {}
	for index, road in CityLayout.ROADS do
		lines[index] = CityPath.centreline(road.points, road.bend)
	end
	local nodes: { Node } = {}
	for i, road in CityLayout.ROADS do
		for j = i + 1, #CityLayout.ROADS do
			if road.class == "Alley" or CityLayout.ROADS[j].class == "Alley" then
				continue
			end
			for _, point in meetings(lines[i], lines[j]) do
				local node: Node? = nil
				for _, known in nodes do
					if (known.at - point).Magnitude < 4 then
						node = known
					end
				end
				if node == nil then
					local new: Node = { at = point, roads = {}, group = #nodes + 1 }
					table.insert(nodes, new)
					node = new
				end
				assert(node).roads[i], assert(node).roads[j] = true, true
			end
		end
	end

	local lanes: { Lane } = {}
	local stretch = 0
	for index, road in CityLayout.ROADS do
		-- Where this road passes its junctions; a ring road passes its first one twice.
		local stations: { Station } = {}
		local walked = 0
		local centre = { lines[index][1].from }
		for _, piece in lines[index] do
			local along = piece.to - piece.from
			for _, node in nodes do
				local t = math.clamp((node.at - piece.from):Dot(along) / along:Dot(along), 0, 1)
				local at = walked + along.Magnitude * t
				local last = stations[#stations]
				if
					node.roads[index]
					and (piece.from + along * t - node.at).Magnitude < 1.5
					and not (last and last.node == node and at - last.at < 4)
				then
					table.insert(stations, { node = node, at = at })
				end
			end
			walked += along.Magnitude
			table.insert(centre, piece.to)
		end
		table.sort(stations, function(a: Station, b: Station): boolean
			return a.at < b.at
		end)
		local function trim(node: Node): number
			local widest = 0
			for other in node.roads do
				local class = CityLayout.ROADS[other].class
				if other ~= index then
					local setback = if class == "Home" then SETBACK_HOME else SETBACK
					widest = math.max(widest, CityLayout.CLASSES[class].width / 2 + setback)
				end
			end
			return if widest > 0 then widest else CityLayout.CLASSES[road.class].width / 2 + SETBACK
		end
		for k = 2, #stations do
			local a, b = stations[k - 1], stations[k]
			local first, last = a.at + trim(a.node), b.at - trim(b.node)
			if last - first < ROOM then
				local old = b.node.group
				for _, node in nodes do
					if node.group == old then
						node.group = a.node.group
					end
				end
				continue
			end
			stretch += 1
			local offsets = CityLayout.LANES[road.class]
			for number, offset in offsets do
				for _, forward in { true, false } do
					local points: { Vector2 } = {}
					local count = math.ceil((last - first) / 6)
					for step = 0, count do
						local s = first + (last - first) * (if forward then step else count - step) / count
						local ahead = (TrafficLogic.at(centre, s + 1) - TrafficLogic.at(centre, s - 1)).Unit
						local direction = if forward then ahead else -ahead
						table.insert(points, TrafficLogic.at(centre, s) + rightOf(direction) * offset)
					end
					local from, to = if forward then a.node else b.node, if forward then b.node else a.node
					local heading = (points[#points] - points[#points - 1]).Unit
					local post: CFrame? = nil
					for _, light in CityLayout.SIGNALS do
						if (light - to.at).Magnitude < 4 then
							-- On the right-hand kerb, its arm over the road (the model reaches along its -Z).
							local side = rightOf(heading)
							local beyond = CityLayout.CLASSES[road.class].width / 2 + 1.6
							local at = to.at - heading * (trim(to) - 1) + side * beyond
							local foot = Vector3.new(at.X, CityLayout.SIDEWALK_TOP, at.Y)
							post = CFrame.lookAt(foot, foot - Vector3.new(side.X, 0, side.Y))
						end
					end
					local lane: Lane = {
						points = points,
						class = road.class,
						stretch = stretch,
						index = number,
						lanes = #offsets,
						-- Groups may still merge: resolved below.
						from = table.find(nodes, from) :: number,
						to = table.find(nodes, to) :: number,
						exits = {},
						post = post,
						alongX = math.abs(heading.X) > math.abs(heading.Y),
					}
					table.insert(lanes, lane)
				end
			end
		end
	end
	for _, lane in lanes do
		lane.from, lane.to = nodes[lane.from].group, nodes[lane.to].group
	end
	for _, lane in lanes do
		local heading = (lane.points[#lane.points] - lane.points[#lane.points - 1]).Unit
		local any: { number } = {}
		for number, other in lanes do
			if other.from ~= lane.to or other.stretch == lane.stretch then
				continue
			end
			table.insert(any, number)
			-- Between avenues right turns keep to the outer lane and left turns to the inner one.
			local side = rightOf(heading):Dot((other.points[2] - other.points[1]).Unit)
			local good = if side > 0.5
				then lane.index == lane.lanes and (lane.lanes == 1 or other.index == other.lanes)
				elseif side < -0.5 then lane.index == 1 and (lane.lanes == 1 or other.index == 1)
				else lane.lanes ~= other.lanes or lane.index == other.index
			if good then
				table.insert(lane.exits, number)
			end
		end
		if #lane.exits == 0 then
			lane.exits = any
		end
	end
	return lanes
end

-- The smooth way across a junction, without its end points.
function TrafficLogic.turn(from: Lane, to: Lane): { Vector2 }
	local a, d = from.points[#from.points], to.points[1]
	local reach = (d - a).Magnitude * 0.6
	local b = a + (a - from.points[#from.points - 1]).Unit * reach
	local c = d - (to.points[2] - d).Unit * reach
	local points: { Vector2 } = {}
	for step = 1, 9 do
		local t = step / 10
		table.insert(points, a:Lerp(b, t):Lerp(b:Lerp(c, t), t):Lerp(b:Lerp(c, t):Lerp(c:Lerp(d, t), t), t))
	end
	return points
end

-- Plans the way ahead from `points` (which end with the car's lane) through `nextLane`.
local function plan(car: Car, lanes: { Lane }, points: { Vector2 }, nextLane: number)
	car.next = nextLane
	car.stop = TrafficLogic.length(points)
	table.move(TrafficLogic.turn(lanes[car.lane], lanes[nextLane]), 1, 9, #points + 1, points)
	table.insert(points, lanes[nextLane].points[1])
	car.clear = TrafficLogic.length(points)
	table.move(lanes[nextLane].points, 2, #lanes[nextLane].points, #points + 1, points)
	car.points = points
end

local function pick(random: Random, exits: { number }): number
	return exits[random:NextInteger(1, #exits)]
end

-- A car standing `s` studs into a lane.
function TrafficLogic.newCar(lanes: { Lane }, lane: number, s: number, random: Random): Car
	local car: Car = {
		lane = lane,
		next = lane,
		points = {},
		s = s,
		stop = 0,
		clear = 0,
		target = math.huge,
		speed = 0,
		inside = false,
		patience = 0,
		blocked = 0,
		noRoom = 0,
		gone = false,
	}
	plan(car, lanes, table.clone(lanes[lane].points), pick(random, lanes[lane].exits))
	return car
end

-- The three circles other cars see.
function TrafficLogic.obstacles(car: Car): { Obstacle }
	local result: { Obstacle } = {}
	for _, along in { -HALF + SIDE, 0, HALF - SIDE } do
		table.insert(result, { at = TrafficLogic.at(car.points, car.s + along), radius = SIDE, car = car })
	end
	return result
end

local function release(car: Car, junction: number, junctions: Junctions)
	local owner = junctions[junction]
	if car.inside and owner then
		owner.count -= 1
		if owner.count == 0 then
			junctions[junction] = nil
		end
	end
	car.inside = false
end

-- Call when a car is taken off the road.
function TrafficLogic.remove(car: Car, lanes: { Lane }, junctions: Junctions)
	release(car, lanes[car.lane].to, junctions)
end

-- Looks ahead and decides where to stop; several times a second. `dt`: since the last look.
function TrafficLogic.look(
	car: Car,
	lanes: { Lane },
	junctions: Junctions,
	obstacles: { Obstacle },
	now: number,
	dt: number,
	random: Random
)
	local lane = lanes[car.lane]
	-- The first thing in the way between two distances.
	local function firstIn(from: number, to: number): (number, Obstacle?)
		local near: { Obstacle } = {}
		local middle = TrafficLogic.at(car.points, (from + to) / 2)
		for _, thing in obstacles do
			if thing.car ~= car and (thing.at - middle).Magnitude < (to - from) / 2 + thing.radius + SIDE then
				table.insert(near, thing)
			end
		end
		if #near > 0 then
			for distance = from, to, 2 do
				local point = TrafficLogic.at(car.points, distance)
				for _, thing in near do
					if (thing.at - point).Magnitude < thing.radius + SIDE then
						return distance, thing
					end
				end
			end
		end
		return math.huge, nil
	end
	local nose = car.s + HALF
	local braking = car.speed * car.speed / (2 * BRAKING)
	local distance, thing = firstIn(nose - SIDE, nose + braking + 14)
	car.target = distance - GAP
	local green = lane.post == nil or TrafficLogic.light(lane.alongX, now) == "Green"

	if not car.inside and nose + braking + 4 > car.stop then
		local owner = junctions[lane.to]
		if green and (owner == nil or owner.lane == car.lane) then
			local room = firstIn(car.stop, car.clear + HALF * 2 + GAP)
			-- The car ahead on the same way is already leaving: follow it.
			if room == math.huge then
				if owner then
					owner.count += 1
				else
					junctions[lane.to] = { lane = car.lane, count = 1 }
				end
				car.inside, car.noRoom = true, 0
			else
				car.noRoom += dt
				if car.noRoom > 3 and #lane.exits > 1 then
					-- That street is blocked: try another.
					car.noRoom = 0
					local points: { Vector2 } = {}
					local left = car.stop + 0.01
					for index, point in car.points do
						left -= if index > 1 then (point - car.points[index - 1]).Magnitude else 0
						if left < 0 then
							break
						end
						table.insert(points, point)
					end
					plan(car, lanes, points, pick(random, lane.exits))
				end
			end
		end
		if not car.inside then
			car.target = math.min(car.target, car.stop)
		end
	end

	-- A target nearer than the thing is the end of the lane: it waits for its turn, not for them.
	local inTheWay = thing ~= nil and thing.car == nil and car.target == distance - GAP
	-- Someone on the crossing stops it just short of the line; it still waits for the light.
	local red = not green and not car.inside and nose + 14 > car.stop
	car.blocked = if inTheWay and not red and car.speed < 2 then car.blocked + dt else 0
	if car.speed > 2 then
		car.patience = 0
	elseif car.target < math.huge then
		car.patience += if thing and thing.car == nil then dt else dt / 4
		car.gone = car.gone or car.patience > PATIENCE
	end
end

-- Moves the car; every frame.
function TrafficLogic.drive(car: Car, lanes: { Lane }, junctions: Junctions, dt: number, random: Random)
	local lane, nextLane = lanes[car.lane], lanes[car.next]
	local a, b = lane.points, nextLane.points
	local straight = (a[#a] - a[#a - 1]).Unit:Dot((b[2] - b[1]).Unit) > 0.7
	local slow = if straight then LIMIT[nextLane.class] else TURN_SPEED
	local limit = LIMIT[lane.class]
	if car.s + HALF > car.stop then
		limit = slow
	else
		limit = math.min(limit, math.sqrt(slow * slow + 2 * BRAKING * 0.5 * (car.stop - car.s - HALF)))
	end
	local left = math.max(car.target - car.s - HALF, 0)
	limit = math.min(limit, math.sqrt(2 * BRAKING * 0.7 * left))
	car.speed = Driving.approach(car.speed, limit, (if limit < car.speed then BRAKING * 1.5 else ACCELERATION) * dt)
	car.s += math.min(car.speed * dt, left)

	if car.s - HALF > car.clear then
		-- Out of the junction: the next lane is the car's lane now.
		release(car, lane.to, junctions)
		local points: { Vector2 } = {}
		local walked, dropped = 0, 0
		for index, point in car.points do
			walked += if index > 1 then (point - car.points[index - 1]).Magnitude else 0
			if walked < car.s - HALF * 2 then
				dropped = walked
				points[1] = point
			else
				table.insert(points, point)
			end
		end
		car.s -= dropped
		car.target -= dropped
		car.lane = car.next
		plan(car, lanes, points, pick(random, lanes[car.lane].exits))
	end
end

return TrafficLogic
