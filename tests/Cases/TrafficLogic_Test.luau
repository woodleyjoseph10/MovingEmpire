--!strict
-- Tests for Shared.Logic.TrafficLogic: the lanes of the city plan, the lights, and cars that drive for minutes without
-- touching anything.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityPath = require(ReplicatedStorage.Shared.Logic.CityPath)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local TrafficLogic = require(ReplicatedStorage.Shared.Logic.TrafficLogic)

local STEP = 0.1

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local lanes = TrafficLogic.network()

	-- Drives `count` cars, starting on lanes picked at random, and calls `check` after every step.
	local function simulate(
		seed: number,
		count: number,
		seconds: number,
		things: { TrafficLogic.Obstacle },
		check: ({ TrafficLogic.Car }) -> ()
	): ({ TrafficLogic.Car }, number)
		local random = Random.new(seed)
		local junctions = {}
		local cars: { TrafficLogic.Car } = {}
		local gone = 0
		for tick = 1, seconds / STEP do
			local obstacles = table.clone(things)
			for _, car in cars do
				table.move(TrafficLogic.obstacles(car), 1, 3, #obstacles + 1, obstacles)
			end
			if #cars < count then
				local lane = random:NextInteger(1, #lanes)
				local at = TrafficLogic.at(lanes[lane].points, TrafficLogic.HALF)
				local free = true
				for _, thing in obstacles do
					free = free and (thing.at - at).Magnitude > thing.radius + 16
				end
				if free then
					table.insert(cars, TrafficLogic.newCar(lanes, lane, TrafficLogic.HALF, random))
				end
			end
			for index = #cars, 1, -1 do
				local car = cars[index]
				TrafficLogic.look(car, lanes, junctions, obstacles, tick * STEP, STEP, random)
				if car.gone then
					gone += 1
					TrafficLogic.remove(car, lanes, junctions)
					table.remove(cars, index)
				end
			end
			for _, car in cars do
				TrafficLogic.drive(car, lanes, junctions, STEP, random)
			end
			check(cars)
		end
		return cars, gone
	end

	t.test("every lane leads on to another road and fits a waiting car", function()
		expect.truthy(#lanes > 60)
		for number, lane in lanes do
			expect.truthy(TrafficLogic.length(lane.points) >= TrafficLogic.ROOM - 1)
			expect.truthy(#lane.exits > 0)
			for _, exit in lane.exits do
				expect.truthy(lanes[exit].stretch ~= lane.stretch)
			end
			expect.falsy(table.find(lane.exits, number))
		end
	end)

	t.test("every lane can be reached from the first, and leads back", function()
		local function reach(forward: boolean): number
			local seen, queue, count = { [1] = true }, { 1 }, 1
			while #queue > 0 do
				local at = table.remove(queue) :: number
				for number, lane in lanes do
					local linked = if forward then table.find(lanes[at].exits, number) else table.find(lane.exits, at)
					if linked and not seen[number] then
						seen[number] = true
						count += 1
						table.insert(queue, number)
					end
				end
			end
			return count
		end
		expect.equal(reach(false), #lanes)
		expect.equal(reach(true), #lanes)
	end)

	t.test("cars keep right and stay on the road, also across junctions", function()
		local lines = {}
		for index, road in CityLayout.ROADS do
			lines[index] = CityPath.centreline(road.points, road.bend)
		end
		local function onRoad(point: Vector2): boolean
			for index, road in CityLayout.ROADS do
				local half = CityLayout.CLASSES[road.class].width / 2
				if CityPath.distance(lines[index], point) < half - TrafficLogic.SIDE + 0.3 then
					return true
				end
			end
			return false
		end
		for number, lane in lanes do
			local middle = #lane.points // 2
			local ahead = (lane.points[middle + 1] - lane.points[middle]).Unit
			-- A step to the left is nearer to the middle of the road.
			local left = lane.points[middle] + Vector2.new(ahead.Y, -ahead.X) * 3
			local function toCentre(point: Vector2): number
				local best = math.huge
				for index, road in CityLayout.ROADS do
					if road.class == lane.class then
						best = math.min(best, CityPath.distance(lines[index], point))
					end
				end
				return best
			end
			expect.truthy(toCentre(left) < toCentre(lane.points[middle]))
			for _, exit in lane.exits do
				for _, point in TrafficLogic.turn(lane, lanes[exit]) do
					if not onRoad(point) then
						error(`lane {number} to {exit} leaves the road at {point}`)
					end
				end
			end
		end
	end)

	t.test("crossing directions never have green together", function()
		local seen: { [string]: boolean } = {}
		for now = 0, 60, 0.25 do
			local x, z = TrafficLogic.light(true, now), TrafficLogic.light(false, now)
			expect.truthy(x == "Red" or z == "Red")
			seen[x .. z] = true
		end
		expect.truthy(seen.GreenRed and seen.RedGreen and seen.AmberRed and seen.RedAmber)
	end)

	t.test("lights stand only at the marked junctions, one per direction", function()
		for _, signal in CityLayout.SIGNALS do
			local posts = 0
			for _, lane in lanes do
				if lane.post and lane.index == 1 then
					local foot = Vector2.new(lane.post.X, lane.post.Z)
					posts += if (foot - signal).Magnitude < 75 then 1 else 0
				end
			end
			expect.truthy(posts >= 3 and posts <= 4)
		end
	end)

	t.test("a busy city keeps moving and no two cars touch", function()
		local travelled = 0
		local cars, gone = simulate(3, 24, 90, {}, function(moving)
			local circles: { TrafficLogic.Obstacle } = {}
			for _, car in moving do
				travelled += car.speed * STEP
				table.move(TrafficLogic.obstacles(car), 1, 3, #circles + 1, circles)
			end
			for i, a in circles do
				for j = i + 1, #circles do
					local b = circles[j]
					if a.car ~= b.car and (a.at - b.at).Magnitude < a.radius + b.radius - 0.6 then
						error(`cars touch at {a.at}`)
					end
				end
			end
		end)
		expect.truthy(#cars >= 20)
		expect.equal(gone, 0)
		-- On average each car moves for most of the time.
		expect.truthy(travelled / 24 / 90 > 8)
	end)

	t.test("a car knows who stands in its way, but does not blame them for a red light", function()
		local number = 0
		for index, lane in lanes do
			if lane.post and TrafficLogic.length(lane.points) > 80 then
				number = index
				break
			end
		end
		local lane = lanes[number]
		local length = TrafficLogic.length(lane.points)
		-- The longest count for one car that waits `seconds` from `from`, with somebody standing at `at`.
		local function blocked(at: number?, from: number, seconds: number): number
			local random, junctions = Random.new(1), {}
			local things: { TrafficLogic.Obstacle } = {}
			local car = TrafficLogic.newCar(lanes, number, 20, random)
			if at then
				table.insert(things, { at = TrafficLogic.at(car.points, at), radius = 2.5 })
			end
			local most = 0
			for step = 1, seconds / STEP do
				TrafficLogic.look(car, lanes, junctions, things, from + step * STEP, STEP, random)
				TrafficLogic.drive(car, lanes, junctions, STEP, random)
				most = math.max(most, car.blocked)
			end
			return most
		end
		local red = 0
		while TrafficLogic.light(lane.alongX, red) ~= "Red" or TrafficLogic.light(lane.alongX, red + 9) ~= "Red" do
			red += 0.5
		end
		expect.truthy(blocked(50, red, 9) > 4)
		expect.equal(blocked(nil, red, 9), 0)
		-- On the crossing, while the light is red.
		expect.equal(blocked(length + 4, red, 9), 0)
	end)

	t.test("a car stops short of a truck on the road and gives up in the end", function()
		-- A truck across both lanes of the middle of Union Street.
		local truck: { TrafficLogic.Obstacle } = {}
		for z = 104, 126, 4 do
			table.insert(truck, { at = Vector2.new(60, z), radius = 5 })
		end
		local lane, start = 0, 0
		for number, other in lanes do
			local first, last = other.points[1], other.points[#other.points]
			if other.class == "Street" and math.abs(first.Y - 122) < 0.1 and first.X < 0 and last.X > 60 then
				lane, start = number, 40
			end
		end
		expect.truthy(lane > 0)
		local random, junctions = Random.new(1), {}
		local car = TrafficLogic.newCar(lanes, lane, start, random)
		local waited = 0
		for tick = 1, 600 do
			TrafficLogic.look(car, lanes, junctions, truck, tick * STEP, STEP, random)
			if car.gone then
				break
			end
			TrafficLogic.drive(car, lanes, junctions, STEP, random)
			waited += if car.speed < 0.1 then STEP else 0
			for _, circle in TrafficLogic.obstacles(car) do
				for _, thing in truck do
					expect.truthy((circle.at - thing.at).Magnitude > circle.radius + thing.radius)
				end
			end
		end
		expect.truthy(car.gone and waited > 5)
		TrafficLogic.remove(car, lanes, junctions)
		expect.equal(next(junctions), nil)
	end)
end
