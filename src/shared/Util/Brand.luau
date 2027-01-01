--!strict
-- Puts the company looks (Shared.Config.Looks: logo, sign, gate) and the truck extras on a lot's sign, over its gate and
-- on trucks. The server
-- uses it for the real ones, the shop for its try-on view.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Dress = require(script.Parent.Dress)
local Icons = require(script.Parent.Parent.Config.Icons)
local Looks = require(script.Parent.Parent.Config.Looks)
local Vehicles = require(script.Parent.Parent.Config.Vehicles)

type Worn = Dress.Worn

local OUTLINE = Color3.fromRGB(18, 22, 46)
local WHITE = Color3.new(1, 1, 1)
local STANDARD = Color3.fromRGB(52, 92, 168)
local GOLD = Color3.fromRGB(255, 176, 0)
local ROOF_LIGHTS = 5
-- The gate, measured from the middle of its sign (buildCompanyLot in tools/city/BuildCityRoads.luau).
local SIGN = Vector3.new(40, 5, 0.8)
local BEAM_TOP, POST_X, POST_FOOT = 2.3, 31.5, -17
local BULB, BULB_GAP = 1, 2.5

local Brand = {
	SIGN = SIGN,
}

local function signLook(worn: Worn): (Color3, Color3)
	local look = Looks.get(worn.Sign)
	return if look then look.color else STANDARD, if look and look.ink then look.ink else WHITE
end

local function picture(parent: Instance, look: Looks.Look): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = "Logo"
	image.BackgroundTransparency = 1
	image.ScaleType = Enum.ScaleType.Fit
	image.Image = Icons.LIST[look.logo or ""].image
	image.Parent = parent
	return image
end

-- The sign of the company, filling `parent`: its name between two logos.
function Brand.sign(parent: Instance, name: string, worn: Worn): Frame
	local color, ink = signLook(worn)
	local logo = Looks.get(worn.Logo)
	local board = Instance.new("Frame")
	board.Name = "Board"
	board.Size = UDim2.fromScale(1, 1)
	board.BackgroundColor3 = color
	board.BorderSizePixel = 0
	local side = if logo then 0.13 else 0.03
	local label = Instance.new("TextLabel")
	label.Name = "CompanyName"
	label.AutoLocalize = false
	label.Position = UDim2.fromScale(side, 0.1)
	label.Size = UDim2.fromScale(1 - side * 2, 0.8)
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.TextScaled = true
	label.TextColor3 = ink
	label.Text = name
	label.Parent = board
	if ink == WHITE then
		local stroke = Instance.new("UIStroke")
		stroke.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
		stroke.Color = OUTLINE
		stroke.Thickness = 0.05
		stroke.Parent = label
	end
	for _, x in if logo then { 0.065, 0.935 } else {} do
		local image = picture(board, logo :: Looks.Look)
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(x, 0.5)
		image.Size = UDim2.fromScale(0.12, 0.9)
	end
	board.Parent = parent
	return board
end

-- The logo as it is on the side of a truck, filling `parent`. Nil without a logo: trucks have the moving box on them.
function Brand.panel(parent: Instance, worn: Worn): Frame?
	local logo = Looks.get(worn.Logo)
	if logo == nil then
		return nil
	end
	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = WHITE
	frame.BorderSizePixel = 0
	local field = Instance.new("Frame")
	field.AnchorPoint, field.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	field.Size = UDim2.fromScale(0.88, 0.88)
	field.BackgroundColor3 = signLook(worn)
	field.BorderSizePixel = 0
	field.Parent = frame
	local image = picture(field, logo)
	image.AnchorPoint, image.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(0.92, 0.92)
	frame.Parent = parent
	return frame
end

-- A part that rides on a truck body and gets in nobody's way.
local function fix(body: BasePart, name: string, size: Vector3, at: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Massless = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Size, part.CFrame = size, body.CFrame * CFrame.new(at)
	part.Anchored = body.Anchored
	if not body.Anchored then
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = body, part
		weld.Parent = part
	end
	part.Parent = body
	return part
end

-- Light below the truck, or a row of lamps on the front edge of its roof.
local function addExtra(body: BasePart, look: Looks.Look, wide: number, roof: number)
	if look.glow then
		local size = Vector3.new(body.Size.X * wide + 0.8, 0.1, body.Size.Z + 0.8)
		local glow = fix(body, "TruckExtra", size, Vector3.new(0, 0.3 - body.Size.Y / 2, 0))
		glow.Material, glow.Color, glow.Transparency = Enum.Material.Neon, look.glow, 0.45
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = look.glow, 16, 1.5
		light.Parent = glow
	end
	for index = 1, if look.bulbs then ROOF_LIGHTS else 0 do
		local bulbs = look.bulbs :: { Color3 }
		local x = (index - (ROOF_LIGHTS + 1) / 2) * body.Size.X * wide / ROOF_LIGHTS
		local at = Vector3.new(x, body.Size.Y / 2 + 0.12, body.Size.Z * roof)
		local lamp = fix(body, "TruckExtra", Vector3.new(0.8, 0.4, 0.5), at)
		lamp.Material, lamp.Color = Enum.Material.Neon, bulbs[(index - 1) % #bulbs + 1]
	end
end

-- The logo on both sides of every truck body below `root` (VehicleSystem marks those with their Vehicle), and the extra.
function Brand.trucks(root: Instance, worn: Worn)
	local extra = Looks.get(worn.Extra)
	for _, body in root:GetDescendants() do
		local definition = if body:IsA("BasePart") then Vehicles.get(body:GetAttribute("Vehicle") :: any) else nil
		if definition == nil or not body:IsA("BasePart") then
			continue
		end
		for _, old in body:GetChildren() do
			if old.Name == "LogoPanel" or old.Name == "TruckExtra" then
				old:Destroy()
			end
		end
		local spot = definition.logo
		if spot and extra then
			addExtra(body, extra, spot.wide, spot.roof)
		end
		if spot == nil or Looks.get(worn.Logo) == nil then
			continue
		end
		-- One see-through part across the truck: its two ends are the panels.
		local part = fix(
			body,
			"LogoPanel",
			body.Size * Vector3.new(spot.wide, spot.high, spot.long) + Vector3.new(0.04, 0, 0),
			body.Size * Vector3.new(0, spot.up, spot.along)
		)
		part.Transparency = 1
		for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
			local gui = Instance.new("SurfaceGui")
			gui.Face, gui.SizingMode, gui.PixelsPerStud = face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40
			gui.LightInfluence = 0.8
			gui.MaxDistance = 160
			Brand.panel(gui, worn)
			gui.Parent = part
		end
	end
end

local function still(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.Size, part.CFrame, part.Color = size, at, color
	part.Parent = parent
	return part
end

local function addFigure(parent: Instance, gate: CFrame, look: Looks.Look)
	local models = ReplicatedStorage:FindFirstChild("LookModels")
	local source = if look.mesh and models then models:FindFirstChild(look.mesh) else nil
	if source == nil or not source:IsA("MeshPart") then
		return
	end
	local figure = source:Clone()
	figure.Name = "Figure"
	figure.Anchored = true
	figure.CanCollide, figure.CanQuery, figure.CanTouch = false, false, false
	figure.Size *= (look.height or source.Size.Y) / source.Size.Y
	if look.golden then
		Dress.plain(figure, GOLD)
	end
	-- Meshes come in turned round.
	local turn = CFrame.Angles(0, math.pi + math.rad(look.turn or 0), 0)
	local foot = gate * CFrame.new(0, BEAM_TOP + 0.4, 0) * turn
	figure.CFrame = foot * CFrame.new(0, figure.Size.Y / 2, 0)
	figure.Parent = parent
	still(
		parent,
		"Stand",
		Vector3.new(figure.Size.X + 0.8, 0.4, figure.Size.Z + 0.8),
		foot * CFrame.new(0, -0.2, 0),
		OUTLINE
	)
end

local function addLights(parent: Instance, gate: CFrame, colors: { Color3 })
	local count = 0
	local function line(from: Vector3, to: Vector3)
		local pieces = math.round((to - from).Magnitude / BULB_GAP)
		for index = 0, pieces - 1 do
			count += 1
			local bulb = still(
				parent,
				"Bulb",
				Vector3.one * BULB,
				gate * CFrame.new(from:Lerp(to, index / pieces)),
				colors[(count - 1) % #colors + 1]
			)
			bulb.Shape = Enum.PartType.Ball
			bulb.Material = Enum.Material.Neon
		end
	end
	-- Round the sign, like the front of a theatre, and down both posts.
	local x, y = SIGN.X / 2, SIGN.Y / 2
	line(Vector3.new(-x, y, 0), Vector3.new(x, y, 0))
	line(Vector3.new(x, y, 0), Vector3.new(x, -y, 0))
	line(Vector3.new(x, -y, 0), Vector3.new(-x, -y, 0))
	line(Vector3.new(-x, -y, 0), Vector3.new(-x, y, 0))
	for _, side in { -1, 1 } do
		line(Vector3.new(side * POST_X, BEAM_TOP, 0), Vector3.new(side * POST_X, POST_FOOT, 0))
	end
end

-- What stands on the gate and shines on it, for a sign at `gate`.
function Brand.gate(gate: CFrame, worn: Worn): Model
	local model = Instance.new("Model")
	model.Name = "GateLook"
	local figure, lights = Looks.get(worn.Figure), Looks.get(worn.Lights)
	if figure then
		addFigure(model, gate, figure)
	end
	if lights and lights.bulbs then
		addLights(model, gate, lights.bulbs)
	end
	return model
end

-- A still copy of the gate itself, for the try-on view.
function Brand.mockGate(worn: Worn): Model
	local model = Brand.gate(CFrame.identity, worn)
	still(model, "Sign", SIGN, CFrame.identity, (signLook(worn)))
	still(model, "Beam", Vector3.new(POST_X * 2, 0.6, 0.6), CFrame.new(0, 2, 0), WHITE)
	for _, side in { -1, 1 } do
		still(model, "Post", Vector3.new(0.8, 22, 0.8), CFrame.new(side * POST_X, -8.5, 0), WHITE)
	end
	return model
end

-- Writes on every face of a lot's sign.
function Brand.board(sign: BasePart, name: string, worn: Worn)
	sign.Color = signLook(worn)
	for _, gui in sign:GetChildren() do
		if gui:IsA("SurfaceGui") then
			gui:ClearAllChildren()
			gui.PixelsPerStud = 20 -- scaled text stops at 100 pixels, so more would make the name small
			Brand.sign(gui, name, worn)
		end
	end
end

return Brand
