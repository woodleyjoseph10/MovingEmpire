--!strict
-- Tells Roblox how far new players get (Creator Hub, Analytics, Funnels): one step each, for a company that has not
-- finished its first two jobs. Counts only; nothing in the game depends on it. Studio sends nothing.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local ContractSystem = require(script.Parent.ContractSystem)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)

local STEPS = {
	"Company opened",
	"First job taken",
	"First job loading",
	"First job on the road",
	"First job arrived",
	"First job paid",
	"Second job taken",
	"Second job paid",
}
-- Step of a job's state for the first job.
local OF_STATE: { [string]: number } = { Accepted = 2, Loading = 3, InTransit = 4, Unloading = 5, Completed = 6 }

local reached: { [Player]: number } = {}

local AnalyticsSystem = {}

-- Reports every step up to this one that has not been: a funnel has no gaps.
local function reach(player: Player, step: number)
	for index = (reached[player] or 0) + 1, step do
		reached[player] = index
		local ok, err = pcall(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, index, STEPS[index])
		end)
		if not ok then
			warn(`[AnalyticsSystem] step {index}: {err}`)
		end
	end
end

function AnalyticsSystem.init()
	PlayerDataSystem.PlayerReady:Connect(function(player: Player)
		local data = PlayerDataSystem.getData(player)
		if data and data.stats.contractsCompleted == 0 then
			reach(player, 1)
		elseif data and data.stats.contractsCompleted == 1 and reached[player] == nil then
			reached[player] = 6
		end
	end)
	ContractSystem.StateChanged:Connect(function(contract: ContractSystem.Contract)
		local player = contract.owner
		local before = reached[player]
		if before == nil then
			return
		elseif before < 6 then
			reach(player, OF_STATE[contract.state] or 0)
		else
			reach(player, if contract.state == "Completed" then 8 else 7)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		reached[player] = nil
	end)
end

return AnalyticsSystem
