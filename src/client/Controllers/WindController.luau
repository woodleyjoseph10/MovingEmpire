--!strict
-- Trees, plants and boats near the camera sway in the wind, and grass bends away from people and trucks. Local only.
-- The pieces are one anchored mesh each without collision, so only their CFrame moves; the rest of the city stands still.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Breeze = require(ReplicatedStorage.Shared.Logic.Breeze)
local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityLife = require(ReplicatedStorage.Shared.Config.CityLife)
local LifeController = require(script.Parent.LifeController)
local Weather = require(ReplicatedStorage.Shared.Logic.Weather)

type Plant = {
	part: BasePart,
	kind: CityLife.Kind,
	rest: CFrame,
	foot: Vector3,
	width: number,
	phase: number,
	push: Vector3,
	-- Moving now.
	awake: boolean,
}
type Near = { plant: Plant, share: number }
type Body = { at: Vector3, radius: number }

-- Slow movements: thirty steps a second look the same as sixty.
local STEP = 1 / 30
local LOOK_INTERVAL = 0.5
-- Bodies further from the camera bend nothing.
local BODY_RANGE = 80
-- How fast a plant gives way and comes back, per second.
local GIVE, RECOVER = 14, 3
-- Behind the camera only the nearest ones move.
local BEHIND = 25

local plants: { [BasePart]: Plant } = {}
local awake: { Plant } = {}
-- The distance, as a share of a kind's range, at which the last one still moves; the sway fades out towards it.
local edge = 1

local WindController = {}

function WindController.add(part: Instance)
	local kind = part:IsA("BasePart") and CityLife.PLANTS[part.Name]
	if not (kind and part:IsA("BasePart")) or plants[part] then
		return
	end
	local size = part.Size
	plants[part] = {
		part = part,
		kind = kind,
		rest = part.CFrame,
		foot = part.Position - Vector3.new(0, size.Y / 2, 0),
		width = math.min(size.X, size.Z) / 2,
		phase = Breeze.phase(part.Position),
		push = Vector3.zero,
		awake = false,
	}
end

function WindController.remove(part: Instance)
	if part:IsA("BasePart") then
		plants[part] = nil
	end
end

local function share(plant: Plant, eye: Vector3): number
	return (plant.foot - eye).Magnitude / CityLife.KINDS[plant.kind].range
end

-- Picks the pieces that move: the nearest `most`. The others go back to how they stood.
function WindController.look(eye: Vector3, most: number)
	local near: { Near } = {}
	for _, plant in plants do
		local away = share(plant, eye)
		if away < 1 then
			table.insert(near, { plant = plant, share = away })
		end
	end
	table.sort(near, function(a: Near, b: Near): boolean
		return a.share < b.share
	end)
	local before = awake
	awake = {}
	for _, plant in before do
		plant.awake = false
	end
	for index = 1, math.min(#near, most) do
		local plant = near[index].plant
		plant.awake = true
		table.insert(awake, plant)
	end
	edge = if #near > most then near[most].share else 1
	for _, plant in before do
		if not plant.awake then
			plant.push = Vector3.zero
			plant.part.CFrame = plant.rest
		end
	end
end

local function bodies(eye: Vector3): { Body }
	local found: { Body } = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - eye).Magnitude < BODY_RANGE then
			table.insert(found, { at = root.Position, radius = 1.5 })
		end
	end
	local vehicles = Workspace:FindFirstChild("Vehicles")
	for _, truck in if vehicles then vehicles:GetChildren() else {} do
		if truck:IsA("Model") and (truck:GetPivot().Position - eye).Magnitude < BODY_RANGE then
			local frame, size = truck:GetBoundingBox()
			for _, along in { -0.33, 0, 0.33 } do
				table.insert(found, { at = (frame * CFrame.new(0, 0, size.Z * along)).Position, radius = size.X / 2 })
			end
		end
	end
	return found
end

function WindController.step(dt: number, seconds: number, strength: number, view: CFrame, near: { Body })
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	for _, plant in awake do
		local offset = plant.foot - view.Position
		if offset.Magnitude > BEHIND and offset:Dot(view.LookVector) < 0 then
			continue
		end
		local kind = CityLife.KINDS[plant.kind]
		local fade = math.clamp((edge - offset.Magnitude / kind.range) * 5, 0, 1)
		local push = Vector3.zero
		if kind.push > 0 then
			for _, body in near do
				local by = Breeze.push(plant.kind, plant.foot, plant.width, body.at, body.radius)
				if by.Magnitude > push.Magnitude then
					push = by
				end
			end
			local rate = if push.Magnitude > plant.push.Magnitude then GIVE else RECOVER
			plant.push = plant.push:Lerp(push, math.min(rate * dt, 1))
		end
		local lean = Breeze.lean(plant.kind, seconds, plant.phase, strength) * fade + plant.push
		table.insert(parts, plant.part)
		table.insert(frames, Breeze.turn(plant.rest, plant.foot, lean))
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function WindController.start()
	local district = Workspace:WaitForChild("District", 60)
	if district == nil or district:GetAttribute("Layout") ~= CityLayout.ID then
		return
	end
	local city = Workspace:WaitForChild("City", 60)
	if city == nil then
		return
	end
	city.DescendantAdded:Connect(WindController.add)
	city.DescendantRemoving:Connect(WindController.remove)
	for _, thing in city:GetDescendants() do
		WindController.add(thing)
	end
	local most = if UserInputService.TouchEnabled then CityLife.MOVING_TOUCH else CityLife.MOVING
	local since, sinceLook = 0, math.huge
	RunService.PreRender:Connect(function(dt: number)
		since += dt
		sinceLook += dt
		local camera = Workspace.CurrentCamera
		if since < STEP or camera == nil then
			return
		end
		local now = Workspace:GetServerTimeNow()
		local strength = Breeze.strength(now, Weather.rain(now))
		if sinceLook >= LOOK_INTERVAL then
			sinceLook = 0
			-- Moves the clouds, and the smoke of AirController.
			Workspace.GlobalWind = CityLife.WIND * CityLife.WIND_SPEED * strength
			WindController.look(camera.CFrame.Position, LifeController.cap(most))
		end
		-- People who asked their device for less motion keep only the grass that they walk through.
		WindController.step(
			since,
			now,
			if GuiService.ReducedMotionEnabled then 0 else strength,
			camera.CFrame,
			bodies(camera.CFrame.Position)
		)
		since = 0
	end)
end

return WindController
