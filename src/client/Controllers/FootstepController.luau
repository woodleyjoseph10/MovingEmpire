--!strict
-- Your own steps sound like the ground you walk on: it retunes the running sound that the engine makes
-- (Shared.Logic.Footsteps). Other players keep the engine's sound.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AirController = require(script.Parent.AirController)
local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Footsteps = require(ReplicatedStorage.Shared.Logic.Footsteps)
local Weather = require(ReplicatedStorage.Shared.Logic.Weather)

local FootstepController = {}

local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	-- Made by the engine's RbxCharacterSounds script.
	local running = root and root:WaitForChild("Running", 10)
	if not (humanoid and humanoid:IsA("Humanoid") and running and running:IsA("Sound")) then
		return
	end
	local speed, volume = running.PlaybackSpeed, running.Volume
	local function retune()
		local material = humanoid.FloorMaterial
		if material == Enum.Material.Air then
			return
		end
		local rain = if AirController.covered() then 0 else Weather.rain(Workspace:GetServerTimeNow())
		local pitch, share = Footsteps.tone(material, rain)
		running.PlaybackSpeed, running.Volume = speed * pitch, volume * share
	end
	humanoid:GetPropertyChangedSignal("FloorMaterial"):Connect(retune)
	retune()
end

function FootstepController.start()
	local district = Workspace:WaitForChild("District", 60)
	if district == nil or district:GetAttribute("Layout") ~= CityLayout.ID then
		return
	end
	local player = Players.LocalPlayer
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
end

return FootstepController
