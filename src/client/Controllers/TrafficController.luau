--!strict
-- Moving cars around each player on the M8 map. Local only, like the pedestrians: the server does nothing for them and
-- players see different cars. They stop for people, trucks and furniture (Shared.Logic.TrafficLogic) and never push a
-- truck: one that is hit, or stuck for long, fades away. The lamps on the traffic lights are lit here too.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Sfx = require(script.Parent.Parent.Audio.Sfx)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Traffic = require(ReplicatedStorage.Shared.Config.Traffic)
local TrafficLogic = require(ReplicatedStorage.Shared.Logic.TrafficLogic)
local Weather = require(ReplicatedStorage.Shared.Logic.Weather)

type Driven = {
	car: TrafficLogic.Car,
	model: Model,
	parts: { BasePart },
	-- Of each part, in the car's frame.
	offsets: { CFrame },
	wheels: { boolean },
	brake: BasePart?,
	head: BasePart?,
	-- Invisible; stops people while the car stands still.
	body: Part,
	rolled: number,
	-- 0 is gone, 1 is there.
	shown: number,
	leaving: boolean,
}

local LOOK_INTERVAL = 0.1
local FADE_SECONDS = 0.6
local ROAD_TOP = 0.1
local WHEEL_RADIUS = 1.12
-- Front and rear axle, from the car's middle.
local AXLE = 4.3
-- A truck this near makes a standing car passable: nothing may ever block a truck.
local TRUCK_NEAR = 40

local random = Random.new()
local lanes: { TrafficLogic.Lane } = {}
local junctions: { [number]: { lane: number, count: number } } = {}
local driven: { Driven } = {}
local horn: Sfx.Player? = nil
local honked = 0

local TrafficController = {}

local function flat(position: Vector3): Vector2
	return Vector2.new(position.X, position.Z)
end

local function carFrame(car: TrafficLogic.Car): CFrame
	local front, rear = TrafficLogic.at(car.points, car.s + AXLE), TrafficLogic.at(car.points, car.s - AXLE)
	local a, b = Vector3.new(front.X, ROAD_TOP, front.Y), Vector3.new(rear.X, ROAD_TOP, rear.Y)
	return CFrame.lookAt((a + b) / 2, a)
end

-- People, trucks and loose furniture near the player. The second list holds the trucks alone.
local function thingsOnTheRoad(around: Vector3): ({ TrafficLogic.Obstacle }, { TrafficLogic.Obstacle })
	local all: { TrafficLogic.Obstacle } = {}
	local trucks: { TrafficLogic.Obstacle } = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(all, { at = flat(root.Position), radius = 2.5 })
		end
	end
	local vehicles = Workspace:FindFirstChild("Vehicles")
	for _, truck in if vehicles then vehicles:GetChildren() else {} do
		if truck:IsA("Model") and (truck:GetPivot().Position - around).Magnitude < Traffic.FAR then
			local frame, size = truck:GetBoundingBox()
			local radius = size.X / 2
			for along = -size.Z / 2 + radius, size.Z / 2 - radius + 0.1, radius do
				local circle = { at = flat((frame * CFrame.new(0, 0, along)).Position), radius = radius }
				table.insert(all, circle)
				table.insert(trucks, circle)
			end
		end
	end
	local furniture = Workspace:FindFirstChild("Furniture")
	for _, item in if furniture then furniture:GetChildren() else {} do
		local root = item:FindFirstChild("Root")
		if root and root:IsA("BasePart") then
			table.insert(all, { at = flat(root.Position), radius = math.max(root.Size.X, root.Size.Z) / 2 })
		end
	end
	return all, trucks
end

-- A free place on a lane near the player that the camera does not see.
local function findPlace(around: Vector3, obstacles: { TrafficLogic.Obstacle }): (number?, number)
	local camera = Workspace.CurrentCamera
	for _ = 1, 12 do
		local number = random:NextInteger(1, #lanes)
		local points = lanes[number].points
		local length = TrafficLogic.length(points)
		-- Room for the car, and to stop before the junction.
		local s = random:NextNumber(TrafficLogic.HALF, math.max(length - TrafficLogic.HALF - 6, TrafficLogic.HALF))
		local at = TrafficLogic.at(points, s)
		local distance = (at - flat(around)).Magnitude
		if distance < Traffic.NEAR or distance > Traffic.SPAWN then
			continue
		end
		if camera and distance < Traffic.IN_VIEW then
			local _, visible = camera:WorldToViewportPoint(Vector3.new(at.X, 3, at.Y))
			if visible then
				continue
			end
		end
		local free = true
		for _, thing in obstacles do
			free = free and (thing.at - at).Magnitude > thing.radius + TrafficLogic.HALF * 2
		end
		if free then
			return number, s
		end
	end
	return nil, 0
end

local function addCar(template: Model, folder: Folder, lane: number, s: number)
	local model = template:Clone()
	local paint = Traffic.PAINT[random:NextInteger(1, #Traffic.PAINT)]
	local parts: { BasePart }, offsets: { CFrame }, wheels: { boolean } = {}, {}, {}
	local brake: BasePart?, head: BasePart? = nil, nil
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			if part.Name == "ME_Sedan_Paint" then
				part.Color = paint
			elseif part.Name == "ME_Sedan_Brake" then
				brake = part
			elseif part.Name == "ME_Sedan_Head" then
				head = part
			end
			table.insert(parts, part)
			-- The template stands at the origin.
			table.insert(offsets, part.CFrame)
			table.insert(wheels, part.Name == "ME_CarWheel")
		end
	end
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Anchored, body.Transparency = true, 1
	body.CanCollide, body.CanQuery, body.CanTouch, body.CastShadow = false, false, false, false
	body.Size = Vector3.new(6.2, 4.6, 15.2)
	table.insert(parts, body)
	table.insert(offsets, CFrame.new(0, 2.4, 0))
	table.insert(wheels, false)
	body.Parent = model
	table.insert(driven, {
		car = TrafficLogic.newCar(lanes, lane, s, random),
		model = model,
		parts = parts,
		offsets = offsets,
		wheels = wheels,
		brake = brake,
		head = head,
		body = body,
		rolled = 0,
		shown = 0,
		leaving = false,
	})
	model.Parent = folder
end

-- Ten times a second: what each car sees, who leaves and who arrives.
local function look(template: Model, folder: Folder, around: Vector3, limit: number)
	local things, trucks = thingsOnTheRoad(around)
	local obstacles = things
	for _, entry in driven do
		for _, circle in TrafficLogic.obstacles(entry.car) do
			table.insert(obstacles, circle)
		end
	end
	local now = Workspace:GetServerTimeNow()
	local there = flat(around)
	-- LampsOn is set by DayController.
	local headlights = Lighting:GetAttribute("LampsOn") == true or Weather.rain(now) > 0.3
	for _, entry in driven do
		local car = entry.car
		TrafficLogic.look(car, lanes, junctions, obstacles, now, LOOK_INTERVAL, random)
		local middle = TrafficLogic.at(car.points, car.s)
		local truckNear, hit = false, false
		for _, truck in trucks do
			local away = (truck.at - middle).Magnitude - truck.radius
			truckNear = truckNear or away < TRUCK_NEAR
			if away < TrafficLogic.HALF then
				for _, circle in TrafficLogic.obstacles(car) do
					hit = hit or (circle.at - truck.at).Magnitude < circle.radius + truck.radius - 0.5
				end
			end
		end
		local crowded = false
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local spot = entry.body.CFrame:PointToObjectSpace(root.Position)
				crowded = crowded or (math.abs(spot.X) < 4.4 and math.abs(spot.Z) < 9)
			end
		end
		-- Solid only at rest. It stays solid for whoever already leans on it.
		entry.body.CanCollide = car.speed < 0.1
			and not truckNear
			and not entry.leaving
			and (entry.body.CanCollide or not crowded)
		if entry.brake then
			local braking = car.speed < 0.1 or car.target - car.s < TrafficLogic.HALF + car.speed
			entry.brake.Material = if braking then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
		if entry.head then
			entry.head.Material = if headlights then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
		if not entry.leaving and car.blocked >= Traffic.HONK_AFTER and now - honked >= Traffic.HONK_PAUSE then
			local sound, level = horn, 1 - (middle - there).Magnitude / Traffic.HONK_RANGE
			if sound and level > 0 then
				honked = now
				Sfx.setLevel(sound, level)
				Sfx.play(sound)
			end
		end
		if not entry.leaving and (car.gone or hit or (middle - there).Magnitude > Traffic.FAR) then
			entry.leaving = true
			TrafficLogic.remove(car, lanes, junctions)
		end
	end
	if #driven < limit then
		local lane, s = findPlace(around, obstacles)
		if lane then
			addCar(template, folder, lane, s)
		end
	end
end

local function move(dt: number)
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	for index = #driven, 1, -1 do
		local entry = driven[index]
		local shown = math.clamp(entry.shown + (if entry.leaving then -dt else dt) / FADE_SECONDS, 0, 1)
		if shown ~= entry.shown then
			entry.shown = shown
			for _, part in entry.parts do
				part.LocalTransparencyModifier = 1 - shown
			end
		end
		if entry.leaving then
			if shown == 0 then
				entry.model:Destroy()
				table.remove(driven, index)
			end
			continue
		end
		TrafficLogic.drive(entry.car, lanes, junctions, dt, random)
		entry.rolled = (entry.rolled + entry.car.speed * dt / WHEEL_RADIUS) % (math.pi * 2)
		local frame, roll = carFrame(entry.car), CFrame.Angles(-entry.rolled, 0, 0)
		for number, part in entry.parts do
			local offset = entry.offsets[number]
			table.insert(parts, part)
			table.insert(
				frames,
				if entry.wheels[number]
					then frame * CFrame.new(offset.Position) * roll * offset.Rotation
					else frame * offset
			)
		end
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local LAMP: { [TrafficLogic.Light]: { height: number, color: Color3 } } = {
	Red = { height = 14.8, color = Color3.fromRGB(255, 60, 50) },
	Amber = { height = 13.4, color = Color3.fromRGB(255, 180, 40) },
	Green = { height = 12, color = Color3.fromRGB(70, 255, 110) },
}

-- One glowing lamp on each head of every traffic light (assets/blender/looktest/street.py: heads 5.5 and 11.5 out).
local function lights(folder: Folder): () -> ()
	local lamps: { { part: Part, foot: CFrame, alongX: boolean } } = {}
	local posts: { [Vector3]: boolean } = {}
	for _, lane in lanes do
		local post = lane.post
		if post and not posts[post.Position] then
			posts[post.Position] = true
			for _, out in { 5.5, 11.5 } do
				local part = Instance.new("Part")
				part.Name, part.Shape, part.Size = "Lamp", Enum.PartType.Cylinder, Vector3.new(0.2, 1.2, 1.2)
				part.Anchored, part.Material = true, Enum.Material.Neon
				part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
				part.Parent = folder
				table.insert(lamps, { part = part, foot = post * CFrame.new(-0.6, 0, -out), alongX = lane.alongX })
			end
		end
	end
	local shown: { [boolean]: TrafficLogic.Light } = {}
	return function()
		local now = Workspace:GetServerTimeNow()
		for _, alongX in { true, false } do
			local light = TrafficLogic.light(alongX, now)
			if shown[alongX] ~= light then
				shown[alongX] = light
				for _, lamp in lamps do
					if lamp.alongX == alongX then
						lamp.part.Color = LAMP[light].color
						lamp.part.CFrame = lamp.foot * CFrame.new(0, LAMP[light].height, 0)
					end
				end
			end
		end
	end
end

function TrafficController.start()
	local district = Workspace:WaitForChild("District", 60)
	if district == nil or district:GetAttribute("Layout") ~= CityLayout.ID then
		return
	end
	-- Made by tools/city/DressCity.luau.
	local template = ReplicatedStorage:WaitForChild("TrafficCar", 60)
	if template == nil or not template:IsA("Model") then
		warn("[TrafficController] no TrafficCar; traffic is off")
		return
	end
	lanes = TrafficLogic.network()
	horn = Sfx.create("CarHorn", Sounds.CarHorn, 0.3)
	local folder = Instance.new("Folder")
	folder.Name = "Traffic"
	folder.Parent = Workspace
	local refreshLights = lights(folder)
	local limit = if UserInputService.TouchEnabled then Traffic.MAX_TOUCH else Traffic.MAX
	local since = 0
	RunService.PreRender:Connect(function(dt: number)
		since += dt
		if since >= LOOK_INTERVAL then
			since = 0
			refreshLights()
			local camera = Workspace.CurrentCamera
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				look(template, folder, root.Position, limit)
			elseif camera then
				look(template, folder, camera.CFrame.Position, 0)
			end
		end
		-- After a long hitch the cars crawl instead of jumping through what they did not see.
		move(math.min(dt, 0.1))
	end)
end

return TrafficController
