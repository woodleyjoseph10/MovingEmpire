--!strict
-- A flock of pigeons on the paving nearest to you. They peck about, fly up when a person or a truck comes close, and
-- land again once it is quiet. Local only, built from plain parts like the birds of AmbientController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AmbientController = require(script.Parent.AmbientController)
local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityLife = require(ReplicatedStorage.Shared.Config.CityLife)
local LifeController = require(script.Parent.LifeController)
local Sfx = require(script.Parent.Parent.Audio.Sfx)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Weather = require(ReplicatedStorage.Shared.Logic.Weather)

type Bird = { parts: { BasePart }, home: CFrame, seed: number }
type Mood = "Ground" | "Up" | "Away" | "Down"

local RANGE = 170
local LOOK_INTERVAL = 0.2
-- Seconds of a flight, and how long they stay away at least.
local FLIGHT, AWAY = 3.2, 12
local OUT, CLIMB = 13, 12
local SPREAD = 6.5
local BODY, HEAD, WING = Color3.fromRGB(128, 134, 148), Color3.fromRGB(70, 92, 96), Color3.fromRGB(166, 172, 184)

local random = Random.new()

local PigeonController = {}

-- The four parts (body, head, left wing, right wing) of a bird `flown` seconds from its place; 0 is on the ground.
function PigeonController.pose(home: CFrame, seed: number, flown: number, now: number): (CFrame, CFrame, CFrame, CFrame)
	if flown <= 0 then
		-- Pecks in bursts, each bird in its own time.
		local dip = math.max(math.sin(now * 5 + seed * 7), 0) * (if math.sin(now * 0.6 + seed * 3) > 0 then 1 else 0)
		local frame = home * CFrame.Angles(-0.5 * dip, 0, 0)
		return frame,
			frame * CFrame.new(0, 0.42, -0.55),
			frame * CFrame.new(-0.3, 0.05, 0.15),
			frame * CFrame.new(0.3, 0.05, 0.15)
	end
	local late = math.max(flown - (seed % 1) * 0.35, 0)
	local flap = math.sin(now * 26 + seed) * 0.9
	local frame = home
		* CFrame.new(math.sin(late * 2 + seed) * 1.5, CLIMB * late, -OUT * late)
		* CFrame.Angles(0.35, 0, 0)
	return frame,
		frame * CFrame.new(0, 0.2, -0.7),
		frame * CFrame.new(-0.2, 0.2, 0) * CFrame.Angles(0, 0, -flap) * CFrame.new(-0.7, 0, 0) * CFrame.Angles(
			0,
			math.pi / 2,
			0
		),
		frame * CFrame.new(0.2, 0.2, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(0.7, 0, 0) * CFrame.Angles(
			0,
			math.pi / 2,
			0
		)
end

local function newBird(folder: Instance): Bird
	local function part(name: string, size: Vector3, color: Color3): BasePart
		return AmbientController.decoration(name, size, color, folder)
	end
	return {
		parts = {
			part("Pigeon", Vector3.new(0.62, 0.6, 1.25), BODY),
			part("PigeonHead", Vector3.new(0.38, 0.42, 0.44), HEAD),
			part("PigeonWing", Vector3.new(0.14, 0.4, 1.05), WING),
			part("PigeonWing", Vector3.new(0.14, 0.4, 1.05), WING),
		},
		home = CFrame.identity,
		seed = random:NextNumber(0, 10),
	}
end

-- How near the nearest person is to a place, and the nearest truck.
local function company(place: Vector3): (number, number)
	local person, truck = math.huge, math.huge
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			person = math.min(person, (root.Position - place).Magnitude)
		end
	end
	local vehicles = Workspace:FindFirstChild("Vehicles")
	for _, model in if vehicles then vehicles:GetChildren() else {} do
		if model:IsA("Model") then
			truck = math.min(truck, (model:GetPivot().Position - place).Magnitude)
		end
	end
	return person, truck
end

-- The place nearest to a point, if one is in range.
function PigeonController.nearest(point: Vector3): Vector3?
	local best: Vector3?, away = nil, RANGE
	for _, spot in CityLife.PIGEONS do
		local place = Vector3.new(spot[1], spot[3], spot[2])
		local distance = (place - point).Magnitude
		if distance < away then
			best, away = place, distance
		end
	end
	return best
end

function PigeonController.start()
	local district = Workspace:WaitForChild("District", 60)
	if district == nil or district:GetAttribute("Layout") ~= CityLayout.ID then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Pigeons"
	folder.Parent = Workspace
	local flutter = Sfx.create("Pigeons", Sounds.Pigeons, 0.5)
	local most = if UserInputService.TouchEnabled then CityLife.FLOCK_TOUCH else CityLife.FLOCK
	local flock: { Bird } = {}
	local place: Vector3? = nil
	local mood: Mood, flown, waited = "Away", FLIGHT, AWAY
	local since = 0

	local function clear()
		for _, bird in flock do
			for _, part in bird.parts do
				part:Destroy()
			end
		end
		flock = {}
	end

	RunService.PreRender:Connect(function(dt: number)
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		since += dt
		waited += dt
		if since >= LOOK_INTERVAL then
			since = 0
			local eye = camera.CFrame.Position
			-- They only change places while none is in sight.
			if mood == "Away" then
				place = PigeonController.nearest(eye)
			end
			if place then
				local person, truck = company(place)
				if mood == "Away" then
					local calm = person > CityLife.PIGEON_CALM and truck > CityLife.PIGEON_CALM
					if waited >= AWAY and calm and Weather.rain(Workspace:GetServerTimeNow()) == 0 then
						for _ = 1, LifeController.cap(most) do
							local bird = newBird(folder)
							local turn, out = random:NextNumber(0, math.pi * 2), math.sqrt(random:NextNumber()) * SPREAD
							bird.home = CFrame.new(
								place + Vector3.new(math.cos(turn) * out, 0.42, math.sin(turn) * out)
							) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
							table.insert(flock, bird)
						end
						mood = "Down"
					end
				elseif mood ~= "Up" and (person < CityLife.PIGEON_SCARE or truck < CityLife.PIGEON_TRUCK) then
					mood = "Up"
					Sfx.setLevel(flutter, 1 - (place - eye).Magnitude / 80)
					Sfx.play(flutter)
				elseif mood == "Ground" and (place - eye).Magnitude > RANGE then
					mood, flown, waited = "Away", FLIGHT, AWAY
					clear()
				end
			end
		end
		if mood == "Up" then
			flown += dt
			if flown >= FLIGHT then
				mood, flown, waited = "Away", FLIGHT, 0
				clear()
			end
		elseif mood == "Down" then
			flown -= dt
			if flown <= 0 then
				mood, flown = "Ground", 0
			end
		end
		local parts: { BasePart }, frames: { CFrame } = {}, {}
		local now = os.clock()
		for _, bird in flock do
			table.move(bird.parts, 1, 4, #parts + 1, parts)
			table.move({ PigeonController.pose(bird.home, bird.seed, flown, now) }, 1, 4, #frames + 1, frames)
		end
		if #parts > 0 then
			Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return PigeonController
