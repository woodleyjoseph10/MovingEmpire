--!strict
-- Tells Roblox how far new players get (Creator Hub, Analytics, Funnels): one step each, for a company that has not
-- finished its first two jobs. Counts only; nothing in the game depends on it. Studio sends nothing.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local ContractSystem = require(script.Parent.ContractSystem)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local VehicleSystem = require(script.Parent.VehicleSystem)

-- Roblox refuses names with a comma or a quotation mark, single ones too.
local STEPS = {
	"Company opened",
	"First job taken",
	"First box picked up",
	"First box in the truck",
	"Driver seat taken",
	"First job on the road",
	"First job arrived",
	"First job paid",
	"Second job taken",
	"Second job paid",
}
-- Step of a job's state for the first job.
local OF_STATE: { [string]: number } = { Accepted = 2, Loading = 4, InTransit = 6, Unloading = 7, Completed = 8 }
local PICKED_UP, DRIVING, PAID = 3, 5, 8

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
			reached[player] = PAID
		end
	end)
	ContractSystem.StateChanged:Connect(function(contract: ContractSystem.Contract)
		local player = contract.owner
		local before = reached[player]
		if before == nil then
			return
		elseif before < PAID then
			reach(player, OF_STATE[contract.state] or 0)
		else
			reach(player, if contract.state == "Completed" then #STEPS else PAID + 1)
		end
	end)
	FurnitureSystem.ItemChanged:Connect(function(item: FurnitureSystem.Item)
		local player = item.holder
		if player and (reached[player] or PAID) < PICKED_UP then
			reach(player, PICKED_UP)
		end
	end)
	VehicleSystem.DriverSeated:Connect(function(player: Player)
		-- Before the first box is in, taking a seat is no step forward.
		if reached[player] == DRIVING - 1 then
			reach(player, DRIVING)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		reached[player] = nil
	end)
end

return AnalyticsSystem
