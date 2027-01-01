--!strict
-- Tests for Shared.Logic.Route: the arrows lead a truck from anywhere to anywhere, on the road and the fastest way.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityPath = require(ReplicatedStorage.Shared.Logic.CityPath)
local Route = require(ReplicatedStorage.Shared.Logic.Route)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local TrafficLogic = require(ReplicatedStorage.Shared.Logic.TrafficLogic)
local Zones = require(ServerScriptService.Server.Logic.Zones)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local edges = Route.network()
	local lines = {}
	for index, road in CityLayout.ROADS do
		lines[index] = CityPath.centreline(road.points, road.bend)
	end
	local places: { CityLayout.Lot } = {}
	for _, list in { CityLayout.HOMES, CityLayout.LOTS } :: { { CityLayout.Lot } } do
		table.move(list, 1, #list, #places + 1, places)
	end
	for _, site in CityLayout.SITES do
		table.insert(places, { name = site.name, center = site.center, size = Vector2.zero })
	end

	t.test("every road is in the network, both ways", function()
		local total = 0
		for number, edge in edges do
			total += edge.length
			expect.equal(edges[edge.twin].twin, number)
			expect.equal(edges[edge.twin].from, edge.to)
		end
		local roads = 0
		for _, line in lines do
			for _, piece in line do
				roads += (piece.to - piece.from).Magnitude
			end
		end
		expect.truthy(math.abs(total / 2 - roads) < 1)
	end)

	t.test("from every place to every other: on the road, without a gap, up to the place", function()
		for _, start in places do
			for _, goal in places do
				if start == goal then
					continue
				end
				local name = `{start.name} to {goal.name}`
				local points, seconds = Route.find(edges, start.center, goal.center)
				if seconds == math.huge then
					error(`no way from {name}`)
				end
				local reach = goal.size.Magnitude / 2 + 40
				if (points[#points] - goal.center).Magnitude > reach then
					error(`{name} ends {(points[#points] - goal.center).Magnitude} studs short`)
				end
				for index = 2, #points do
					local gap = (points[index] - points[index - 1]).Magnitude
					-- The first and last ones cross a yard or a driveway.
					if gap > 30 and index > 4 and index < #points - 2 then
						error(`{name} has a gap of {gap} studs at {points[index]}`)
					end
				end
			end
		end
	end)

	t.test("a truck at the end of the arrows has arrived, from whichever side it came", function()
		local district = Workspace:FindFirstChild("District")
		local properties = district and district:FindFirstChild("Properties")
		if properties == nil or (district :: Instance):GetAttribute("Layout") ~= "M8" then
			return -- only the place file has the city
		end
		for _, property in properties:GetChildren() do
			local marker, zone = property:FindFirstChild("Marker"), property:FindFirstChild("Zone")
			if not (marker and marker:IsA("BasePart") and zone and zone:IsA("BasePart")) then
				continue
			end
			local goal = Vector2.new(marker.Position.X, marker.Position.Z)
			for _, start in { Vector2.new(-380, 20), Vector2.new(380, 20), Vector2.new(0, -500), Vector2.new(0, 500) } do
				local points = Route.find(edges, start, goal)
				local last = points[#points]
				if not Zones.partContains(zone, Vector3.new(last.X, marker.Position.Y, last.Y), Zones.STREET) then
					error(`the arrows to {property.Name} end too far from it`)
				end
			end
		end
	end)

	t.test("lots are handed out from the shortest first drive to the longest", function()
		local district = Workspace:FindFirstChild("District")
		if district == nil or district:GetAttribute("Layout") ~= "M8" then
			return -- only the place file has the city
		end
		local function at(path: string): Vector2
			local place: Instance = district
			for _, name in string.split(path, ".") do
				place = place:WaitForChild(name, 1) :: Instance
			end
			local position = (place :: BasePart).Position
			return Vector2.new(position.X, position.Z)
		end
		local before = 0
		for _, name in CityLayout.LOT_ORDER do
			local start, drive = at(`Lots.{name}.ReturnPoint`), math.huge
			for _, home in CityLayout.HOMES do
				local _, seconds = Route.find(edges, start, at(`Properties.{home.name}.Marker`))
				drive = math.min(drive, seconds)
			end
			if drive < before or drive == math.huge then
				error(`{name} is {drive} s from a home, the lot before it {before} s`)
			end
			before = drive
		end
		expect.equal(#CityLayout.LOT_ORDER, #CityLayout.LOTS)
	end)

	t.test("the arrows lie on the asphalt", function()
		for number = 1, #places, 3 do
			local start, goal = places[number], places[(number * 7 + 20) % #places + 1]
			if start == goal then
				continue
			end
			local points = Route.find(edges, start.center, goal.center)
			for index = 4, #points - 2 do
				local on = false
				for road, line in lines do
					local half = CityLayout.CLASSES[CityLayout.ROADS[road].class].width / 2
					on = on or CityPath.distance(line, points[index]) < half
				end
				if not on then
					error(`{start.name} to {goal.name} leaves the road at {points[index]}`)
				end
			end
		end
	end)

	t.test("takes the fastest way, not the first or the straightest one", function()
		-- Along Depot Avenue, on its right-hand side.
		local points, seconds = Route.find(edges, Vector2.new(-200, -20), Vector2.new(200, -20))
		expect.truthy(math.abs(TrafficLogic.length(points) - 400) < 1 and math.abs(seconds - 10) < 0.1)
		for _, point in points do
			expect.truthy(math.abs(point.Y + 20) < 0.01)
		end
		-- No way over a place between can beat it.
		for index = 1, #places, 9 do
			local start = places[index].center
			for _, goal in { places[7].center, places[60].center } do
				local _, best = Route.find(edges, start, goal)
				for number = index % 5 + 1, #edges, 5 do
					local edge = edges[number]
					local middle = TrafficLogic.at(edge.points, edge.length / 2)
					local _, first = Route.find(edges, start, middle)
					local _, second = Route.find(edges, middle, goal)
					if first + second < best - 0.01 then
						error(`{places[index].name}: {first + second} s over {middle} instead of {best} s`)
					end
				end
			end
		end
	end)

	t.test("a truck that faces away only turns round when that is faster", function()
		local _, ahead = Route.find(edges, Vector2.new(7, -100), Vector2.new(0, -200), Vector2.new(0, -1))
		local _, behind = Route.find(edges, Vector2.new(-7, -100), Vector2.new(0, -200), Vector2.new(0, 1))
		expect.truthy(behind > ahead + 5)
	end)

	t.test("arrows stand at even distances and point along the way", function()
		local spots = Route.spaced({ Vector2.zero, Vector2.new(25, 0), Vector2.new(25, 25) }, 10)
		expect.equal(#spots, 5)
		expect.equal(spots[2].at, Vector2.new(20, 0))
		expect.equal(spots[3].at, Vector2.new(25, 5))
		expect.equal(spots[3].heading, Vector2.new(0, 1))
	end)
end
