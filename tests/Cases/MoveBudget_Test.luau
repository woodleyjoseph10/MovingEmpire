--!strict
-- Tests for Server.Logic.MoveBudget: a stuttering connection is no cheating, a teleport is.
local ServerScriptService = game:GetService("ServerScriptService")

local MoveBudget = require(ServerScriptService.Server.Logic.MoveBudget)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	-- The starter truck: 40 studs/s, checked every half second against a limit of 69.
	local SPEED, LIMIT, DT = 40, 69, 0.5

	-- Drives, is silent for `silence` seconds while it keeps driving, then everything arrives in one check.
	local function stutter(silence: number): boolean
		local budget, ok = 0, true
		for _ = 1, 4 do
			budget, ok = MoveBudget.spend(budget, SPEED * DT, LIMIT, DT)
			expect.equal(ok, true)
		end
		for _ = 1, silence / DT do
			budget, ok = MoveBudget.spend(budget, 0, LIMIT, DT)
			expect.equal(ok, true)
		end
		budget, ok = MoveBudget.spend(budget, SPEED * (silence + DT), LIMIT, DT)
		return ok
	end

	t.test("a stutter of up to six seconds is fine", function()
		for _, silence in { 0, 0.5, 1, 2, 4, 6 } do
			expect.equal(stutter(silence), true)
		end
	end)

	t.test("a teleport is not", function()
		local budget = 0
		for _ = 1, 1000 do
			budget = MoveBudget.spend(budget, 0, LIMIT, DT)
		end
		local left, ok = MoveBudget.spend(budget, 400, LIMIT, DT)
		expect.equal(ok, false)
		expect.equal(left, 0)
	end)

	t.test("driving above the limit runs out", function()
		local budget, ok, checks = 0, true, 0
		while ok and checks < 100 do
			budget, ok = MoveBudget.spend(budget, 2 * LIMIT * DT, LIMIT, DT)
			checks += 1
		end
		expect.equal(ok, false)
	end)
end
