--!strict
-- Tests for ReplicatedStorage.Shared.Logic.CargoLayout: the truck cargo packer.
-- Contract: items never overlap or leave the floor; only boxes stack (up to `stack`), nothing
-- rests on furniture; adding repacks when the simple placement fails; unloading hands out the
-- top item nearest the tailgate.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CargoLayout = require(ReplicatedStorage.Shared.Logic.CargoLayout)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

local function def(id: string): Furniture.FurnitureDefinition
	local definition = Furniture.get(id)
	assert(definition, `furniture {id}`)
	return definition
end

-- Every cell of every layer is used at most once and lies on the floor; stacked items sit on a box.
local function assertValid(expect: RunUnitTest.Expect, layout: CargoLayout.Layout)
	local spec = layout.spec
	local used: { [string]: string } = {}
	for id, placement in layout.placements do
		expect.truthy(placement.x >= 0 and placement.z >= 0)
		expect.truthy(placement.x + placement.w <= spec.width and placement.z + placement.d <= spec.length)
		expect.truthy(placement.layer < spec.stack)
		if placement.layer > 0 then
			expect.truthy(CargoLayout.stackable(layout.definitions[id]))
		end
		for x = placement.x, placement.x + placement.w - 1 do
			for z = placement.z, placement.z + placement.d - 1 do
				local key = `{x},{z},{placement.layer}`
				expect.equal(used[key], nil)
				used[key] = id
			end
		end
	end
	-- Anything above layer 0 must stand on a box below it.
	for id, placement in layout.placements do
		if placement.layer > 0 then
			local below = used[`{placement.x},{placement.z},{placement.layer - 1}`]
			expect.truthy(below ~= nil and CargoLayout.stackable(layout.definitions[below :: string]))
			expect.truthy(id ~= below)
		end
	end
end

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local spec: CargoLayout.Spec = { width = 6, length = 6, stack = 2 }

	t.test("footprints round up to whole cells", function()
		local w, d = CargoLayout.footprint(def("Sofa"))
		expect.equal(w, 3)
		expect.equal(d, 6)
		w, d = CargoLayout.footprint(def("CardboardBox"))
		expect.equal(w, 2)
		expect.equal(d, 2)
		expect.truthy(CargoLayout.stackable(def("FragileBox")))
		expect.falsy(CargoLayout.stackable(def("Dresser")))
	end)

	t.test("boxes stack up to the limit, then spread", function()
		local layout = CargoLayout.new(spec)
		for index = 1, 18 do
			local placement = CargoLayout.add(layout, `b{index}`, def("CardboardBox"))
			expect.truthy(placement ~= nil)
		end
		-- 9 floor spots x 2 high = 18; the 19th has no room.
		expect.equal(CargoLayout.add(layout, "b19", def("CardboardBox")), nil)
		expect.equal(CargoLayout.count(layout), 18)
		expect.equal(CargoLayout.used(layout), 1)
		assertValid(expect, layout)
	end)

	t.test("nothing stacks on furniture and pieces never overlap", function()
		local layout = CargoLayout.new({ width = 6, length = 12, stack = 3 })
		for index, id in { "Sofa", "Armchair", "CardboardBox", "CardboardBox", "CardboardBox", "CardboardBox" } do
			expect.truthy(CargoLayout.add(layout, `i{index}`, def(id)) ~= nil)
		end
		assertValid(expect, layout)
	end)

	t.test("adding repacks when the simple spot is gone", function()
		-- Boxes loaded first take the front; the sofa still fits after a repack.
		local layout = CargoLayout.new(spec)
		for index = 1, 3 do
			CargoLayout.add(layout, `b{index}`, def("CardboardBox"))
		end
		local placement = CargoLayout.add(layout, "sofa", def("Sofa"))
		expect.truthy(placement ~= nil)
		assertValid(expect, layout)
		-- Every item is still in the truck.
		expect.equal(CargoLayout.count(layout), 4)
	end)

	t.test("a full truck refuses and stays unchanged", function()
		local layout = CargoLayout.new(spec)
		expect.truthy(CargoLayout.add(layout, "bed", def("Bed")) == nil)
		expect.equal(CargoLayout.count(layout), 0)
		expect.truthy(CargoLayout.add(layout, "sofa1", def("Sofa")) ~= nil)
		expect.truthy(CargoLayout.add(layout, "sofa2", def("Sofa")) ~= nil)
		expect.equal(CargoLayout.add(layout, "sofa3", def("Sofa")), nil)
		expect.equal(CargoLayout.count(layout), 2)
		assertValid(expect, layout)
	end)

	t.test("unloading takes the top item nearest the tailgate", function()
		local layout = CargoLayout.new(spec)
		CargoLayout.add(layout, "sofa", def("Sofa"))
		CargoLayout.add(layout, "b1", def("CardboardBox"))
		CargoLayout.add(layout, "b2", def("CardboardBox"))
		local first = CargoLayout.nextOut(layout)
		expect.truthy(first ~= nil)
		expect.truthy(CargoLayout.isTop(layout, first :: string))
		-- Empty the truck one item at a time; it always offers something until it is empty.
		local removed = 0
		while CargoLayout.nextOut(layout) do
			CargoLayout.remove(layout, CargoLayout.nextOut(layout) :: string)
			removed += 1
			expect.truthy(removed <= 3)
		end
		expect.equal(removed, 3)
		expect.equal(CargoLayout.count(layout), 0)
	end)

	t.test("placements sit inside the bed, on the floor", function()
		local layout = CargoLayout.new(spec)
		local placement = CargoLayout.add(layout, "b", def("CardboardBox"))
		assert(placement, "placed")
		local cframe = CargoLayout.localCFrame(spec, placement, def("CardboardBox"))
		expect.truthy(math.abs(cframe.Position.X) <= spec.width / 2)
		expect.truthy(cframe.Position.Z > 0 and cframe.Position.Z < spec.length)
		expect.equal(cframe.Position.Y, def("CardboardBox").restHeight)
	end)
end
