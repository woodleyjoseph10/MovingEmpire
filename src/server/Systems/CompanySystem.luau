--!strict
-- The company progression interface. M1: experience points and job statistics only
-- (levels, unlocks and upgrades come in later milestones).

local PlayerDataSystem = require(script.Parent.PlayerDataSystem)

local MAX_XP_GRANT = 100000

local CompanySystem = {}

-- Adds company XP. Returns false if the player's data is not ready or the amount is invalid.
function CompanySystem.addXp(player: Player, amount: number): boolean
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount % 1 ~= 0 or amount > MAX_XP_GRANT then
		return false
	end
	return PlayerDataSystem.update(player, "company", function(data)
		data.company.xp += amount
	end)
end

-- Records a completed contract in the player's statistics.
function CompanySystem.recordContractCompleted(player: Player, earnings: number): boolean
	return PlayerDataSystem.update(player, "stats", function(data)
		data.stats.contractsCompleted += 1
		data.stats.lifetimeEarnings += math.max(0, math.floor(earnings))
	end)
end

return CompanySystem
