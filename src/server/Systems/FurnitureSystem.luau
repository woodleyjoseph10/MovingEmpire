--!strict
-- Owns every spawned furniture item: the server-side registry (the truth; model attributes
-- are display copies for clients), carrying via server-created welds, and resting/attaching
-- items. It knows nothing about contracts, trucks or delivery; those systems call it.
--
-- Physics policy:
--   resting (AtProperty/Dropped/Delivered): anchored, collidable (Delivered: not collidable)
--   Carried: welded to the carrier's root part, non-collidable, massless (a dolly or hand truck
--            prop is welded under/behind it when the company's tool is used)
--   Loaded: welded to the truck chassis, collidable, massless

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Dress = require(ReplicatedStorage.Shared.Util.Dress)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local Handling = require(ReplicatedStorage.Shared.Logic.Handling)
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
	-- Carried by a crew member (CrewSystem) instead of a player.
	crew: boolean,
	-- Wrapped by a Packer: falling off the truck costs less of the rating.
	wrapped: boolean,
	-- Fell off the truck and is not on it again yet.
	fell: boolean,
	-- Where the item last rested on the ground, and in which state; used to put it back if
	-- its carrier dies or leaves.
	restCFrame: CFrame,
	restState: ItemState,
	-- Moved from its starting spot at least once.
	moved: boolean,
	-- Taken off its truck while the truck was at the destination (required for delivery).
	unloadedAtDestination: boolean,
	weld: (WeldConstraint | Weld)?,
	carryConnection: RBXScriptConnection?,
	-- Dolly / hand truck model shown while the item is rolled.
	toolProp: BasePart?,
}

-- AssetLibrary groups searched for item meshes, in order.
local MESH_GROUPS = { "Furniture", "Equipment", "BuildingParts" }
local TOOL_MESHES: { [string]: string } = { Dolly = "ME_FurnitureDolly", HandTruck = "ME_HandTruck" }

-- Stickers handed out so far, so the boxes of one job differ.
local labelCount = 0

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
	local prop = item.toolProp
	if prop then
		prop:Destroy()
		item.toolProp = nil
	end
end

local function findMesh(name: string): BasePart?
	local library = ServerStorage:FindFirstChild("AssetLibrary")
	if library == nil then
		return nil
	end
	for _, groupName in MESH_GROUPS do
		local group = library:FindFirstChild(groupName)
		local source = group and group:FindFirstChild(name)
		if source and source:IsA("BasePart") then
			return source
		end
	end
	return nil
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

-- True when a and b have their long horizontal side on different axes (one is long on X, the
-- other on Z), so one must be turned 90 degrees to line up with the other.
function FurnitureSystem.isTurned(a: Vector3, b: Vector3): boolean
	if math.abs(a.X - a.Z) < 0.1 or math.abs(b.X - b.Z) < 0.1 then
		return false
	end
	return (a.X > a.Z) ~= (b.X > b.Z)
end

-- Welds the definition's mesh over the root and hides the template's parts; without the mesh the template shows.
local function attachMesh(model: Model, root: BasePart, meshName: string?)
	local source = if meshName then findMesh(meshName) else nil
	if source == nil then
		return
	end
	local mesh = source:Clone()
	mesh.Name = "Mesh"
	local size = root.Size
	if FurnitureSystem.isTurned(source.Size, size) then
		-- The mesh's long side runs the other way: turn it a quarter so it fills the item.
		mesh.Size = Vector3.new(size.Z, size.Y, size.X)
		mesh.CFrame = root.CFrame * CFrame.Angles(0, math.pi / 2, 0)
	else
		mesh.Size = size
		mesh.CFrame = root.CFrame
	end
	mesh.Anchored = root.Anchored
	mesh.Massless = true
	mesh.CanCollide = false
	mesh.CanQuery = false
	mesh.CanTouch = false
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Transparency = 1
		end
	end
	mesh.Parent = model
end

-- The next of the box's stickers, on every side: boxes stand close together. Between the tape and the shipping label.
local function stickLabel(root: BasePart, labels: { Furniture.Label })
	labelCount += 1
	local label = labels[labelCount % #labels + 1]
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Label"
		gui.Face, gui.SizingMode, gui.PixelsPerStud = face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 60
		gui.LightInfluence = 1
		gui.MaxDistance = 80
		local sticker = Instance.new("TextLabel")
		sticker.AnchorPoint, sticker.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.48)
		sticker.Size = UDim2.fromScale(0.86, 0.24)
		sticker.BackgroundColor3, sticker.BorderSizePixel = label.color, 0
		sticker.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
		sticker.Text, sticker.TextScaled, sticker.TextColor3 = label.text, true, Color3.new(1, 1, 1)
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft, padding.PaddingRight = UDim.new(0.06, 0), UDim.new(0.06, 0)
		padding.PaddingTop, padding.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
		padding.Parent = sticker
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Color, edge.Thickness = Color3.new(1, 1, 1), 3
		edge.Parent = sticker
		sticker.Parent = gui
		gui.Parent = root
	end
end

-- Spawns an item resting at `cframe` (the centre of the template's "Root" part). Returns nil if the definition or
-- template is missing.
function FurnitureSystem.spawn(furnitureId: string, cframe: CFrame, contractId: string, ownerUserId: number): Item?
	local definition = Furniture.get(furnitureId)
	if definition == nil then
		warn(`[FurnitureSystem] unknown furniture '{furnitureId}'`)
		return nil
	end
	local model: Model
	local templateName = definition.template
	if templateName then
		local templates = ServerStorage:FindFirstChild("Templates")
		local template = templates and templates:FindFirstChild(templateName)
		if template == nil or not template:IsA("Model") then
			warn(`[FurnitureSystem] missing template ServerStorage.Templates.{templateName}`)
			return nil
		end
		model = template:Clone()
	else
		model = Instance.new("Model")
		local block = Instance.new("Part")
		block.Name = "Root"
		block.Size = definition.dimensions
		block.Color = definition.color or Color3.fromRGB(170, 140, 110)
		block.Material = Enum.Material.SmoothPlastic
		block.TopSurface = Enum.SurfaceType.Smooth
		block.BottomSurface = Enum.SurfaceType.Smooth
		block.Parent = model
		model.PrimaryPart = block
	end
	local named = model:FindFirstChild("Root")
	local root = model.PrimaryPart or (if named and named:IsA("BasePart") then named else nil)
	if root == nil then
		model:Destroy()
		warn(`[FurnitureSystem] template {definition.template} has no parts`)
		return nil
	end
	model.PrimaryPart = root
	attachMesh(model, root, definition.mesh)
	if definition.labels then
		stickLabel(root, definition.labels)
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			-- The crew walk up to items as if they were not there.
			local modifier = Instance.new("PathfindingModifier")
			modifier.PassThrough = true
			modifier.Parent = part
		end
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
	model:SetAttribute("FurnitureId", definition.id)
	model:SetAttribute("Size", definition.size)

	local item: Item = {
		id = id,
		definition = definition,
		contractId = contractId,
		ownerUserId = ownerUserId,
		model = model,
		root = root,
		state = "AtProperty",
		holder = nil,
		crew = false,
		wrapped = false,
		fell = false,
		restCFrame = cframe,
		restState = "AtProperty",
		moved = false,
		unloadedAtDestination = false,
		weld = nil,
		carryConnection = nil,
		toolProp = nil,
	}
	setPhysics(item, true, true, false)
	model:PivotTo(cframe)
	model.Parent = getItemsFolder()
	items[id] = item
	setState(item, "AtProperty")
	return item
end

-- Rests the item, anchored, at `cframe` in the given state. One that fell off a
-- truck is not solid: it must not stop the traffic or the truck that comes back for it.
function FurnitureSystem.restAt(item: Item, cframe: CFrame, state: ItemState)
	removeWeld(item)
	item.crew = false
	-- A delivered piece cannot be picked up again: solid in a doorway, it would lock its player in the room.
	setPhysics(item, true, state ~= "Delivered" and not item.fell, false)
	item.model:PivotTo(cframe)
	item.restCFrame = cframe
	item.restState = state
	setState(item, state)
end

-- Welds the item to `part` at `cframe` (world space), e.g. a place on a truck's cargo floor.
function FurnitureSystem.attachTo(item: Item, part: BasePart, cframe: CFrame, state: ItemState)
	removeWeld(item)
	item.crew = false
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

-- Back to where it last rested on the ground.
function FurnitureSystem.returnToRest(item: Item)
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
	player:SetAttribute("CarryTool", nil)
	item.holder = nil
	if item.carryConnection then
		item.carryConnection:Disconnect()
		item.carryConnection = nil
	end
	removeWeld(item)
	return item
end

-- Welds the tool's mesh under (dolly) or behind (hand truck) the carried item.
local function addToolProp(item: Item, tool: string, carrier: BasePart, toolLook: string?)
	local meshName = TOOL_MESHES[tool]
	local source = if meshName then findMesh(meshName) else nil
	if source == nil then
		return
	end
	local prop = source:Clone()
	prop.Name = "CarryTool"
	Dress.tool(prop, toolLook)
	prop.Anchored = false
	prop.CanCollide = false
	prop.CanQuery = false
	prop.CanTouch = false
	prop.Massless = true
	local rootCFrame = item.root.CFrame
	local size = item.definition.dimensions
	if tool == "Dolly" then
		prop.Size = Vector3.new(math.max(size.X * 0.8, 1.5), source.Size.Y, math.max(size.Z * 0.6, 1.2))
		prop.CFrame = rootCFrame * CFrame.new(0, -size.Y / 2 - source.Size.Y / 2, 0)
	else
		-- Upright frame between the carrier and the item, tilted back toward the carrier.
		local look = carrier.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z).Unit
		local base = rootCFrame.Position - flat * (math.min(size.X, size.Z) / 2 + 0.6)
		prop.Size = Vector3.new(source.Size.X, math.max(size.Y * 0.9, source.Size.Y), source.Size.Z)
		local position = Vector3.new(base.X, rootCFrame.Position.Y, base.Z)
		prop.CFrame = CFrame.lookAt(position, position + flat) * CFrame.Angles(math.rad(-12), math.pi, 0)
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = item.root
	weld.Part1 = prop
	weld.Parent = prop
	prop.Parent = item.model
	item.toolProp = prop
end

-- Hangs the item in front of a person as `hold` says.
local function hang(item: Item, root: BasePart, hold: Handling.Hold, toolLook: string?)
	removeWeld(item)
	setPhysics(item, true, false, true)
	item.model:PivotTo(root.CFrame * hold.offset)
	-- Not a WeldConstraint: each client sways the item through C0 (MotionController).
	local weld = Instance.new("Weld")
	weld.Name = "CarryWeld"
	weld.C0 = hold.offset
	weld.Part0 = root
	weld.Part1 = item.root
	weld.Parent = item.root
	item.weld = weld
	if hold.tool then
		addToolProp(item, hold.tool, root, toolLook)
	end
	setPhysics(item, false, false, true)
	item.moved = true
end

-- Gives the item to a crew member, by their root part. Ends with restAt or attachTo.
function FurnitureSystem.crewCarry(item: Item, root: BasePart, hold: Handling.Hold, toolLook: string?)
	hang(item, root, hold, toolLook)
	item.crew = true
	setState(item, "Carried")
end

-- Puts see-through film round the item.
function FurnitureSystem.wrap(item: Item)
	if item.wrapped then
		return
	end
	item.wrapped = true
	local film = Instance.new("Part")
	film.Name = "Wrap"
	film.Size = item.root.Size + Vector3.one * 0.14
	film.CFrame = item.root.CFrame
	film.Color, film.Material = Color3.fromRGB(196, 226, 240), Enum.Material.SmoothPlastic
	film.Transparency, film.Reflectance = 0.62, 0.15
	film.CanCollide, film.CanQuery, film.CanTouch, film.CastShadow = false, false, false, false
	film.Anchored, film.Massless = item.root.Anchored, true
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = item.root, film
	weld.Parent = film
	local modifier = Instance.new("PathfindingModifier")
	modifier.PassThrough = true
	modifier.Parent = film
	film.Parent = item.model
end

-- Attaches the item to the player's character, held as `hold` says (Shared.Logic.Handling).
-- Callers validate ownership and distance; this only checks that carrying is physically possible.
function FurnitureSystem.beginCarry(player: Player, item: Item, hold: Handling.Hold): (boolean, string?)
	if carrying[player] then
		return false, "already carrying something"
	end
	if item.holder ~= nil or item.crew then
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

	hang(item, root, hold, player:GetAttribute("ToolLook") :: string?)
	player:SetAttribute("CarryTool", hold.tool)

	item.holder = player
	carrying[player] = item
	player:SetAttribute("CarryingItemId", item.id)
	-- If the carrier dies, put the item back where it last rested.
	item.carryConnection = humanoid.Died:Once(function()
		if carrying[player] == item then
			FurnitureSystem.endCarry(player)
			FurnitureSystem.returnToRest(item)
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
				FurnitureSystem.returnToRest(item)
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
				FurnitureSystem.returnToRest(item)
			end
		end)
	end
	Players.PlayerAdded:Connect(function(player: Player)
		player.CharacterRemoving:Connect(function()
			local item = carrying[player]
			if item then
				FurnitureSystem.endCarry(player)
				FurnitureSystem.returnToRest(item)
			end
		end)
	end)
end

return FurnitureSystem
