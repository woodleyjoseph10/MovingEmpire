--!strict
-- Applies the company's carry-speed bonus (equipment and employees, Shared.Logic.Bonuses):
-- characters walk at Equipment.CARRY_WALK_SPEED * (1 + bonus) while carrying an item, times the
-- item's handling factor (Shared.Logic.Handling: big pieces are slow by hand, quick on a dolly or
-- hand truck), and at the normal speed otherwise. The server sets WalkSpeed; the client never does.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bonuses = require(ReplicatedStorage.Shared.Logic.Bonuses)
local BusinessSystem = require(script.Parent.BusinessSystem)
local Equipment = require(ReplicatedStorage.Shared.Config.Equipment)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local Handling = require(ReplicatedStorage.Shared.Logic.Handling)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)

local PerksSystem = {}

-- The walking speed a player should have right now.
function PerksSystem.walkSpeedFor(player: Player): number
	local itemId = player:GetAttribute("CarryingItemId")
	if itemId == nil then
		return Equipment.WALK_SPEED
	end
	local speed = Bonuses.carrySpeed(BusinessSystem.getBonuses(player))
	local item = if type(itemId) == "string" then FurnitureSystem.get(itemId) else nil
	if item then
		-- Heavy pieces slow you down unless the company's dolly or hand truck rolls them.
		speed *= Handling.hold(item.definition, BusinessSystem.getEquipment(player)).speedFactor
	end
	return speed
end

local function apply(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = PerksSystem.walkSpeedFor(player)
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("CarryingItemId"):Connect(function()
		apply(player)
	end)
	player.CharacterAdded:Connect(function(character: Model)
		character:WaitForChild("Humanoid", 10)
		apply(player)
	end)
	apply(player)
end

function PerksSystem.init()
	PlayerDataSystem.DataChanged:Connect(function(player: Player, section: string)
		if section == "equipment" or section == "employees" then
			apply(player)
		end
	end)
end

function PerksSystem.start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return PerksSystem
