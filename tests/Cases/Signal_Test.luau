--!strict
-- Tests for ReplicatedStorage.Shared.Util.Signal.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	-- Connected listeners receive fired arguments.
	t.test("delivers arguments", function()
		local signal = Signal.new() :: Signal.Signal<number, string>
		local gotNumber, gotString = 0, ""
		signal:Connect(function(n, s)
			gotNumber, gotString = n, s
		end)
		signal:Fire(7, "x")
		expect.equal(gotNumber, 7)
		expect.equal(gotString, "x")
	end)

	-- Disconnected listeners are not called.
	t.test("disconnect stops delivery", function()
		local signal = Signal.new() :: Signal.Signal<>
		local calls = 0
		local connection = signal:Connect(function()
			calls += 1
		end)
		connection:Disconnect()
		signal:Fire()
		expect.equal(calls, 0)
		expect.falsy(connection.Connected)
	end)

	-- Once listeners fire a single time.
	t.test("once fires once", function()
		local signal = Signal.new() :: Signal.Signal<>
		local calls = 0
		signal:Once(function()
			calls += 1
		end)
		signal:Fire()
		signal:Fire()
		expect.equal(calls, 1)
	end)

	-- An erroring listener does not stop other listeners.
	t.test("errors are isolated", function()
		local signal = Signal.new() :: Signal.Signal<>
		local reached = false
		signal:Connect(function()
			error("listener failure (expected in this test)")
		end)
		signal:Connect(function()
			reached = true
		end)
		signal:Fire()
		expect.truthy(reached)
	end)

	-- A listener that disconnects another during Fire does not break iteration.
	t.test("disconnect during fire is safe", function()
		local signal = Signal.new() :: Signal.Signal<>
		local calls = 0
		local second: Signal.Connection? = nil
		signal:Connect(function()
			calls += 1
			if second then
				second:Disconnect()
			end
		end)
		second = signal:Connect(function()
			calls += 1
		end)
		signal:Fire()
		signal:Fire()
		expect.truthy(calls >= 2)
	end)

	-- DisconnectAll removes every listener.
	t.test("disconnect all", function()
		local signal = Signal.new() :: Signal.Signal<>
		local calls = 0
		signal:Connect(function()
			calls += 1
		end)
		signal:DisconnectAll()
		signal:Fire()
		expect.equal(calls, 0)
	end)
end
