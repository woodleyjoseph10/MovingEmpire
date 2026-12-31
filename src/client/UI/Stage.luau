--!strict
-- The place where the big moments happen (UI/Reveal): a studio of the company high above the city, with a real truck, real
-- light and a camera of its own. While it is on, it holds the camera and the lighting and hides the other screens;
-- Stage.close() gives everything back. Drawn from the time since the scene began, like the scene in front of it.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local DayCycle = require(ReplicatedStorage.Shared.Logic.DayCycle)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)
local TruckDoor = require(ReplicatedStorage.Shared.Util.TruckDoor)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Widgets = require(script.Parent.Widgets)

export type Show = {
	-- "LEVEL UP!", in big letters on the door, and the number that climbs below it.
	tag: string,
	count: (t: number) -> string,
	color: Color3,
	power: number,
	-- The truck itself is the prize: it turns in the light, and its door stays shut.
	prize: boolean,
	-- Two dice wait in front of the truck, whose door stays shut. Their numbers may still change until they are thrown,
	-- and `peak` is when they lie still (Stage.ROLL after the throw). `shake`: they were tapped.
	dice: { number }?,
	shake: boolean,
	-- When it stops and is knocked on from inside, and when everything opens.
	beats: { number },
	peak: number,
}
export type Stage = { draw: (t: number) -> () }

type Shot = { eye: Vector3, at: Vector3, fov: number }
type Flyer = { part: BasePart, from: Vector3, speed: Vector3, spin: Vector3, drag: number, fall: number, rest: number }

local rgb = Color3.fromRGB
-- Over every roof, so the sun reaches it and the city stays out of the picture.
local PLACE = Vector3.new(0, 900, 0)
local LOOK = {
	Lighting = {
		ClockTime = 14.5,
		Brightness = 2,
		Ambient = rgb(90, 84, 120),
		OutdoorAmbient = rgb(90, 84, 120),
		ColorShift_Top = rgb(40, 24, 0),
		ColorShift_Bottom = rgb(0, 0, 0),
		ExposureCompensation = 0,
	},
	Atmosphere = { Density = 0, Offset = 0, Color = rgb(60, 56, 110), Decay = rgb(60, 56, 110), Glare = 0, Haze = 0 },
	BloomEffect = { Intensity = 0.55, Size = 26, Threshold = 1.15 },
	SunRaysEffect = { Intensity = 0, Spread = 0 },
	ColorCorrectionEffect = { Saturation = 0.12, Contrast = 0.06, Brightness = 0, TintColor = rgb(255, 252, 246) },
}
-- The light before and after everything opens.
local DARK, BRIGHT = rgb(92, 88, 138), rgb(122, 114, 146)
local WALL, FLOOR, PAD = rgb(26, 26, 62), rgb(44, 46, 78), rgb(84, 88, 138)
local ORANGE, WHITE = rgb(255, 150, 24), Color3.new(1, 1, 1)
local CONFETTI = { ORANGE, rgb(44, 110, 235), rgb(255, 206, 40), rgb(60, 200, 90), rgb(255, 70, 110), WHITE }
local PIECES, PIECES_TOUCH = 130, 70
-- The crowned box: how high it is, and where it stands beside an open truck.
local FAN, FAN_AT = 6.6, Vector3.new(10.5, 0, 3.5)
local BOXES = { "ME_BoxSmall", "ME_BoxMedium", "ME_BoxLarge" }
-- A die: its number per side (two opposite sides make 7), and the turn that brings each number to the top.
local DIE, ROUND = 3.6, 0.5
local SIDES: { Enum.NormalId } = {
	Enum.NormalId.Top,
	Enum.NormalId.Front,
	Enum.NormalId.Right,
	Enum.NormalId.Left,
	Enum.NormalId.Back,
	Enum.NormalId.Bottom,
}
local QUARTER = math.pi / 2
local HIDDEN_SIGN = "HiddenSign"
local TO_TOP = {
	CFrame.identity,
	CFrame.Angles(QUARTER, 0, 0),
	CFrame.Angles(0, 0, QUARTER),
	CFrame.Angles(0, 0, -QUARTER),
	CFrame.Angles(-QUARTER, 0, 0),
	CFrame.Angles(math.pi, 0, 0),
}
local Stage = {
	-- Seconds from the throw until the dice lie still, and when they hit the floor.
	ROLL = 1.9,
	HITS = { 0.66, 1.12, 1.42, 1.6 },
}

local held: { folder: Instance, restore: () -> (), signs: RBXScriptConnection? }? = nil

local function span(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end

local function ease(x: number, style: Enum.EasingStyle, way: Enum.EasingDirection?): number
	return TweenService:GetValue(x, style, way or Enum.EasingDirection.Out)
end

local function part(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3): Part
	local made = Instance.new("Part")
	made.Name, made.Size, made.CFrame, made.Color = name, size, at, color
	made.Material = Enum.Material.SmoothPlastic
	made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch = true, false, false, false
	made.TopSurface, made.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	made.Parent = parent
	return made
end

-- A picture that shines by itself, on one face of a part.
local function shine(on: BasePart, face: Enum.NormalId, image: string, pixels: number): ImageLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.PixelsPerStud = face, 0, pixels
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.ClipsDescendants = true
	gui.Parent = on
	local label = Instance.new("ImageLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position, label.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	label.BackgroundTransparency, label.Image = 1, image
	label.Parent = gui
	return label
end

-- A ball of light that always faces the camera.
local function halo(on: BasePart, size: number, color: Color3): ImageLabel
	local gui = Instance.new("BillboardGui")
	gui.Size, gui.LightInfluence, gui.Brightness = UDim2.fromScale(size, size), 0, 1.4
	gui.StudsOffset = Vector3.new(0, 0, 0.6)
	gui.Parent = on
	local label = Instance.new("ImageLabel")
	label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	label.Image, label.ImageColor3 = Icons.PICTURES.glow, color
	label.Parent = gui
	return label
end

local function beam(parent: BasePart, from: Attachment, to: Attachment, narrow: number, wide: number): Beam
	local made = Instance.new("Beam")
	made.Attachment0, made.Attachment1 = from, to
	made.Width0, made.Width1 = narrow, wide
	made.FaceCamera, made.Segments = true, 1
	made.LightEmission, made.LightInfluence = 1, 0
	made.Texture, made.TextureMode = Icons.PICTURES.glow, Enum.TextureMode.Stretch
	made.Parent = parent
	return made
end

local function spot(parent: BasePart, at: Vector3): Attachment
	local made = Instance.new("Attachment")
	made.Parent = parent
	made.WorldPosition = at
	return made
end

-- A die with round edges: three crossed blocks, a rod along each edge and a ball in each corner.
local function die(parent: Instance): { [BasePart]: CFrame }
	local pieces: { [BasePart]: CFrame } = {}
	local flat, out = DIE - 2 * ROUND, DIE / 2 - ROUND
	local function piece(size: Vector3, at: CFrame, shape: Enum.PartType): Part
		local made = part(parent, "Die", size, at, Widgets.IVORY)
		made.Shape = shape
		pieces[made] = at
		return made
	end
	for axis = 0, 2 do
		local along = Vector3.new(if axis == 0 then 1 else 0, if axis == 1 then 1 else 0, if axis == 2 then 1 else 0)
		local block = piece(Vector3.one * flat + along * 2 * ROUND, CFrame.identity, Enum.PartType.Block)
		for number, side in SIDES do
			if math.abs(Vector3.FromNormalId(side):Dot(along)) < 0.5 then
				continue
			end
			local gui = Instance.new("SurfaceGui")
			gui.Name, gui.Face, gui.LightInfluence, gui.PixelsPerStud = tostring(number), side, 1, 60
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.Parent = block
			Widgets.dots(gui, number)
		end
		-- A rod lies along X by itself.
		local turn = if axis == 0
			then CFrame.identity
			elseif axis == 1 then CFrame.Angles(0, 0, QUARTER)
			else CFrame.Angles(0, QUARTER, 0)
		for _, a in { -out, out } do
			for _, b in { -out, out } do
				piece(Vector3.new(flat, 2 * ROUND, 2 * ROUND), turn * CFrame.new(0, a, b), Enum.PartType.Cylinder)
				if axis == 0 then
					for _, c in { -out, out } do
						piece(Vector3.one * 2 * ROUND, CFrame.new(c, a, b), Enum.PartType.Ball)
					end
				end
			end
		end
	end
	return pieces
end

-- Height of a die over the floor: thrown up from `from`, then three bounces, each lower.
local function bounce(age: number, from: number): number
	local last = 0
	for index, hit in Stage.HITS do
		if age < hit then
			local x = (age - last) / (hit - last)
			local fall = if index == 1 then from * (1 - x) else 0
			return fall + (if index == 1 then 48 else 30) * (hit - last) ^ 2 * x * (1 - x)
		end
		last = hit
	end
	return 0
end

-- The camera, the screen and with `dark` the light belong to the scene from here on.
local function hold(folder: Instance, guis: Instance, dark: boolean)
	Stage.close()
	local camera = workspace.CurrentCamera
	local kind, view, fov = camera.CameraType, camera.CFrame, camera.FieldOfView
	local before: { [string]: { [string]: any } } = {}
	for class, properties in if dark then LOOK :: { [string]: { [string]: any } } else {} do
		local target: any = if class == "Lighting" then Lighting else Lighting:FindFirstChildOfClass(class)
		if target then
			before[class] = {}
			for property in properties do
				before[class][property] = target[property]
			end
		end
	end
	local hidden: { ScreenGui } = {}
	for _, gui in guis:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled and gui.Name ~= "Reveal" then
			gui.Enabled = false
			table.insert(hidden, gui)
		end
	end
	if dark then
		Lighting:SetAttribute("Stage", true) -- DayController waits
		DayCycle.apply(LOOK :: any)
	end
	folder.Parent = workspace
	held = {
		folder = folder,
		restore = function()
			if dark then
				DayCycle.apply(before)
				Lighting:SetAttribute("Stage", nil)
			end
			for _, gui in hidden do
				gui.Enabled = true
			end
			camera.CameraType, camera.CFrame, camera.FieldOfView = kind, view, fov
		end,
	}
end

-- Gives the camera, the light and the screens back. Nothing happens when no stage is on.
function Stage.close()
	local current = held
	held = nil
	if current then
		current.folder:Destroy()
		current.restore()
		if current.signs then
			current.signs:Disconnect()
			for _, sign in CollectionService:GetTagged(HIDDEN_SIGN) do
				sign:RemoveTag(HIDDEN_SIGN);
				(sign :: any).PlayerToHideFrom = nil -- the type leaves nil out
			end
		end
	end
end

-- Names and signs that float in the city would stand in the picture. `Enabled` belongs to the server (speech bubbles).
local function hideSign(instance: Instance)
	if instance:IsA("BillboardGui") and instance.PlayerToHideFrom == nil then
		instance.PlayerToHideFrom = Players.LocalPlayer
		instance:AddTag(HIDDEN_SIGN)
	end
end

-- For a scene in the city itself: only the camera and the screens are borrowed. Give them back with `Stage.close`.
function Stage.outside(guis: Instance): Camera
	local folder = Instance.new("Folder")
	folder.Name = "Outside"
	hold(folder, guis, false)
	for _, instance in workspace:GetDescendants() do
		hideSign(instance)
	end
	assert(held).signs = workspace.DescendantAdded:Connect(hideSign)
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	return camera
end

function Stage.new(guis: Instance, truck: Model?, show: Show): Stage
	local folder = Instance.new("Folder")
	folder.Name = "RevealStage"
	-- The sun stands behind the camera, to its left.
	local clock = Lighting.ClockTime
	Lighting.ClockTime = LOOK.Lighting.ClockTime
	local sun = Lighting:GetSunDirection()
	Lighting.ClockTime = clock
	local home = CFrame.lookAt(PLACE, PLACE - Vector3.new(sun.X, 0, sun.Z)) * CFrame.Angles(0, math.rad(-42), 0)
	local function put(x: number, y: number, z: number): Vector3
		return home * Vector3.new(x, y, z)
	end

	local floor = part(folder, "Floor", Vector3.new(440, 1, 200), home * CFrame.new(0, -0.5, -30), FLOOR)
	floor.Material = Enum.Material.Concrete
	-- Nothing to see: it keeps the rain out (AirController looks for a roof).
	local roof = part(folder, "Roof", Vector3.new(200, 1, 200), home * CFrame.new(0, 60, 0), WALL)
	roof.Transparency, roof.CastShadow, roof.CanQuery = 1, false, true
	local wall = part(folder, "Wall", Vector3.new(440, 260, 1), home * CFrame.new(0, 110, -64), WALL)
	-- Neon: the same colour wherever the light comes from, so no corner shows.
	wall.CastShadow, wall.Material = false, Enum.Material.Neon
	local rays = shine(wall, Enum.NormalId.Back, Icons.PICTURES.rays, 4)
	rays.Position, rays.Size = UDim2.fromScale(0.5, 0.885), UDim2.fromOffset(960, 960)
	local wash = rays:Clone()
	wash.Image, wash.Size, wash.Parent = Icons.PICTURES.glow, UDim2.fromOffset(620, 460), rays.Parent
	for _, side in { -1, 1 } do
		local edge = part(folder, "Side", Vector3.new(1, 260, 200), home * CFrame.new(side * 200, 110, -30), WALL)
		edge.CastShadow, edge.Material = false, Enum.Material.Neon
	end

	-- The truck, with its door taken apart.
	local model = truck or Instance.new("Model")
	local found = model:FindFirstChild("Body")
	local body = if found and found:IsA("BasePart")
		then found
		else part(model, "Body", Vector3.new(8.6, 9.5, 18), CFrame.identity, ORANGE)
	local definition = Vehicles.get(body:GetAttribute("Vehicle") :: any) or Vehicles.get(Vehicles.STARTER_ID)
	assert(definition and definition.door, "every truck has a door")
	local door = definition.door
	model.WorldPivot = body.CFrame
	model:PivotTo(CFrame.identity)
	TruckDoor.build(body, door)
	model.Parent = folder
	local size = body.Size
	local tall = size.Y / 10
	local wide, high = size.X * door.wide, size.Y * door.high
	local middle = Vector3.new(0, size.Y * door.bottom + high / 2, size.Z * door.rear)
	local loose: { [BasePart]: CFrame } = {}
	for _, item in (body:FindFirstChild("Door") :: Instance):GetChildren() do
		if item:IsA("BasePart") then
			item:ClearAllChildren()
			item.Anchored, item.CastShadow = true, true
			loose[item] = item.CFrame
			if item.Name == "Inside" then
				item:Destroy()
				loose[item] = nil
			end
		end
	end
	local function onTruck(name: string, dimensions: Vector3, at: CFrame, color: Color3): Part
		local made = part(folder, name, dimensions, at, color)
		loose[made] = at
		return made
	end

	-- The words are painted on the slats, a strip on each: they roll up with the door.
	local slats: { BasePart } = {}
	local counter: TextLabel? = nil
	local pixels = 45 -- text stops growing at 100 pixels
	for index = 1, TruckDoor.SLATS do
		local slat = (body:FindFirstChild("Door") :: Instance):FindFirstChild(`Slat{index}`) :: BasePart
		slats[index] = slat
		slat.Color = if index % 2 == 0 then rgb(36, 80, 196) else rgb(46, 98, 222)
		loose[slat] = nil
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.LightInfluence, gui.PixelsPerStud = Enum.NormalId.Front, 0.35, pixels
		gui.SizingMode, gui.ClipsDescendants = Enum.SurfaceGuiSizingMode.PixelsPerStud, true
		gui.Parent = slat
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.FontFace, label.TextColor3 = Widgets.FONTS.loud, WHITE
		label.TextScaled = true
		if index == 2 then
			label.Name, label.Size, label.Position = "Count", UDim2.fromScale(1, 0.9), UDim2.fromScale(0, 0.15)
			label.TextColor3 = Widgets.COLORS.gold
			counter = label
		else
			-- The words take slats 3 to 8.
			label.Text = string.gsub(show.tag, " (%S+)$", "\n%1")
			label.Size = UDim2.new(0.9, 0, 0, high * 0.7 * pixels)
			label.Position = UDim2.new(0.05, 0, 0, -(TruckDoor.SLATS - index - 0.25) * high / TruckDoor.SLATS * pixels)
		end
		label.Parent = gui
		local edge = Widgets.stroke(label, Widgets.COLORS.outline, 4)
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	end

	-- What is behind the door: nothing but light.
	local deep = if door.solid then 0.12 else 1.4
	local gate = onTruck(
		"Gate",
		Vector3.new(wide, high, 0.04),
		CFrame.new(middle + Vector3.new(0, 0, deep)),
		show.color:Lerp(WHITE, 0.72)
	)
	gate.Material = Enum.Material.Neon
	local gateRays = shine(gate, Enum.NormalId.Front, Icons.PICTURES.rays, 40)
	gateRays.Size, gateRays.SizeConstraint = UDim2.fromScale(2, 2), Enum.SizeConstraint.RelativeYY
	gateRays.ImageColor3 = WHITE
	local mouth = onTruck("Mouth", Vector3.new(wide, 0.2, 0.2), CFrame.new(middle - Vector3.new(0, 0, 1)), WHITE)
	mouth.Transparency = 1
	local flood = Instance.new("SpotLight")
	flood.Face, flood.Angle, flood.Range = Enum.NormalId.Front, 140, 44
	flood.Color, flood.Shadows = show.color:Lerp(WHITE, 0.45), false
	flood.Parent = mouth
	local bloom = halo(mouth, high * 2.6, show.color:Lerp(WHITE, 0.3))

	-- A row of lamps over the door, one per rank, and the lights of a truck that backs in.
	local lamps: { { bulb: Part, glow: ImageLabel, color: Color3 } } = {}
	local top = middle.Y + high / 2
	local over = math.max(0.32, (size.Y / 2 - top) / 2)
	for index, rank in Ranks.LIST do
		local x = ((#Ranks.LIST + 1) / 2 - index) * wide / #Ranks.LIST
		local at = CFrame.new(x, top + over, -size.Z / 2 - 0.12)
		local ring =
			onTruck("Ring", Vector3.new(0.3, 0.78, 0.78), at * CFrame.Angles(0, math.pi / 2, 0), rgb(34, 38, 60))
		ring.Shape = Enum.PartType.Cylinder
		local bulb = onTruck("Bulb", Vector3.one * 0.6, at * CFrame.new(0, 0, -0.1), rgb(84, 88, 116))
		bulb.Shape = Enum.PartType.Ball
		lamps[index] = { bulb = bulb, glow = halo(bulb, 3.4, rank.color), color = rank.color }
	end
	local reds: { ImageLabel } = {}
	for _, side in { -1, 1 } do
		local at = CFrame.new(side * (wide / 2 + 0.35), middle.Y - high / 2 + 0.7, -size.Z / 2 - 0.1)
		local eye = onTruck("Eye", Vector3.new(0.5, 0.9, 0.16), at, rgb(255, 50, 40))
		eye.Material = Enum.Material.Neon
		table.insert(reds, halo(eye, 6, rgb(255, 60, 40)))
	end
	local dust: { ParticleEmitter } = {}
	for _, side in { -1, 1 } do
		local wheel =
			onTruck("Dust", Vector3.one, CFrame.new(side * wide * 0.5, -size.Y / 2 + 0.4, -size.Z * 0.3), WHITE)
		wheel.Transparency = 1
		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Rate, smoke.Lifetime, smoke.Speed = 26, NumberRange.new(0.7, 1.3), NumberRange.new(3, 8)
		smoke.SpreadAngle, smoke.Rotation = Vector2.new(70, 70), NumberRange.new(0, 360)
		smoke.Size = NumberSequence.new(1.4, 5)
		smoke.Transparency = NumberSequence.new(0.72, 1)
		smoke.Color = ColorSequence.new(rgb(190, 186, 224))
		smoke.Parent = wheel
		table.insert(dust, smoke)
	end

	-- The painted bay it backs into, in the colour of the rank, and what the crew left standing about.
	-- Drawn, not built: a round part has corners.
	local function circle(name: string, height: number, across: number, influence: number): Frame
		local plate = part(folder, name, Vector3.new(44, 0.02, 44), home * CFrame.new(0, height, -4), WHITE)
		plate.Transparency, plate.CastShadow = 1, false
		local label = shine(plate, Enum.NormalId.Top, "", 20);
		(label.Parent :: SurfaceGui).LightInfluence = influence
		label.Size = UDim2.fromScale(across / 44, across / 44)
		Widgets.corner(label, 0).CornerRadius = UDim.new(0.5, 0)
		return label :: any
	end
	local pad = circle("Pad", 0.02, 35, 1)
	pad.BackgroundColor3, pad.BackgroundTransparency = PAD, 0
	local ring = Widgets.stroke(circle("Ring", 0.04, 36, 0), show.color, 14)
	local inner = Widgets.stroke(circle("Inner", 0.04, 32.5, 0), show.color, 4, 0.45)
	for _, side in { -1, 1 } do
		for index = 0, 7 do
			local at = home * CFrame.new(side * (size.X / 2 + 2), 0.07, 9 - index * 4) * CFrame.Angles(0, 0.5, 0)
			part(folder, "Stripe", Vector3.new(0.9, 0.05, 2.6), at, if index % 2 == 0 then ORANGE else WHITE)
		end
	end
	local models = ReplicatedStorage:FindFirstChild("LookModels")
	local function box(index: number, at: CFrame): BasePart
		local source = models and models:FindFirstChild(BOXES[index])
		local made = if source and source:IsA("BasePart")
			then source:Clone()
			else part(folder, "Box", Vector3.one * (1.4 + 0.6 * index), at, rgb(205, 150, 92))
		made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch = true, false, false, false
		made.CFrame = at * CFrame.new(0, made.Size.Y / 2, 0)
		made.Parent = folder
		return made
	end
	for _, side in { -1, 1 } do
		local x = side * (if show.prize then size.Z / 2 + 3 else size.X / 2 + 8) -- a truck that turns needs room
		box(3, home * CFrame.new(x, 0, -9) * CFrame.Angles(0, 0.3 * side, 0))
		box(3, home * CFrame.new(x + side * 3.6, 0, -10) * CFrame.Angles(0, -0.2, 0))
		box(2, home * CFrame.new(x + side * 1.4, 3.2, -9.6) * CFrame.Angles(0, 0.5, 0))
		box(1, home * CFrame.new(x - side * 0.4, 0, -5.6) * CFrame.Angles(0, 0.8 * side, 0))
	end

	-- Four searchlights that hunt around and meet on the truck.
	local searchers: { { beam: Beam, to: Attachment, x: number, phase: number } } = {}
	for index, x in { -30, -17, 17, 30 } do
		local from = spot(floor, put(x, 38, -26))
		local to = spot(floor, put(x, 0, 0))
		local light = beam(floor, from, to, 1, 9)
		light.Color = ColorSequence.new(show.color:Lerp(WHITE, 0.35))
		searchers[index] = { beam = light, to = to, x = x, phase = index * 1.7 }
	end

	-- The crowned box stands beside the truck, on its own shadow.
	local fanAt = if show.prize then Vector3.new(0.5, 0, 0.32) * size.Z else FAN_AT
	local fanSpot = part(folder, "Fan", Vector3.one * 0.1, home, WHITE)
	fanSpot.Transparency = 1
	local fanGui = Instance.new("BillboardGui")
	fanGui.LightInfluence, fanGui.Size = 0, UDim2.fromScale(FAN, FAN)
	fanGui.Parent = fanSpot
	local fan = Instance.new("ImageLabel")
	fan.AnchorPoint, fan.Position = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1)
	fan.BackgroundTransparency, fan.Image = 1, Icons.PICTURES.cheer
	fan.Parent = fanGui
	local shadowPlate = part(
		folder,
		"FanShadow",
		Vector3.new(FAN, 0.02, FAN * 0.6),
		home * CFrame.new(fanAt + Vector3.new(0, 0.06, 0)),
		WHITE
	)
	shadowPlate.Transparency, shadowPlate.CastShadow = 1, false
	local shadow = shine(shadowPlate, Enum.NormalId.Top, Icons.PICTURES.glow, 30)
	shadow.ImageColor3 = Color3.new()

	-- Confetti from both sides, and the boxes that come out of the truck.
	local random = Random.new(11)
	local flyers: { Flyer } = {}
	for index = 1, if UserInputService.TouchEnabled then PIECES_TOUCH else PIECES do
		local side = if index % 2 == 0 then 1 else -1
		local paper = part(folder, "Paper", Vector3.new(0.5, 0.04, 0.3), home, CONFETTI[index % #CONFETTI + 1])
		paper.CastShadow = false
		flyers[index] = {
			part = paper,
			from = Vector3.new(side * (size.X / 2 + 3), 1, 2),
			speed = Vector3.new(
				-side * random:NextNumber(-14, 26),
				random:NextNumber(26, 62),
				random:NextNumber(-10, 34)
			),
			spin = Vector3.new(random:NextNumber(-9, 9), random:NextNumber(-4, 4), random:NextNumber(-9, 9)),
			drag = random:NextNumber(1.9, 2.6),
			fall = random:NextNumber(3.6, 6),
			rest = 0.12,
		}
	end
	local dice: { { [BasePart]: CFrame } } = if show.dice then { die(folder), die(folder) } else {}
	if not show.prize and not show.dice then
		for index = 1, 10 do
			local made = box(index % 3 + 1, home)
			table.insert(flyers, {
				part = made,
				from = Vector3.new(random:NextNumber(-1.5, 1.5), size.Y / 2 + middle.Y, -2),
				speed = Vector3.new(random:NextNumber(-34, 34), random:NextNumber(10, 34), random:NextNumber(34, 60)),
				spin = Vector3.new(random:NextNumber(-7, 7), random:NextNumber(-5, 5), random:NextNumber(-7, 7)),
				drag = 0.6,
				fall = 26,
				rest = made.Size.Y / 2,
			})
		end
	end

	local long = size.Z
	-- Where a prize turns: the middle of the truck on the middle of the pad.
	local far = 15 + long * 0.6
	local arrive: Shot = { eye = Vector3.new(-7.5, 1.6, 17) * tall, at = Vector3.new(0.5, 5, -4) * tall, fov = 62 }
	local arrived: Shot = { eye = Vector3.new(-6, 1.9, 15) * tall, at = Vector3.new(0.3, 4.8, 0) * tall, fov = 56 }
	local near: Shot = { eye = Vector3.new(0, 4.2, 17) * tall, at = Vector3.new(0, 5.2, 0) * tall, fov = 48 }
	local nearer: Shot = { eye = Vector3.new(0, 5.2, 12.5) * tall, at = Vector3.new(0, 5.6, 0) * tall, fov = 44 }
	local ahead: Shot = { eye = Vector3.new(0, 9.5, 28), at = Vector3.new(0, 3.2, 2), fov = 44 }
	local wideShot: Shot = if show.prize
		then { eye = Vector3.new(0, 6, far), at = Vector3.new(0, size.Y * 0.58, 0), fov = 44 }
		elseif show.dice then { eye = Vector3.new(0, 20.5, 18), at = Vector3.new(0, 2.6, 5.4), fov = 44 }
		else { eye = Vector3.new(0, 6, 22) * tall, at = Vector3.new(0, 6.3, 0) * tall, fov = 44 }
	local function mix(a: Shot, b: Shot, share: number): Shot
		return {
			eye = a.eye:Lerp(b.eye, share),
			at = a.at:Lerp(b.at, share),
			fov = a.fov + (b.fov - a.fov) * share,
		}
	end

	local camera = workspace.CurrentCamera
	local held0 = false
	local parts: { BasePart } = {}
	local places: { CFrame } = {}

	local function draw(t: number)
		if not held0 then
			held0 = true
			hold(folder, guis, true)
		end
		local since = t - show.peak
		local open = since >= 0
		local stop = show.beats[1]
		local beat, fresh = 0, 0
		for index, start in show.beats do
			if t >= start then
				beat, fresh = index, 1 - span(t, start, start + 0.32)
			end
		end
		local strength = beat / #show.beats
		local jolt = if open then 0 else fresh * strength
		local reached = if open then show.power else math.clamp(beat - 2, 0, show.power)
		local color = if open then show.color else Ranks.LIST[math.max(1, reached)].color
		local burst = if open then 1 - ease(span(since, 0, 0.55), Enum.EasingStyle.Quad) else 0
		local lit = if open then ease(span(since, 0, 0.35), Enum.EasingStyle.Quad) else 0

		-- Backs in, dips on its springs, and jumps with every knock.
		local coming = 1 - ease(span(t, 0.1, stop), Enum.EasingStyle.Cubic)
		local rock = math.sin(span(t, stop - 0.08, stop + 0.6) * math.pi * 3) * (1 - span(t, stop - 0.08, stop + 0.6))
		local sway = math.sin(t * 47) * jolt
		local base = home * CFrame.new(0, size.Y / 2 + 0.16 * jolt, -long / 2 - 62 * coming)
		if show.prize and open then
			-- Swings its face into the light, then keeps turning slowly.
			local turned = 3.6 * ease(span(since, 0, 1), Enum.EasingStyle.Quart) + 0.4 * since
			local forward = ease(span(since, 0, 0.8), Enum.EasingStyle.Quad)
			base = home
				* CFrame.new(0, size.Y / 2, -long / 2 * (1 - forward) - 4 * forward)
				* CFrame.Angles(0, turned, 0)
		end
		base *= CFrame.Angles(rock * 0.035, math.pi, sway * 0.018)
		model:PivotTo(base)
		table.clear(parts)
		table.clear(places)
		for item, at in loose do
			table.insert(parts, item)
			table.insert(places, base * at)
		end
		-- The door hops up a crack with each knock, light falls out; then it shoots up.
		local lift = 0.02 * strength + 0.09 * jolt
		if open and not show.prize and not show.dice then
			lift = 0.1 + 0.95 * ease(span(since, 0, 0.26), Enum.EasingStyle.Quad)
		end
		for index, slat in slats do
			local at = TruckDoor.pose(size, door, index, lift)
			local gone = (index - 0.5) / TruckDoor.SLATS + lift > 1.07 -- behind the header
			table.insert(parts, slat)
			table.insert(places, base * at * CFrame.new(0, 0, math.sin(t * 63 + index * 2) * 0.07 * jolt))
			slat.Transparency = if gone then 1 else 0
			(slat:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui).Enabled = not gone
		end
		local handle = (body:FindFirstChild("Door") :: Instance):FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			table.insert(parts, handle)
			table.insert(places, base * CFrame.new(0, high * lift, 0) * loose[handle])
			handle.Transparency = if lift > 0.9 then 1 else 0
		end
		if counter then
			counter.Text = show.count(t)
		end

		-- What flies: fast at first, braked by the air, then down to the floor.
		for index, flyer in flyers do
			local age = math.max(since, 0)
			local out = (1 - math.exp(-flyer.drag * age)) / flyer.drag
			local down = if flyer.drag < 1 then flyer.fall * age * age / 2 else flyer.fall * math.max(age - out, 0)
			local at = flyer.from + flyer.speed * out - Vector3.new(0, down, 0)
			local lying = at.Y <= flyer.rest
			-- Paper sways as it sinks.
			local drift = if flyer.drag < 1 or lying then 0 else math.sin(age * 3 + index) * 0.8
			table.insert(parts, flyer.part)
			table.insert(
				places,
				home
					* CFrame.new(at.X + drift, math.max(at.Y, flyer.rest), at.Z)
					* (
						if lying
							then CFrame.Angles(0, index, 0)
							else CFrame.Angles(flyer.spin.X * age, flyer.spin.Y * age, flyer.spin.Z * age)
					)
			)
			flyer.part.Transparency = if open then 0 else 1
		end
		for index, pieces in dice do
			-- They hang in the air, shake when tapped, and roll forward until their number is on top; the second is a
			-- little behind.
			local side = index * 2 - 3
			local age = math.max(since + Stage.ROLL - 0.24 * (index - 1), 0)
			local left = (1 - span(age, 0, Stage.HITS[#Stage.HITS])) ^ 1.8
			local shake = if show.shake and age == 0 then 1 else 0
			local turn = CFrame.Angles(
				-left * (11 + 0.25 * math.sin(t * 1.7 + index)) + shake * 0.2 * math.sin(t * 71 + index),
				side * (0.22 + left * 2) + left * 0.5 * math.sin(t * 1.1 + index),
				side * left * 5 + shake * 0.2 * math.sin(t * 83)
			) * TO_TOP[(show.dice :: { number })[index]]
			-- Its lowest corner is what stands on the floor.
			local under = (DIE / 2 - ROUND)
					* (math.abs(turn.XVector.Y) + math.abs(turn.YVector.Y) + math.abs(turn.ZVector.Y))
				+ ROUND
			local hang = (1.6 + 0.4 * math.sin(t * 2.4 + index * 1.3)) * math.min(left, 1)
			local at = home
				* CFrame.new(side * (3 + 1.1 * left), under + bounce(age, hang), 8 + side * 0.5 + 1.5 * left)
				* turn
			for made, place in pieces do
				table.insert(parts, made)
				table.insert(places, at * place)
			end
		end
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)

		-- Jumps up when it opens and keeps hopping, squeezed when it lands.
		local grown = ease(span(since, 0.3, 0.65), Enum.EasingStyle.Back)
		local hop = math.abs(math.sin(since * 5.5))
		local squeeze = 0.12 * math.max(0, 1 - hop * 4)
		fanGui.Enabled = open and grown > 0
		fanSpot.CFrame = home * CFrame.new(fanAt + Vector3.new(0, FAN / 2 + 1.5 * hop, 0))
		fan.Size = UDim2.fromScale(grown * (1 + squeeze) * 0.95, grown * (1 - squeeze) * 0.95)
		fan.Rotation = math.sin(since * 5.5) * 5
		shadow.ImageTransparency = 1 - (if open then grown * (0.75 - 0.35 * hop) else 0)

		-- Light.
		local crack = if show.prize or show.dice then 0 elseif open then 1 else math.clamp(lift * 7, 0, 1)
		flood.Brightness = if open then 3 + 9 * burst else 5 * crack
		bloom.ImageTransparency = 1 - (if open then 0.42 + 0.5 * burst else 0.4 * crack)
		gateRays.Rotation = t * 26
		for index, lamp in lamps do
			local on = index <= reached
			lamp.bulb.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			lamp.bulb.Color = if on then lamp.color else rgb(84, 88, 116)
			lamp.glow.ImageTransparency = if on then 0.35 - 0.35 * (if index == reached then fresh else 0) else 1
		end
		local braking = t < stop + 0.9
		for _, red in reds do
			red.ImageTransparency = if braking then 0.15 + 0.35 * math.max(0, math.sin(t * 16)) else 0.72
		end
		for _, smoke in dust do
			smoke.Enabled = t > stop - 0.45 and t < stop + 0.1
		end
		ring.Color = color:Lerp(WHITE, 0.15 + 0.6 * math.max(jolt, burst))
		inner.Color = ring.Color
		rays.Rotation = t * (if open then 9 else 4)
		rays.ImageColor3, wash.ImageColor3 = color, color
		rays.ImageTransparency = if open then 0.35 - 0.3 * burst else 0.85 - 0.25 * strength - 0.25 * jolt
		wash.ImageTransparency = if open then 0.3 else 0.5 - 0.15 * strength
		for _, searcher in searchers do
			local hunt = if open then 0.35 + burst * 0.4 else 1 - strength
			searcher.to.WorldPosition = put(
				(if open then searcher.x * 0.9 else 0) + math.sin(t * 1.9 + searcher.phase) * 17 * hunt,
				0,
				-2 + math.cos(t * 1.4 + searcher.phase) * 9 * hunt
			)
			searcher.beam.Transparency = NumberSequence.new(0.3 - 0.2 * math.max(jolt, burst), 1)
		end
		-- Dice are white from the start.
		local day = if show.dice then math.max(lit, 0.7 * span(t, stop, stop + 0.5)) else lit
		Lighting.Brightness = 1 + 0.35 * strength + day
		Lighting.Ambient = DARK:Lerp(BRIGHT, day)
		Lighting.OutdoorAmbient = Lighting.Ambient
		Lighting.ExposureCompensation = 0.1 + 0.8 * burst * burst

		-- The camera: low beside the bay, then in front of the door and closer, then thrown back.
		local shot = mix(arrive, arrived, span(t, 0.1, stop))
		local settle = ease(span(t, stop + 0.05, stop + 0.75), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		if show.dice then
			-- In front of the dice, then over them while they roll.
			shot = mix(shot, ahead, settle)
			shot = mix(shot, wideShot, ease(span(since + Stage.ROLL, 0.1, 1.3), Enum.EasingStyle.Sine))
		else
			shot = mix(shot, near, settle)
			shot =
				mix(shot, nearer, ease(span(t, stop + 0.6, show.peak), Enum.EasingStyle.Sine, Enum.EasingDirection.In))
		end
		if open then
			if not show.dice then
				shot = mix(shot, wideShot, ease(span(since, 0, 0.75), Enum.EasingStyle.Quint))
			end
			local drift = math.sin(since * 0.45) * 2.4 * span(since, 0.3, 1.5)
			shot.eye += Vector3.new(drift, 0, -0.25 * math.min(since, 8))
		end
		local kick = 0.09 * jolt * strength + 0.12 * burst
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = shot.fov - 5 * jolt
		camera.CFrame = CFrame.lookAt(home * shot.eye, home * shot.at)
			* CFrame.Angles(
				math.sin(t * 61) * kick * 0.35,
				math.cos(t * 53) * kick * 0.3,
				math.sin(t * 44) * kick * 0.5
			)
	end
	return { draw = draw }
end

return Stage
