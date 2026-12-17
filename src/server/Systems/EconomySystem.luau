--!strict
-- The only system that changes player money. There is no client-facing remote that grants
-- or spends money; other server systems call grant()/trySpend() with a reason code.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Ledger = require(ServerScriptService.Server.Logic.Ledger)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

type Result<T> = Types.Result<T>

export type Transaction = {
	delta: number,
	balance: number,
	reason: string,
	at: number,
}

local LOG_SIZE = 50
local MAX_REASON_LENGTH = 64

local writeMoney: PlayerDataSystem.MoneyWriter? = nil
-- Recent transactions per player for this server session (debugging / support).
local logs: { [Player]: { Transaction } } = {}

local EconomySystem = {
	-- (player, newBalance, delta, reason)
	MoneyChanged = Signal.new() :: Signal.Signal<Player, number, number, string>,
}

local function record(player: Player, delta: number, balance: number, reason: string)
	local log = logs[player]
	if log == nil then
		log = {}
		logs[player] = log
	end
	table.insert(log, { delta = delta, balance = balance, reason = reason, at = os.time() })
	if #log > LOG_SIZE then
		table.remove(log, 1)
	end
end

local function apply(
	player: Player,
	amount: number,
	reason: string,
	operation: (balance: number, amount: number) -> Result<number>
): Result<number>
	if type(reason) ~= "string" or #reason == 0 or #reason > MAX_REASON_LENGTH then
		return { ok = false, err = "invalid reason" }
	end
	local data = PlayerDataSystem.getData(player)
	if data == nil then
		return { ok = false, err = "player data not ready" }
	end
	local writer = writeMoney
	assert(writer, "[EconomySystem] used before init()")

	local result = operation(data.money, amount)
	if not result.ok then
		return result
	end
	local newBalance = result.value
	local delta = newBalance - data.money
	if not writer(player, newBalance) then
		return { ok = false, err = "player data not ready" }
	end
	record(player, delta, newBalance, reason)
	EconomySystem.MoneyChanged:Fire(player, newBalance, delta, reason)
	return { ok = true, value = newBalance }
end

-- Adds money. Returns the new balance.
function EconomySystem.grant(player: Player, amount: number, reason: string): Result<number>
	return apply(player, amount, reason, Ledger.grant)
end

-- Removes money only if the player can afford it. Returns the new balance.
function EconomySystem.trySpend(player: Player, amount: number, reason: string): Result<number>
	return apply(player, amount, reason, Ledger.spend)
end

function EconomySystem.getBalance(player: Player): number?
	local data = PlayerDataSystem.getData(player)
	return if data then data.money else nil
end

function EconomySystem.getRecentTransactions(player: Player): { Transaction }
	return table.clone(logs[player] or {})
end

function EconomySystem.init()
	writeMoney = PlayerDataSystem.claimMoneyWriter()
	PlayerDataSystem.PlayerReleasing:Connect(function(player: Player)
		logs[player] = nil
	end)
end

return EconomySystem
