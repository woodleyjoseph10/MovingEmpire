--!strict
-- The company goal chain (Shared.Config.Objectives). Whenever a player's data changes, checks
-- whether their current goal is met; if so marks it done (before paying, so a goal pays once)
-- and grants its reward through EconomySystem and CompanySystem. Then moves on to the next.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BusinessSystem = require(script.Parent.BusinessSystem)
local CompanySystem = require(script.Parent.CompanySystem)
local EconomySystem = require(script.Parent.EconomySystem)
local NotificationSystem = require(script.Parent.NotificationSystem)
local ObjectiveLogic = require(ReplicatedStorage.Shared.Logic.ObjectiveLogic)
local Objectives = require(ReplicatedStorage.Shared.Config.Objectives)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)

local pending: { [Player]: boolean } = {}

local ObjectiveSystem = {}

-- Completes every consecutive goal that is already met. Returns how many were completed.
function ObjectiveSystem.check(player: Player): number
	local completed = 0
	for _ = 1, #Objectives.LIST do
		local data = PlayerDataSystem.getData(player)
		if data == nil then
			return completed
		end
		local current = ObjectiveLogic.current(data.objectives)
		if current == nil or not ObjectiveLogic.isMet(current, BusinessSystem.objectiveFacts(data)) then
			return completed
		end
		local id = current.id
		local marked = PlayerDataSystem.update(player, "objectives", function(d)
			d.objectives[id] = true
		end)
		if not marked then
			return completed
		end
		completed += 1
		if current.rewardMoney > 0 then
			local result = EconomySystem.grant(player, current.rewardMoney, `objective:{id}`)
			if not result.ok then
				warn(`[ObjectiveSystem] reward failed for {player.UserId} ({id}): {result.err}`)
			end
		end
		if current.rewardXp > 0 then
			CompanySystem.addXp(player, current.rewardXp)
		end
		NotificationSystem.notify(
			player,
			"Success",
			if current.rewardXp > 0
				then `Goal complete: {current.text}! +${current.rewardMoney} and +{current.rewardXp} XP`
				else `Goal complete: {current.text}! +${current.rewardMoney}`
		)
	end
	return completed
end

-- Checks once at the end of the frame, however many sections changed.
local function schedule(player: Player)
	if pending[player] then
		return
	end
	pending[player] = true
	task.defer(function()
		pending[player] = nil
		if player.Parent ~= nil then
			ObjectiveSystem.check(player)
		end
	end)
end

function ObjectiveSystem.init()
	PlayerDataSystem.PlayerReady:Connect(schedule)
	PlayerDataSystem.DataChanged:Connect(function(player: Player, section: string)
		if section ~= "objectives" and section ~= "settings" and section ~= "money" then
			schedule(player)
		end
	end)
	PlayerDataSystem.PlayerReleasing:Connect(function(player: Player)
		pending[player] = nil
	end)
end

return ObjectiveSystem
