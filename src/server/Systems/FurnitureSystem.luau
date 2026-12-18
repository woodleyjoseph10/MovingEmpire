--!strict
-- Owns every spawned furniture item: the server-side registry (the truth; model attributes
-- are display copies for clients), carrying via server-created welds, and resting/attaching
-- items. It knows nothing about contracts, trucks or delivery; those systems call it.
--
-- Physics policy:
--   resting (AtProperty/Dropped/Delivered): anchored, collidable
--   Carried: welded to the carrier's root part, non-collidable, massless
--   Loaded: welded to the truck chassis, collidable, massless

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local Seating = require(ReplicatedStorage.Shared.Logic.Seating)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

export type ItemState = "AtProperty" | "Carried" | "Dropped" | "Loaded" | "Delivered"

export type Item = {
	id: string,
	definition: Furniture.FurnitureDefinition,
	contractId: string,
	ownerUserId: number,
	model: Model,
	root: BasePart,
	state: ItemState,
	holder: Player?,
	-- Where the item last rested on the ground, and in which state; used to put it back if
	-- its carrier dies or leaves.
	restCFrame: CFrame,
	restState: ItemState,
	-- Moved from its starting spot at least once.
	moved: boolean,
	-- Taken off its truck while the truck was at the destination (required for delivery).
	unloadedAtDestination: boolean,
	weld: WeldConstraint?,
	carryConnection: RBXScriptConnection?,
}

local items: { [string]: Item } = {}
local carrying: { [Player]: Item } = {}
local itemsFolder: Folder? = nil

local FurnitureSystem = {
	-- (item) after any state change.
	ItemChanged = Signal.new() :: Signal.Signal<Item>,
}

local function getItemsFolder(): Folder
	local folder = itemsFolder
	if folder == nil or folder.Parent == nil then
		local newFolder = Instance.new("Folder")
		newFolder.Name = "Furniture"
		newFolder.Parent = Workspace
		itemsFolder = newFolder
		return newFolder
	end
	return folder
end

local function setPhysics(item: Item, anchored: boolean, canCollide: boolean, massless: boolean)
	for _, part in item.model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = anchored
			part.CanCollide = canCollide
			part.Massless = massless
		end
	end
end

local function setState(item: Item, state: ItemState)
	item.state = state
	item.model:SetAttribute("ItemState", state)
	FurnitureSystem.ItemChanged:Fire(item)
end

local function removeWeld(item: Item)
	local weld = item.weld
	if weld then
		weld:Destroy()
		item.weld = nil
	end
end

local function rootPartOf(player: Player): BasePart?
	local character = player.Character
	if character == nil then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

function FurnitureSystem.get(id: string): Item?
	return items[id]
end

function FurnitureSystem.getCarried(player: Player): Item?
	return carrying[player]
end

-- Every spawned item (read-only use: Studio test probe).
function FurnitureSystem.listAll(): { Item }
	local result: { Item } = {}
	for _, item in items do
		table.insert(result, item)
	end
	return result
end

function FurnitureSystem.forContract(contractId: string): { Item }
	local result: { Item } = {}
	for _, item in items do
		if item.contractId == contractId then
			table.insert(result, item)
		end
	end
	return result
end

-- Welds the definition's mesh over the root and hides the root; without the mesh the template shows.
local function attachMesh(model: Model, root: BasePart, meshName: string?)
	local library = ServerStorage:FindFirstChild("AssetLibrary")
	local equipment = library and library:FindFirstChild("Equipment")
	local source = if meshName and equipment then equipment:FindFirstChild(meshName) else nil
	if source == nil or not source:IsA("BasePart") then
		return
	end
	local mesh = source:Clone()
	mesh.Name = "Mesh"
	mesh.Size = root.Size
	mesh.CFrame = root.CFrame
	mesh.Anchored = root.Anchored
	mesh.Massless = true
	mesh.CanCollide = false
	mesh.CanQuery = false
	mesh.CanTouch = false
	mesh.Parent = model
	root.Transparency = 1
end

-- Spawns an item resting at `cframe` (the centre of the template's "Root" part). Returns nil if the definition or
-- template is missing.
function FurnitureSystem.spawn(furnitureId: string, cframe: CFrame, contractId: string, ownerUserId: number): Item?
	local definition = Furniture.get(furnitureId)
	if definition == nil then
		warn(`[FurnitureSystem] unknown furniture '{furnitureId}'`)
		return nil
	end
	local templates = ServerStorage:FindFirstChild("Templates")
	local template = templates and templates:FindFirstChild(definition.template)
	if template == nil or not template:IsA("Model") then
		warn(`[FurnitureSystem] missing template ServerStorage.Templates.{definition.template}`)
		return nil
	end

	local model = template:Clone()
	local named = model:FindFirstChild("Root")
	local root = model.PrimaryPart or (if named and named:IsA("BasePart") then named else nil)
	if root == nil then
		model:Destroy()
		warn(`[FurnitureSystem] template {definition.template} has no parts`)
		return nil
	end
	model.PrimaryPart = root
	attachMesh(model, root, definition.mesh)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = part
		end
	end

	local id = HttpService:GenerateGUID(false)
	model.Name = definition.id
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("ItemId", id)
	model:SetAttribute("OwnerUserId", ownerUserId)
	model:SetAttribute("ContractId", contractId)
	model:SetAttribute("DisplayName", definition.displayName)

	local item: Item = {
		id = id,
		definition = definition,
		contractId = contractId,
		ownerUserId = ownerUserId,
		model = model,
		root = root,
		state = "AtProperty",
		holder = nil,
		restCFrame = cframe,
		restState = "AtProperty",
		moved = false,
		unloadedAtDestination = false,
		weld = nil,
		carryConnection = nil,
	}
	setPhysics(item, true, true, false)
	model:PivotTo(cframe)
	model.Parent = getItemsFolder()
	items[id] = item
	setState(item, "AtProperty")
	return item
end

-- Rests the item, anchored, at `cframe` in the given state.
function FurnitureSystem.restAt(item: Item, cframe: CFrame, state: ItemState)
	removeWeld(item)
	setPhysics(item, true, true, false)
	item.model:PivotTo(cframe)
	item.restCFrame = cframe
	item.restState = state
	setState(item, state)
end

-- Welds the item to `part` at `cframe` (world space), e.g. a truck cargo slot.
function FurnitureSystem.attachTo(item: Item, part: BasePart, cframe: CFrame, state: ItemState)
	removeWeld(item)
	setPhysics(item, true, true, true)
	item.model:PivotTo(cframe)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part
	weld.Part1 = item.root
	weld.Parent = item.root
	item.weld = weld
	setPhysics(item, false, true, true)
	setState(item, state)
end

local function returnToRest(item: Item)
	FurnitureSystem.restAt(item, item.restCFrame, item.restState)
end

-- Ends carrying without placing the item; the caller must restAt/attachTo it right after.
function FurnitureSystem.endCarry(player: Player): Item?
	local item = carrying[player]
	if item == nil then
		return nil
	end
	carrying[player] = nil
	player:SetAttribute("CarryingItemId", nil)
	item.holder = nil
	if item.carryConnection then
		item.carryConnection:Disconnect()
		item.carryConnection = nil
	end
	removeWeld(item)
	return item
end

-- Attaches the item to the player's character. Callers validate ownership and distance;
-- this only checks that carrying is physically possible.
function FurnitureSystem.beginCarry(player: Player, item: Item): (boolean, string?)
	if carrying[player] then
		return false, "already carrying something"
	end
	if item.holder ~= nil then
		return false, "someone else is carrying that"
	end
	local root = rootPartOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root == nil or humanoid == nil or humanoid.Health <= 0 then
		return false, "no character"
	end
	if Seating.isSeated(humanoid) then
		return false, "cannot carry while seated"
	end

	removeWeld(item)
	setPhysics(item, true, false, true)
	item.model:PivotTo(root.CFrame * item.definition.carryOffset)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = item.root
	weld.Parent = item.root
	item.weld = weld
	setPhysics(item, false, false, true)

	item.holder = player
	item.moved = true
	carrying[player] = item
	player:SetAttribute("CarryingItemId", item.id)
	-- If the carrier dies, put the item back where it last rested.
	item.carryConnection = humanoid.Died:Once(function()
		if carrying[player] == item then
			FurnitureSystem.endCarry(player)
			returnToRest(item)
		end
	end)
	setState(item, "Carried")
	return true, nil
end

function FurnitureSystem.destroy(item: Item)
	local holder = item.holder
	if holder and carrying[holder] == item then
		FurnitureSystem.endCarry(holder)
	end
	items[item.id] = nil
	item.model:Destroy()
end

function FurnitureSystem.destroyContract(contractId: string)
	for _, item in FurnitureSystem.forContract(contractId) do
		FurnitureSystem.destroy(item)
	end
end

function FurnitureSystem.init()
	getItemsFolder()
	-- Carrying ends with the character, not just on death (reset, leaving).
	Players.PlayerRemoving:Connect(function(player: Player)
		local item = carrying[player]
		if item then
			FurnitureSystem.endCarry(player)
			if items[item.id] then
				returnToRest(item)
			end
		end
	end)
end

function FurnitureSystem.start()
	for _, player in Players:GetPlayers() do
		player.CharacterRemoving:Connect(function()
			local item = carrying[player]
			if item then
				FurnitureSystem.endCarry(player)
				returnToRest(item)
			end
		end)
	end
	Players.PlayerAdded:Connect(function(player: Player)
		player.CharacterRemoving:Connect(function()
			local item = carrying[player]
			if item then
				FurnitureSystem.endCarry(player)
				returnToRest(item)
			end
		end)
	end)
end

return FurnitureSystem
