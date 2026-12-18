--!strict
-- Company progression: lifetime XP, the level derived from it, and job statistics.
-- The only writer of company.totalXp / company.level. There is no client remote that awards
-- XP; it is granted by server systems (ContractSystem on a paid, completed contract).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NotificationSystem = require(script.Parent.NotificationSystem)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local Progression = require(ReplicatedStorage.Shared.Logic.Progression)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local MAX_XP_GRANT = 100000

local CompanySystem = {
	-- Fires once per award that crosses one or more level thresholds: (player, oldLevel, newLevel).
	LevelUp = Signal.new() :: Signal.Signal<Player, number, number>,
}

-- Adds company XP and re-derives the level. Returns false (and changes nothing) if the
-- player's data is not ready or the amount is not a whole number in [1, MAX_XP_GRANT].
function CompanySystem.addXp(player: Player, amount: number): boolean
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount % 1 ~= 0 or amount > MAX_XP_GRANT then
		return false
	end
	local oldLevel, newLevel = 1, 1
	local ok = PlayerDataSystem.update(player, "company", function(data)
		local totalXp, before, after = Progression.award(data.company.totalXp, amount)
		data.company.totalXp = totalXp
		data.company.level = after
		oldLevel, newLevel = before, after
	end)
	if ok and newLevel > oldLevel then
		CompanySystem.LevelUp:Fire(player, oldLevel, newLevel)
		-- Deferred so it follows any toast the caller sends for the same event (e.g. "Job complete").
		task.defer(function()
			if player.Parent ~= nil then
				NotificationSystem.notify(player, "Success", `Company level up! You are now level {newLevel}.`)
			end
		end)
	end
	return ok
end

-- Records a completed contract in the player's statistics.
function CompanySystem.recordContractCompleted(player: Player, earnings: number, templateId: string): boolean
	return PlayerDataSystem.update(player, "stats", function(data)
		data.stats.contractsCompleted += 1
		data.stats.lifetimeEarnings += math.max(0, math.floor(earnings))
		local byTemplate = data.stats.contractsByTemplate
		byTemplate[templateId] = (byTemplate[templateId] or 0) + 1
	end)
end

return CompanySystem
