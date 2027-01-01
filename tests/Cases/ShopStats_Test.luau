--!strict
-- Tests for Schemas.ShopReport and ServerScriptService.Server.Logic.ShopStats.
-- Contract: a client can only name things of the catalog, and nothing it sends looks like a purchase.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Schemas = require(ReplicatedStorage.Shared.Net.Schemas)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local ShopStats = require(ServerScriptService.Server.Logic.ShopStats)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	local function accepts(step: string, id: unknown): boolean
		return Schemas.ShopReport({ step = step, id = id }).ok
	end

	t.test("reports name things of the catalog", function()
		expect.truthy(accepts("Open", "Cash"))
		expect.truthy(accepts("Look", "Passes"))
		expect.truthy(accepts("Look", "PaintOcean"))
		for _, product in Shop.PRODUCTS do
			expect.truthy(accepts("Press", product.id))
		end
	end)

	t.test("anything else is refused", function()
		expect.falsy(accepts("Open", "PaintOcean"))
		expect.falsy(accepts("Look", "FundsSmall"))
		expect.falsy(accepts("Press", "Cash"))
		expect.falsy(accepts("Press", "Free money"))
		expect.falsy(accepts("Bought", "VIP"))
		expect.falsy(accepts("Press", 5))
		expect.falsy(Schemas.ShopReport({ step = "Press", id = "VIP", price = 1 }).ok)
		expect.falsy(Schemas.ShopReport(nil).ok)
	end)

	-- Roblox refuses names with these, and splits nothing finer than the groups.
	t.test("names and groups Roblox accepts", function()
		for _, product in Shop.PRODUCTS do
			expect.equal(string.find(product.id, "[,'\"]"), nil)
		end
		local groups = {}
		for index, number in { 0, 1, 2, 3, 5, 6, 10, 11, 20, 21, 500 } do
			groups[index] = ShopStats.group(number)
		end
		expect.deepEqual(groups, { "0", "1", "2", "3-5", "3-5", "6-10", "6-10", "11-20", "11-20", "21+", "21+" })
	end)

	t.test("counted once per visit", function()
		local seen: { [string]: true } = {}
		expect.truthy(ShopStats.isNew(seen, "Look PaintOcean"))
		expect.falsy(ShopStats.isNew(seen, "Look PaintOcean"))
		expect.truthy(ShopStats.isNew(seen, "Press PaintOcean"))
	end)

	t.test("first purchase", function()
		expect.truthy(ShopStats.isFirst(1, { VIP = false }))
		expect.truthy(ShopStats.isFirst(0, { VIP = true }))
		expect.falsy(ShopStats.isFirst(1, { VIP = true }))
		expect.falsy(ShopStats.isFirst(2, {}))
	end)
end
