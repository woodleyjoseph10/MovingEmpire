--!strict
-- Tests for ServerScriptService.Server.Logic.Ledger: money arithmetic rules.
-- Contract: whole positive finite amounts only; balance never below 0; capped at MAX_BALANCE.
local ServerScriptService = game:GetService("ServerScriptService")

local Ledger = require(ServerScriptService.Server.Logic.Ledger)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	-- Granting adds to the balance.
	t.test("grant adds", function()
		local result = Ledger.grant(100, 50)
		expect.truthy(result.ok)
		if result.ok then
			expect.equal(result.value, 150)
		end
	end)

	-- Spending subtracts from the balance.
	t.test("spend subtracts", function()
		local result = Ledger.spend(100, 40)
		expect.truthy(result.ok)
		if result.ok then
			expect.equal(result.value, 60)
		end
	end)

	-- Spending the exact balance leaves zero.
	t.test("spend exact balance reaches zero", function()
		local result = Ledger.spend(75, 75)
		expect.truthy(result.ok)
		if result.ok then
			expect.equal(result.value, 0)
		end
	end)

	-- Spending more than the balance is refused (balance can never go negative).
	t.test("overspend is refused", function()
		local result = Ledger.spend(10, 11)
		expect.falsy(result.ok)
	end)

	-- Spending anything from zero is refused.
	t.test("spend from zero is refused", function()
		expect.falsy(Ledger.spend(0, 1).ok)
	end)

	-- Zero, negative, fractional, NaN and infinite amounts are refused for both operations.
	t.test("invalid amounts are refused", function()
		for _, amount in { 0, -5, 1.5, 0 / 0, math.huge, -math.huge } do
			expect.falsy(Ledger.grant(100, amount).ok)
			expect.falsy(Ledger.spend(100, amount).ok)
		end
	end)

	-- A negative grant cannot be used to remove money.
	t.test("negative grant does not reduce balance", function()
		expect.falsy(Ledger.grant(100, -100).ok)
	end)

	-- Amounts above the per-transaction limit are refused.
	t.test("transaction limit enforced", function()
		expect.falsy(Ledger.grant(0, Ledger.MAX_TRANSACTION + 1).ok)
		expect.truthy(Ledger.grant(0, Ledger.MAX_TRANSACTION).ok)
	end)

	-- Grants are capped at the maximum balance.
	t.test("balance is capped", function()
		local result = Ledger.grant(Ledger.MAX_BALANCE - 10, 1000)
		expect.truthy(result.ok)
		if result.ok then
			expect.equal(result.value, Ledger.MAX_BALANCE)
		end
	end)
end
