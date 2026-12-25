--!strict
-- Tests for Shared.Config.CityLayout and Shared.Logic.CityPath: the city plan is drivable and nothing overlaps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityPath = require(ReplicatedStorage.Shared.Logic.CityPath)
local Districts = require(ReplicatedStorage.Shared.Config.Districts)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

-- Two centre lines meet when a point of one is this close to the other.
local JOIN = 1.5
local STEP = 2

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local lines, samples = {}, {}
	for index, road in CityLayout.ROADS do
		lines[index] = CityPath.centreline(road.points, road.bend)
		samples[index] = CityPath.samples(lines[index], STEP)
	end

	-- Distance from a lot's edge to a point; 0 inside.
	local function toLot(lot: CityLayout.Lot, point: Vector2): number
		local x = math.max(math.abs(point.X - lot.center.X) - lot.size.X / 2, 0)
		local y = math.max(math.abs(point.Y - lot.center.Y) - lot.size.Y / 2, 0)
		return Vector2.new(x, y).Magnitude
	end

	t.test("a rounded corner keeps its radius and joins up", function()
		local line = CityPath.centreline({ Vector2.new(0, 0), Vector2.new(100, 0), Vector2.new(100, 100) }, 60)
		for index = 2, #line do
			expect.equal(line[index].from, line[index - 1].to)
		end
		for _, piece in line do
			if piece.curved then
				expect.truthy(math.abs((piece.to - Vector2.new(40, 60)).Magnitude - 60) < 0.01)
			end
		end
		expect.truthy((line[#line].to - Vector2.new(100, 100)).Magnitude < 0.01)
	end)

	t.test("every road can be reached from the first", function()
		local reached, queue = { [1] = true }, { 1 }
		while #queue > 0 do
			local at = table.remove(queue) :: number
			for other in CityLayout.ROADS do
				if not reached[other] then
					for _, point in samples[at] do
						if CityPath.distance(lines[other], point) < JOIN then
							reached[other] = true
							table.insert(queue, other)
							break
						end
					end
				end
			end
		end
		for index, road in CityLayout.ROADS do
			if not reached[index] then
				error(`{road.name} is cut off`)
			end
		end
	end)

	t.test("the biggest truck fits every bend and turning circle", function()
		local widest = 0
		for _, truck in Vehicles.list() do
			widest = math.max(widest, truck.turnRadius)
		end
		expect.truthy(widest > 0 and CityLayout.TURNING_RADIUS >= widest)
		for _, road in CityLayout.ROADS do
			if #road.points > 2 and road.bend < widest then
				error(`{road.name} bends too tightly`)
			end
		end
	end)

	t.test("lots are clear of roads, turning circles and each other, and next to a sidewalk", function()
		for index, lot in CityLayout.HOMES do
			local nearest = math.huge
			for roadIndex, road in CityLayout.ROADS do
				local class = CityLayout.CLASSES[road.class]
				for _, point in samples[roadIndex] do
					local gap = toLot(lot, point) - class.width / 2 - class.sidewalk
					if gap < -0.5 then
						error(`{lot.name} is on {road.name}`)
					elseif road.class == "Home" then
						nearest = math.min(nearest, gap)
					end
				end
			end
			for _, circle in CityLayout.TURNING_CIRCLES do
				local gap = toLot(lot, circle) - CityLayout.TURNING_RADIUS - CityLayout.CLASSES.Home.sidewalk
				if gap < -0.5 then
					error(`{lot.name} is on a turning circle`)
				end
				nearest = math.min(nearest, gap)
			end
			if nearest > 14 then
				error(`{lot.name} is {math.round(nearest)} studs from a home street`)
			end
			for other = index + 1, #CityLayout.HOMES do
				local lot2 = CityLayout.HOMES[other]
				local apart, sizes = lot.center - lot2.center, (lot.size + lot2.size) / 2
				if math.abs(apart.X) < sizes.X and math.abs(apart.Y) < sizes.Y then
					error(`{lot.name} overlaps {lot2.name}`)
				end
			end
		end
	end)

	t.test("a company lot for each of the six players, clear of the roads, the homes and each other", function()
		expect.equal(#CityLayout.LOTS, 6)
		for index, lot in CityLayout.LOTS do
			for roadIndex, road in CityLayout.ROADS do
				local class = CityLayout.CLASSES[road.class]
				for _, point in samples[roadIndex] do
					if toLot(lot, point) < class.width / 2 + class.sidewalk then
						error(`{lot.name} is on {road.name}`)
					end
				end
			end
			local others: { CityLayout.Lot } = {}
			table.move(CityLayout.LOTS, index + 1, #CityLayout.LOTS, 1, others)
			for _, home in CityLayout.HOMES do
				table.insert(others, home)
			end
			for _, other in others do
				local apart, sizes = lot.center - other.center, (lot.size + other.size) / 2
				if math.abs(apart.X) < sizes.X and math.abs(apart.Y) < sizes.Y then
					error(`{lot.name} overlaps {other.name}`)
				end
			end
		end
	end)

	t.test("job sites are on a road, away from junctions and each other", function()
		for _, site in CityLayout.SITES do
			local on = 0
			for index in CityLayout.ROADS do
				if CityPath.distance(lines[index], site.center) < JOIN then
					on = index
				end
			end
			expect.truthy(on > 0)
			for _, point in samples[on] do
				if (point - site.center).Magnitude < 45 then
					for other in CityLayout.ROADS do
						if other ~= on and CityPath.distance(lines[other], point) < JOIN then
							error(`{site.name} is too close to {CityLayout.ROADS[other].name}`)
						end
					end
				end
			end
			for _, other in CityLayout.SITES do
				expect.truthy(other == site or (other.center - site.center).Magnitude >= 70)
			end
		end
	end)

	t.test("20 homes, 10 estates, 16 sites downtown and 8 in the other districts, with unique names", function()
		local names, homes, estates = {}, 0, 0
		local sites: { [string]: number } = {}
		for _, home in CityLayout.HOMES do
			expect.falsy(names[home.name])
			names[home.name] = true
			if home.category == "Estate" then
				estates += 1
			else
				homes += 1
			end
		end
		for _, site in CityLayout.SITES do
			expect.falsy(names[site.name])
			names[site.name] = true
			expect.truthy(Districts.get(site.district))
			sites[site.district] = (sites[site.district] or 0) + 1
		end
		expect.equal(homes, 20)
		expect.equal(estates, 10)
		expect.deepEqual(sites, { Commercial = 8, Downtown = 16, Industrial = 8 })
	end)
end
