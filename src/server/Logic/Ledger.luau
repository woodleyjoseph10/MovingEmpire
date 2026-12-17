--!strict
-- Pure money arithmetic. EconomySystem applies these results; keeping the rules here makes
-- them unit-testable without players or DataStores.
-- Contract:
--   * amounts must be whole, finite, positive numbers no larger than MAX_TRANSACTION;
--   * a balance never goes below 0 (a spend larger than the balance is refused, not clamped);
--   * a balance never exceeds MAX_BALANCE (a grant that would pass it is capped there).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

type Result<T> = Types.Result<T>

local Ledger = {
	MAX_BALANCE = 1e12,
	MAX_TRANSACTION = 1e9,
}

local function validateAmount(amount: number): string?
	if type(amount) ~= "number" or amount ~= amount or amount == math.huge or amount == -math.huge then
		return "amount must be a finite number"
	end
	if amount % 1 ~= 0 then
		return "amount must be a whole number"
	end
	if amount <= 0 then
		return "amount must be positive"
	end
	if amount > Ledger.MAX_TRANSACTION then
		return "amount exceeds transaction limit"
	end
	return nil
end

-- New balance after adding `amount`.
function Ledger.grant(balance: number, amount: number): Result<number>
	local err = validateAmount(amount)
	if err then
		return { ok = false, err = err }
	end
	return { ok = true, value = math.min(balance + amount, Ledger.MAX_BALANCE) }
end

-- New balance after removing `amount`, or an error if the balance is too low.
function Ledger.spend(balance: number, amount: number): Result<number>
	local err = validateAmount(amount)
	if err then
		return { ok = false, err = err }
	end
	if amount > balance then
		return { ok = false, err = "insufficient funds" }
	end
	return { ok = true, value = balance - amount }
end

return Ledger
