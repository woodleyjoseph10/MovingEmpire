--!strict
-- Tests for ServerScriptService.Server.Logic.BayOccupancy: choosing a depot bay for a new truck.
-- Contract: a bay is chosen only if it is neither reserved nor physically blocked; bays are
-- tried in order; nil when every bay is taken. Only collidable parts block; ignored instances
-- (player characters) never do.
-- The geometry tests build temporary parts far above the map and destroy them afterwards.
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local BayOccupancy = require(ServerScriptService.Server.Logic.BayOccupancy)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	local function set(items: { string }): (string) -> boolean
		return function(bay: string): boolean
			return table.find(items, bay) ~= nil
		end
	end
	local bays = { "Spot1", "Spot2", "Spot3" }

	-- With every bay free, the first one is used.
	t.test("free bays: first bay wins", function()
		expect.equal(BayOccupancy.choose(bays, set({}), set({})), "Spot1")
	end)

	-- Fall reset (2-7): a truck returns to its own bay when that bay is clear, even though the
	-- bay is reserved (by the truck itself).
	t.test("landing: own clear bay", function()
		expect.equal(BayOccupancy.chooseLanding("Spot2", bays, set({ "Spot2" }), set({})), "Spot2")
	end)

	-- Another player's truck parked in the bay: land in the first clear bay nobody reserved.
	t.test("landing: own bay blocked, unreserved clear bay chosen", function()
		local chosen = BayOccupancy.chooseLanding("Spot1", bays, set({ "Spot1", "Spot2" }), set({ "Spot1" }))
		expect.equal(chosen, "Spot3")
	end)

	-- Every other bay is reserved (their trucks are out): a clear reserved bay beats stacking.
	t.test("landing: only reserved bays are clear", function()
		local chosen = BayOccupancy.chooseLanding("Spot1", bays, set({ "Spot1", "Spot2", "Spot3" }), set({ "Spot1" }))
		expect.equal(chosen, "Spot2")
	end)

	-- Nothing is clear: fall back to the truck's own bay rather than losing the truck.
	t.test("landing: every bay blocked falls back to own bay", function()
		local chosen = BayOccupancy.chooseLanding("Spot3", bays, set({}), set({ "Spot1", "Spot2", "Spot3" }))
		expect.equal(chosen, "Spot3")
	end)

	-- A bay with a truck physically parked in it is skipped even though nothing reserves it.
	t.test("blocked bay is skipped", function()
		expect.equal(BayOccupancy.choose(bays, set({}), set({ "Spot1" })), "Spot2")
	end)

	-- Reserved bays are skipped; blocked checks are not needed for them.
	t.test("reserved bay is skipped", function()
		local checked: { string } = {}
		local chosen = BayOccupancy.choose(bays, set({ "Spot1", "Spot2" }), function(bay: string): boolean
			table.insert(checked, bay)
			return false
		end)
		expect.equal(chosen, "Spot3")
		expect.deepEqual(checked, { "Spot3" })
	end)

	-- Mixed reserved and blocked bays leave the last free one.
	t.test("mixed reserved and blocked", function()
		expect.equal(BayOccupancy.choose(bays, set({ "Spot1" }), set({ "Spot2" })), "Spot3")
	end)

	-- Every bay reserved or blocked: no bay.
	t.test("all bays occupied", function()
		expect.equal(BayOccupancy.choose(bays, set({ "Spot1", "Spot3" }), set({ "Spot2" })), nil)
		expect.equal(BayOccupancy.choose(bays, set({}), set(bays)), nil)
		expect.equal(BayOccupancy.choose({}, set({}), set({})), nil)
	end)

	-- The checked volume sits on the bay floor and covers its footprint.
	t.test("volume covers the bay footprint", function()
		local bay = Instance.new("Part")
		bay.Size = Vector3.new(10, 0.2, 21)
		bay.CFrame = CFrame.new(5, 1, 7)
		local center, size = BayOccupancy.volumeFor(bay)
		expect.equal(size, Vector3.new(10, 10, 21))
		expect.truthy(math.abs(center.Position.Y - (0.9 + 0.5 + 5)) < 1e-4)
		expect.equal(center.Position.X, 5)
		expect.equal(center.Position.Z, 7)
		bay:Destroy()
	end)

	-- Real overlap queries against temporary parts.
	t.test("geometry: free, blocked, non-collidable, ignored", function()
		local folder = Instance.new("Folder")
		folder.Name = "BayOccupancyTest"
		folder.Parent = Workspace
		local ok, err = pcall(function()
			local bay = Instance.new("Part")
			bay.Anchored = true
			bay.CanCollide = false
			bay.Size = Vector3.new(10, 0.2, 21)
			bay.CFrame = CFrame.new(3000, 1000, 3000)
			bay.Parent = folder

			-- The floor under the bay and the bay marking itself do not count.
			local floor = Instance.new("Part")
			floor.Anchored = true
			floor.Size = Vector3.new(40, 1, 40)
			floor.CFrame = CFrame.new(3000, 999.4, 3000)
			floor.Parent = folder
			expect.falsy(BayOccupancy.isBlocked(bay, {}))

			-- A collidable truck-sized part in the bay blocks it.
			local parked = Instance.new("Part")
			parked.Anchored = true
			parked.Size = Vector3.new(7, 4, 16)
			parked.CFrame = CFrame.new(3001, 1003, 3004)
			parked.Parent = folder
			expect.truthy(BayOccupancy.isBlocked(bay, {}))

			-- Ignored instances (characters) never block.
			expect.falsy(BayOccupancy.isBlocked(bay, { parked }))

			-- Non-collidable parts (wheels, carried boxes, markings) never block.
			parked.CanCollide = false
			expect.falsy(BayOccupancy.isBlocked(bay, {}))

			-- Something partly overlapping the bay edge still blocks.
			parked.CanCollide = true
			parked.CFrame = CFrame.new(3007, 1003, 3000) -- spans x 3003.5..3010.5; bay ends at 3005
			expect.truthy(BayOccupancy.isBlocked(bay, {}))

			-- Something next to the bay does not.
			parked.CFrame = CFrame.new(3014, 1003, 3000)
			expect.falsy(BayOccupancy.isBlocked(bay, {}))
		end)
		folder:Destroy()
		if not ok then
			error(err, 0)
		end
	end)
end
