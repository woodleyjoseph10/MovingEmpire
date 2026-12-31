--!strict
-- Morning, afternoon, dusk and showers on the M8 map (Shared.Config.TimeOfDay, Shared.Logic.Weather). Each client works the time out from the server
-- clock. At dusk the windows and street lamps come on a few at a time; only the lamps near the camera get a cone of
-- light, and only the nearest few of those are real lights: lights cost phones the most.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local DayCycle = require(ReplicatedStorage.Shared.Logic.DayCycle)
local TimeOfDay = require(ReplicatedStorage.Shared.Config.TimeOfDay)
local Weather = require(ReplicatedStorage.Shared.Logic.Weather)

type Kind = "Glass" | "Lit" | "Lamp"
type Glower =
	{ kind: Kind, threshold: number, on: boolean, material: Enum.Material, color: Color3, transparency: number }
type Near = { part: BasePart, away: number }
type Cone = { part: Part, light: SpotLight, beam: Beam, foot: Attachment }

local INTERVAL = 0.1
-- Seconds between two looks for the nearest lamps.
local NEAREST = 0.5
local GROUND = 0.15
-- A room reaches this far above and below its windows.
local ROOM = 5

local glowers: { [BasePart]: Glower } = {}
local cones: { Cone } = {}

local DayController = {}

-- Clear house glass, the lit panes over painted windows (assets/blender/city/lit.py), street-lamp heads.
function DayController.kindOf(name: string): Kind?
	if string.sub(name, -15) == "_Exterior_Glass" then
		return "Glass"
	elseif string.sub(name, -4) == "_Lit" then
		return "Lit"
	elseif name == "ME_StreetLamp_Glow" or name == "ME_Lantern_Glow" then
		return "Lamp"
	end
	return nil
end

local function show(part: BasePart, glower: Glower)
	local on = glower.on
	if glower.kind == "Lit" then
		part.Transparency = if on then 0 else 1
		return
	end
	part.Material = if on then Enum.Material.Neon else glower.material
	if glower.kind == "Glass" then
		part.Color = if on then TimeOfDay.WINDOW else glower.color
		part.Transparency = if on then 0.3 else glower.transparency
	end
end

local function add(part: Instance, lamps: number)
	local kind = part:IsA("BasePart") and DayController.kindOf(part.Name)
	if not kind or not part:IsA("BasePart") then
		return
	end
	-- From the place alone, so a house lights up at the same moment for everyone.
	local threshold = 0.05 + 0.9 * ((part.Position.X * 0.137 + part.Position.Z * 0.071) % 1)
	local glower: Glower = {
		kind = kind,
		threshold = threshold,
		on = lamps > threshold,
		material = part.Material,
		color = part.Color,
		transparency = part.Transparency,
	}
	glowers[part] = glower
	show(part, glower)
end

local function newCone(folder: Folder, lit: boolean): Cone
	local part = Instance.new("Part")
	part.Name, part.Size, part.Transparency = "LampLight", Vector3.one, 1
	part.Anchored, part.CastShadow = true, false
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	local light = Instance.new("SpotLight")
	light.Face, light.Angle, light.Range = Enum.NormalId.Bottom, 110, 26
	light.Color, light.Shadows, light.Enabled = TimeOfDay.LAMP, false, lit
	light.Parent = part
	local top, foot = Instance.new("Attachment"), Instance.new("Attachment")
	top.Parent, foot.Parent = part, part
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = top, foot
	beam.Width0, beam.Width1 = 1.6, 15
	beam.FaceCamera, beam.Segments = true, 1
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Color = ColorSequence.new(TimeOfDay.LAMP)
	beam.Parent = part
	part.Parent = folder
	return { part = part, light = light, beam = beam, foot = foot }
end

-- Whether a point is inside the walls that hold this glass (one mesh has all the windows of a home).
function DayController.within(glass: BasePart, point: Vector3): boolean
	local spot, half = glass.CFrame:PointToObjectSpace(point), glass.Size / 2
	return math.abs(spot.X) < half.X and math.abs(spot.Y) < half.Y + ROOM and math.abs(spot.Z) < half.Z
end

-- Moves the cones to the lamps nearest to the camera; the first ones hold the real lights.
local function placeCones(folder: Folder, lamps: number)
	local camera = Workspace.CurrentCamera
	local near: { Near } = {}
	if camera and lamps > 0 then
		local eye = camera.CFrame.Position
		for part, glower in glowers do
			local away = (part.Position - eye).Magnitude
			if glower.kind == "Lamp" and glower.on and away < TimeOfDay.LAMP_RANGE then
				table.insert(near, { part = part, away = away })
			end
		end
		table.sort(near, function(a: Near, b: Near): boolean
			return a.away < b.away
		end)
	end
	local touch = UserInputService.TouchEnabled
	local limit = if touch then TimeOfDay.CONES_TOUCH else TimeOfDay.CONES
	local lights = if touch then TimeOfDay.LIGHTS_TOUCH else TimeOfDay.LIGHTS
	for index = 1, math.max(#cones, math.min(#near, limit)) do
		local lamp = near[index]
		if lamp == nil then
			cones[index].part.Parent = nil
			continue
		end
		local cone = cones[index] or newCone(folder, index <= lights)
		cones[index] = cone
		cone.part.CFrame = CFrame.new(lamp.part.Position)
		cone.foot.Position = Vector3.new(0, GROUND - lamp.part.Position.Y, 0)
		-- Fades with distance, so none pops in or out at the edge.
		local strength = math.clamp((TimeOfDay.LAMP_RANGE - lamp.away) / 80, 0, 1)
		cone.beam.Transparency = NumberSequence.new(1 - 0.3 * strength, 1)
		cone.light.Brightness = 1.6
		cone.part.Parent = folder
	end
end

-- Phones: half the haze, so houses down the street keep their colours and edges on a small screen.
function DayController.clear(look: TimeOfDay.Look): TimeOfDay.Look
	local result = table.clone(look)
	local air = table.clone(look.Atmosphere)
	air.Density = (air.Density :: number) * 0.8
	air.Haze = (air.Haze :: number) * 0.5
	result.Atmosphere = air
	return result
end

function DayController.start()
	local district = Workspace:WaitForChild("District", 60)
	if district == nil or district:GetAttribute("Layout") ~= CityLayout.ID then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "LampLights"
	folder.Parent = Workspace
	local lamps = 0
	for _, root in { district, Workspace:WaitForChild("City", 60) } do
		root.DescendantAdded:Connect(function(thing)
			add(thing, lamps)
		end)
		root.DescendantRemoving:Connect(function(thing)
			if thing:IsA("BasePart") then
				glowers[thing] = nil
			end
		end)
		for _, thing in root:GetDescendants() do
			add(thing, lamps)
		end
	end

	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	local dryCover = if clouds then clouds.Cover else 0
	local before: TimeOfDay.Look?, wet = nil, 0
	local since = NEAREST
	while true do
		local now = Workspace:GetServerTimeNow()
		local look, rain = DayCycle.at(now), Weather.rain(now)
		if Lighting:GetAttribute("Stage") then
			before = nil -- UI/Stage has the light, and leaves it to us again
		elseif look ~= before or rain ~= wet then
			before, wet = look, rain
			local shown = Weather.look(look, rain)
			DayCycle.apply(if UserInputService.TouchEnabled then DayController.clear(shown) else shown)
			if clouds then
				clouds.Cover = dryCover + (TimeOfDay.RAIN_COVER - dryCover) * rain
			end
			lamps = DayCycle.lamps(look.Lighting.ClockTime :: number)
			-- TrafficController turns the headlights on with it.
			Lighting:SetAttribute("LampsOn", lamps > 0.5)
		end
		local camera = Workspace.CurrentCamera
		for part, glower in glowers do
			local on = lamps > glower.threshold
			-- From indoors the glass stays clear, or you could not see out.
			if on and glower.kind == "Glass" and camera then
				on = not DayController.within(part, camera.CFrame.Position)
			end
			if on ~= glower.on then
				glower.on = on
				show(part, glower)
			end
		end
		since += INTERVAL
		if since >= NEAREST then
			since = 0
			placeCones(folder, lamps)
		end
		task.wait(INTERVAL)
	end
end

return DayController
