--!strict
-- Looks (Shared.Config.Looks): what a player wears goes on their character, their crew and over their head. Trucks are
-- painted by FleetSystem, lots by LotSystem, owned looks come from ShopSystem and PassSystem. A look earned by
-- a level goes on by itself where nothing is worn. The job effect is played by every client (FeedbackController), which
-- follows two attributes of the player: JobEffect and JobsDone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local CompanySystem = require(script.Parent.CompanySystem)
local Dress = require(ReplicatedStorage.Shared.Util.Dress)
local Looks = require(ReplicatedStorage.Shared.Config.Looks)
local PassSystem = require(script.Parent.PassSystem)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)

local PLATE_DISTANCE = 60

local LooksSystem = {}

local function dressCharacter(player: Player)
	local data, character = PlayerDataSystem.getData(player), player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	if data == nil or character == nil or humanoid == nil or head == nil then
		return
	end
	local worn = data.cosmetics.worn
	Dress.wear(character, worn)

	local old = head:FindFirstChild("LookPlate")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "LookPlate"
	gui.Size = UDim2.fromOffset(320, 60)
	-- Stands on its lower edge, just above the tallest hat, so no hat covers it from any distance.
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.3, 0)
	gui.MaxDistance = PLATE_DISTANCE
	gui.LightInfluence = 0
	local shown = Dress.plate(gui, player.DisplayName, worn) ~= nil
	gui.Parent = if shown then head else nil
	-- Roblox's own name would show through the plate.
	humanoid.DisplayDistanceType = if shown
		then Enum.HumanoidDisplayDistanceType.None
		else Enum.HumanoidDisplayDistanceType.Viewer
end

local function refresh(player: Player)
	local data = PlayerDataSystem.getData(player)
	if data == nil then
		return
	end
	player:SetAttribute("JobEffect", data.cosmetics.worn.Effect)
	player:SetAttribute("ToolLook", data.cosmetics.worn.Tools) -- for FurnitureSystem
	dressCharacter(player)
	local crew = Workspace:FindFirstChild("JobNpcs")
	for _, member in if crew then crew:GetChildren() else {} do
		if member:IsA("Model") and member:GetAttribute("Owner") == player.UserId then
			Dress.wear(member, data.cosmetics.worn)
		end
	end
end

-- Puts on a look the player owns or that is free. A slot instead of a look goes back to normal, a pass they have goes on whole.
function LooksSystem.wear(player: Player, id: string)
	if PassSystem.get(player)[id] then
		PlayerDataSystem.update(player, "cosmetics", function(d)
			Looks.putOn(d.cosmetics.worn, id)
		end)
		return
	end
	local data = PlayerDataSystem.getData(player)
	local look = Looks.get(id)
	if
		data == nil
		or (look and not Looks.owns(PassSystem.ownedLooks(player), id))
		or (look == nil and not Looks.isSlot(id))
	then
		return
	end
	PlayerDataSystem.update(player, "cosmetics", function(d)
		if look then
			d.cosmetics.worn[look.slot] = id
		else
			d.cosmetics.worn[id] = nil
		end
	end)
end

-- Truck bodies and the meshes of looks where clients can see them, for the try-on view.
local function shareModels()
	local library = ServerStorage:FindFirstChild("AssetLibrary")
	local models = Instance.new("Folder")
	models.Name = "LookModels"
	local bodies = library and library:FindFirstChild("VehicleBodies")
	for _, item in if bodies then bodies:GetChildren() else {} do
		item:Clone().Parent = models
	end
	-- The boxes of the big moments (UI/Stage).
	local equipment = library and library:FindFirstChild("Equipment")
	for _, item in if equipment then equipment:GetChildren() else {} do
		if string.find(item.Name, "^ME_Box") then
			item:Clone().Parent = models
		end
	end
	for _, look in Looks.LIST do
		local mesh = if look.mesh and library then library:FindFirstChild(look.mesh, true) else nil
		if mesh and models:FindFirstChild(mesh.Name) == nil then
			mesh:Clone().Parent = models
		end
	end
	models.Parent = ReplicatedStorage
end

function LooksSystem.init()
	shareModels()
	local hooked: { [Player]: true } = {}
	PlayerDataSystem.PlayerReady:Connect(function(player: Player)
		local data = PlayerDataSystem.getData(player)
		if data then
			player:SetAttribute("JobsDone", data.stats.contractsCompleted)
		end
		-- PlayerReady comes again after a Studio reload.
		if not hooked[player] then
			hooked[player] = true
			local function dress()
				dressCharacter(player)
			end
			player.CharacterAdded:Connect(dress)
			player.CharacterAppearanceLoaded:Connect(dress)
		end
		refresh(player)
	end)
	PlayerDataSystem.DataChanged:Connect(function(player: Player, section: string)
		if section == "cosmetics" then
			refresh(player)
		elseif section == "stats" then
			local data = PlayerDataSystem.getData(player)
			player:SetAttribute("JobsDone", if data then data.stats.contractsCompleted else nil)
		end
	end)
	CompanySystem.LevelUp:Connect(function(player: Player, old: number, new: number)
		PlayerDataSystem.update(player, "cosmetics", function(data)
			Looks.putOnEarned(data.cosmetics.worn, old, new)
		end)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		hooked[player] = nil
	end)
end

return LooksSystem
