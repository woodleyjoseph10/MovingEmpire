--!strict
-- Tests for ReplicatedStorage.Shared.Util.Janitor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage.Shared.Util.Janitor)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	-- Cleanup disconnects connections, destroys instances and calls functions.
	t.test("cleans every kind of item", function()
		local janitor = Janitor.new()
		local event = Instance.new("BindableEvent")
		local connection = event.Event:Connect(function() end)
		janitor:Add(connection)
		local part = Instance.new("Part")
		part.Parent = workspace
		janitor:Add(part)
		local called = false
		janitor:Add(function()
			called = true
		end)
		janitor:Cleanup()
		expect.falsy(connection.Connected)
		expect.equal(part.Parent, nil)
		expect.truthy(called)
		event:Destroy()
	end)

	-- Items are released in reverse order of addition.
	t.test("reverse order", function()
		local janitor = Janitor.new()
		local order: { number } = {}
		janitor:Add(function()
			table.insert(order, 1)
		end)
		janitor:Add(function()
			table.insert(order, 2)
		end)
		janitor:Cleanup()
		expect.deepEqual(order, { 2, 1 })
	end)

	-- A failing item does not stop the rest from being cleaned.
	t.test("failures are isolated", function()
		local janitor = Janitor.new()
		local reached = false
		janitor:Add(function()
			reached = true
		end)
		janitor:Add(function()
			error("cleanup failure (expected in this test)")
		end)
		janitor:Cleanup()
		expect.truthy(reached)
	end)

	-- Cleanup is reusable and a second call does nothing extra.
	t.test("cleanup twice is safe", function()
		local janitor = Janitor.new()
		local calls = 0
		janitor:Add(function()
			calls += 1
		end)
		janitor:Cleanup()
		janitor:Cleanup()
		expect.equal(calls, 1)
	end)
end
