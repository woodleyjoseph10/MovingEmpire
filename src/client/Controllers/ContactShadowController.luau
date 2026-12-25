--!strict
-- Soft dark patches where furniture and boxes touch the floor, so nothing seems to float: under the job's items at
-- rest (Workspace.Furniture) and the furniture inside the homes. Made on each client, only near its camera.

local Workspace = game:GetService("Workspace")

type Shadow = {
	-- Where the piece stood when its floor was last looked up.
	at: CFrame,
	-- nil: it stands on another piece.
	part: Part?,
}

-- shortcut: a picture that comes with the Roblox app, so nothing to upload; if Roblox drops it the shadows vanish,
-- then upload one of our own.
local TEXTURE = "rbxasset://textures/ui/LuaApp/graphic/Auth/CharacterShadow.png"
-- The picture is a round spot that fades out well inside its edge, so it is wider than the piece.
local SPREAD, MARGIN = 1.35, 1.2
local OPACITY = 1
local RANGE = 60
-- A home this near may have pieces within RANGE.
local HOME_RANGE = 120
local INTERVAL = 0.1
-- Flat or hanging pieces; the merged floors and walls are too big to be furniture.
local WITHOUT = { ME_Rug = true, ME_CeilingLight = true, ME_KitchenUpperCabinet = true }
local MAX_SIZE = 12

local shadows: { [BasePart]: Shadow } = {}

local ContactShadowController = {}

-- Whether a piece of home furniture can have a shadow; PropertySystem hides a piece while a job's item replaces it.
function ContactShadowController.decorHasShadow(part: BasePart): boolean
	return part.Transparency < 1 and not WITHOUT[part.Name] and math.max(part.Size.X, part.Size.Z) < MAX_SIZE
end

-- Whether a job item in this state stands on something that stays put.
function ContactShadowController.itemHasShadow(state: unknown): boolean
	return state == "AtProperty" or state == "Dropped" or state == "Delivered"
end

local function shadowPart(folder: Folder): Part
	local part = Instance.new("Part")
	part.Name = "ContactShadow"
	part.Anchored = true
	part.Transparency = 1
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Texture = TEXTURE
	decal.Transparency = 1 - OPACITY
	decal.Parent = part
	part.Parent = folder
	return part
end

local function place(folder: Folder, items: Instance?, piece: BasePart, shadow: Shadow?)
	local at, size = piece.CFrame, piece.Size
	local params = RaycastParams.new()
	params.FilterDescendantsInstances =
		{ if items and piece:IsDescendantOf(items) then piece.Parent :: Instance else piece }
	local hit = Workspace:Raycast(at.Position, Vector3.new(0, -size.Y / 2 - 0.5, 0), params)
	if hit == nil then
		return -- the floor has not streamed in yet: look again next time
	end
	local old = shadow and shadow.part
	if items and hit.Instance:IsDescendantOf(items) then
		if old then
			old:Destroy()
		end
		shadows[piece] = { at = at, part = nil }
		return
	end
	local part = old or shadowPart(folder)
	part.Size = Vector3.new(size.X * SPREAD + MARGIN, 0.05, size.Z * SPREAD + MARGIN)
	local top = math.max(hit.Position.Y, at.Position.Y - size.Y / 2) + 0.03
	part.CFrame = CFrame.new(at.X, top - 0.025, at.Z) * at.Rotation
	shadows[piece] = { at = at, part = part }
end

local function refresh(folder: Folder)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local eye = camera.CFrame.Position
	local items = Workspace:FindFirstChild("Furniture")
	local seen: { [BasePart]: boolean } = {}
	local function visit(piece: BasePart)
		if (piece.Position - eye).Magnitude > RANGE then
			return
		end
		seen[piece] = true
		local shadow = shadows[piece]
		if shadow == nil or shadow.at ~= piece.CFrame then
			place(folder, items, piece, shadow)
		end
	end

	if items then
		for _, item in items:GetChildren() do
			local root = item:FindFirstChild("Root")
			if
				root
				and root:IsA("BasePart")
				and ContactShadowController.itemHasShadow(item:GetAttribute("ItemState"))
			then
				visit(root)
			end
		end
	end
	local district = Workspace:FindFirstChild("District")
	local properties = district and district:FindFirstChild("Properties")
	for _, home in if properties then properties:GetChildren() else {} do
		local interior = home:FindFirstChild("Interior")
		if interior and home:IsA("Model") and (home:GetPivot().Position - eye).Magnitude < HOME_RANGE then
			for _, piece in interior:GetChildren() do
				if piece:IsA("MeshPart") and ContactShadowController.decorHasShadow(piece) then
					visit(piece)
				end
			end
		end
	end

	for piece, shadow in shadows do
		if not seen[piece] then
			if shadow.part then
				shadow.part:Destroy()
			end
			shadows[piece] = nil
		end
	end
end

function ContactShadowController.start()
	local folder = Instance.new("Folder")
	folder.Name = "ContactShadows"
	folder.Parent = Workspace
	while true do
		refresh(folder)
		task.wait(INTERVAL)
	end
end

return ContactShadowController
