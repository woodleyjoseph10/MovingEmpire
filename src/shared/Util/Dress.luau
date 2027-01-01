--!strict
-- Puts looks (Shared.Config.Looks) on a truck, a person or a name plate. The server uses it for the real ones, the shop
-- for its try-on view. Everything can be taken off again: what the person wore before stays inside the character.
-- Hat and truck meshes come from ReplicatedStorage.LookModels (LooksSystem), so clients have them too.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(script.Parent.Parent.Config.Icons)
local Looks = require(script.Parent.Parent.Config.Looks)

-- Worn look id per slot.
export type Worn = { [string]: string }

-- The hats are modelled around a head of this height with its middle at the origin.
local HEAD_HEIGHT = 1.2
-- shortcut: one size for all hair, so a very big hairstyle still sticks out; hide the hair if players mind.
local HAIR_ROOM = 1.44
local OUTLINE = Color3.fromRGB(18, 22, 46)
-- What a uniform covers: clothes with their own shape and shoes (its pictures have shoes on them).
local COVERED: { [Enum.AccessoryType]: true } = {
	[Enum.AccessoryType.TShirt] = true,
	[Enum.AccessoryType.Shirt] = true,
	[Enum.AccessoryType.Pants] = true,
	[Enum.AccessoryType.Jacket] = true,
	[Enum.AccessoryType.Sweater] = true,
	[Enum.AccessoryType.Shorts] = true,
	[Enum.AccessoryType.LeftShoe] = true,
	[Enum.AccessoryType.RightShoe] = true,
	[Enum.AccessoryType.DressSkirt] = true,
}

local Dress = {}

local function setHidden(root: Instance, hidden: boolean)
	local parts = root:GetDescendants()
	table.insert(parts, root)
	for _, part in parts do
		if not part:IsA("BasePart") then
			continue
		end
		local own = part:GetAttribute("OwnTransparency")
		if hidden and own == nil then
			part:SetAttribute("OwnTransparency", part.Transparency)
			part.Transparency = 1
		elseif not hidden and type(own) == "number" then
			part:SetAttribute("OwnTransparency", nil)
			part.Transparency = own
		end
	end
end

-- Old accessories have no type, only the attachment they hang on.
local function isKind(item: Instance, kind: Enum.AccessoryType, attachment: string): boolean
	if not item:IsA("Accessory") then
		return false
	end
	local handle = item:FindFirstChild("Handle")
	return item.AccessoryType == kind
		or (
			item.AccessoryType == Enum.AccessoryType.Unknown
			and handle ~= nil
			and handle:FindFirstChild(attachment) ~= nil
		)
end

local function wearUniform(character: Model, look: Looks.Look?)
	local own = character:FindFirstChild("OwnClothes")
	if look and own == nil then
		local kept = Instance.new("Folder")
		kept.Name = "OwnClothes"
		kept.Parent = character
		own = kept
	end
	for _, item in character:GetChildren() do
		if item.Name == "Uniform" then
			item:Destroy()
		elseif look and (item:IsA("Clothing") or item:IsA("ShirtGraphic")) then
			item.Parent = own -- clothes only show directly in the character
		end
	end
	if look then
		local shirt = Instance.new("Shirt")
		shirt.Name = "Uniform"
		shirt.ShirtTemplate = look.shirt or ""
		shirt.Parent = character
		local pants = Instance.new("Pants")
		pants.Name = "Uniform"
		pants.PantsTemplate = look.pants or ""
		pants.Parent = character
	elseif own then
		for _, item in own:GetChildren() do
			item.Parent = character
		end
		own:Destroy()
	end
end

local function wearHat(character: Model, look: Looks.Look?): boolean
	local old = character:FindFirstChild("LookHat")
	if old then
		old:Destroy()
	end
	local head = character:FindFirstChild("Head")
	local models = ReplicatedStorage:FindFirstChild("LookModels")
	local source = if look and look.mesh and models then models:FindFirstChild(look.mesh) else nil
	if source == nil or not source:IsA("BasePart") or head == nil or not head:IsA("BasePart") then
		return false
	end
	local scale = head.Size.Y / HEAD_HEIGHT
	for _, item in character:GetChildren() do
		if isKind(item, Enum.AccessoryType.Hair, "HairAttachment") then
			scale *= HAIR_ROOM
			break
		end
	end
	local worn = source:Clone()
	worn.Name = "LookHat"
	worn.Anchored = false
	worn.Massless = true
	worn.CanCollide, worn.CanQuery, worn.CanTouch = false, false, false
	worn.Size *= scale
	-- Meshes come in turned round; the place in their pack is the place on the head.
	worn.CFrame = head.CFrame * CFrame.Angles(0, math.pi, 0) * CFrame.new(source.Position * scale)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = head
	weld.Part1 = worn
	weld.Parent = worn
	worn.Parent = character
	return true
end

-- Uniform and hat for a player's character or a crew member. Can be called again at any time.
function Dress.wear(character: Model, worn: Worn)
	local uniform = Looks.get(worn.Uniform)
	wearUniform(character, uniform)
	local hatOn = wearHat(character, Looks.get(worn.Hat))
	for _, item in character:GetChildren() do
		if item:IsA("Accessory") then
			if COVERED[item.AccessoryType] then
				setHidden(item, uniform ~= nil)
			elseif isKind(item, Enum.AccessoryType.Hat, "HatAttachment") then
				setHidden(item, hatOn)
			end
		elseif item.Name == "Cap" or item.Name == "CapBrim" then
			setHidden(item, hatOn)
		end
	end
end

-- One plain, slightly mirroring colour instead of a mesh's own colours.
function Dress.plain(part: BasePart, color: Color3)
	part:ClearAllChildren()
	if part:IsA("MeshPart") then
		part.TextureID = ""
	end
	part.Color, part.Material, part.Reflectance = color, Enum.Material.SmoothPlastic, 0.08
end

-- A fresh copy of the dolly or hand truck in the chosen look.
function Dress.tool(part: BasePart, id: string?)
	local look = Looks.get(id)
	if look and look.slot == "Tools" then
		Dress.plain(part, look.color)
	end
end

-- Paints every truck body below `root`; nil gives it back its own colours.
function Dress.paint(root: Instance, id: string?)
	local look = Looks.get(id)
	for _, body in root:GetDescendants() do
		if body.Name ~= "Body" or not body:IsA("MeshPart") then
			continue
		end
		local own = body:GetAttribute("OwnSheet")
		if type(own) ~= "string" then
			own = body.TextureID
			body:SetAttribute("OwnSheet", own)
		end
		body.TextureID = if look and look.sheet and look.sheet ~= "" then look.sheet else own :: string
		body.Reflectance = if look and look.shine then look.shine else 0
	end
end

local function words(parent: Instance, text: string, size: number, color: Color3, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.LayoutOrder = order
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, size + 6)
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.TextSize = size
	label.TextColor3 = color
	label.Text = text
	label.Parent = parent
	return label
end

local function outline(target: Instance, mode: Enum.ApplyStrokeMode)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = mode
	stroke.Color = OUTLINE
	stroke.Thickness = 2
	stroke.Parent = target
end

-- The player's name on the chosen plate with the title below it, in the middle of `parent`. Nil when neither is worn.
function Dress.plate(parent: Instance, name: string, worn: Worn): Frame?
	local plate, title = Looks.get(worn.Plate), Looks.get(worn.Title)
	if plate == nil and title == nil then
		return nil
	end
	local frame = Instance.new("Frame")
	frame.Name = "Plate"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.fromScale(0.5, 1)
	frame.AutomaticSize = Enum.AutomaticSize.XY
	frame.BackgroundTransparency = 1
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 2)
	list.Parent = frame
	local label = words(frame, name, 20, if plate and plate.ink then plate.ink else Color3.new(1, 1, 1), 1)
	label.AutoLocalize = false -- a name
	if plate then
		label.BackgroundTransparency = 0
		label.BackgroundColor3 = plate.color
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft, padding.PaddingRight = UDim.new(0, if plate.logo then 36 else 12), UDim.new(0, 12)
		padding.Parent = label
		if plate.logo then
			local badge = Instance.new("ImageLabel")
			badge.Name = "Badge"
			badge.AnchorPoint, badge.Position = Vector2.new(1, 0.5), UDim2.new(0, -5, 0.5, 0)
			badge.Size = UDim2.fromOffset(26, 26)
			badge.BackgroundTransparency = 1
			badge.Image = Icons.LIST[plate.logo].image
			badge.Parent = label
		end
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = label
		outline(label, Enum.ApplyStrokeMode.Border)
	else
		outline(label, Enum.ApplyStrokeMode.Contextual)
	end
	if title then
		outline(words(frame, title.displayName, 16, title.color, 2), Enum.ApplyStrokeMode.Contextual)
	end
	frame.Parent = parent
	return frame
end

return Dress
