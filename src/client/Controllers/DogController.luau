--!strict
-- Dogs on a leash beside some of the walkers (PedestrianController). Local only, built from plain parts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CityLife = require(ReplicatedStorage.Shared.Config.CityLife)
local Pedestrians = require(ReplicatedStorage.Shared.Config.Pedestrians)

-- `stand`: how high the owner's root part is above the ground.
-- `gaze`: how far its head is turned.
type Dog = {
	owner: BasePart,
	stand: number,
	parts: { BasePart },
	last: Vector3,
	stride: number,
	moving: number,
	gaze: number,
}
type Coat = { body: Color3, ears: Color3, collar: Color3 }

local COATS: { Coat } = {
	{
		body = Color3.fromRGB(226, 168, 88),
		ears = Color3.fromRGB(176, 112, 52),
		collar = Color3.fromRGB(214, 62, 62),
	},
	{
		body = Color3.fromRGB(244, 238, 226),
		ears = Color3.fromRGB(104, 70, 50),
		collar = Color3.fromRGB(46, 120, 214),
	},
}
local DARK = Color3.fromRGB(42, 36, 36)
-- Name, size, middle from the ground between the paws; the dog faces -Z.
local PARTS: { { name: string, size: Vector3, at: Vector3 } } = {
	{ name = "Body", size = Vector3.new(1.15, 1.15, 2.3), at = Vector3.new(0, 1.3, 0) },
	{ name = "Head", size = Vector3.new(1.05, 1.05, 1.05), at = Vector3.new(0, 2.2, -1.15) },
	{ name = "Muzzle", size = Vector3.new(0.6, 0.5, 0.75), at = Vector3.new(0, 2.02, -1.7) },
	{ name = "Nose", size = Vector3.new(0.28, 0.22, 0.22), at = Vector3.new(0, 2.16, -2.05) },
	{ name = "Eye", size = Vector3.new(0.17, 0.22, 0.12), at = Vector3.new(-0.27, 2.4, -1.6) },
	{ name = "Eye", size = Vector3.new(0.17, 0.22, 0.12), at = Vector3.new(0.27, 2.4, -1.6) },
	{ name = "Ear", size = Vector3.new(0.28, 0.85, 0.5), at = Vector3.new(-0.56, 2.2, -1.05) },
	{ name = "Ear", size = Vector3.new(0.28, 0.85, 0.5), at = Vector3.new(0.56, 2.2, -1.05) },
	{ name = "Collar", size = Vector3.new(0.95, 0.3, 0.95), at = Vector3.new(0, 1.75, -0.85) },
	{ name = "Leg", size = Vector3.new(0.4, 1.1, 0.42), at = Vector3.new(-0.33, 0.55, -0.72) },
	{ name = "Leg", size = Vector3.new(0.4, 1.1, 0.42), at = Vector3.new(0.33, 0.55, -0.72) },
	{ name = "Leg", size = Vector3.new(0.4, 1.1, 0.42), at = Vector3.new(0.33, 0.55, 0.72) },
	{ name = "Leg", size = Vector3.new(0.4, 1.1, 0.42), at = Vector3.new(-0.33, 0.55, 0.72) },
	{ name = "Tail", size = Vector3.new(0.28, 1, 0.28), at = Vector3.new(0, 1.95, 1.2) },
}
-- Beside the owner's right leg, a little ahead.
local BESIDE = CFrame.new(1.5, 0, -1.3)
-- Radians a leg swings per stud walked.
local STRIDE = 2
local HEAD = { Head = true, Muzzle = true, Nose = true, Eye = true, Ear = true }
local NECK = Vector3.new(0, 1.8, -0.85)
local MOST_TURN = 1.1

local DogController = {}

-- How far a dog standing like this turns its head to the player, in radians; 0 if it does not notice them.
function DogController.gaze(dog: CFrame, player: Vector3): number
	local offset = dog:PointToObjectSpace(player)
	if offset.Magnitude > CityLife.DOG_NOTICE or offset.Z > 0 then
		return 0
	end
	return math.clamp(math.atan2(-offset.X, -offset.Z), -MOST_TURN, MOST_TURN)
end

-- The dog's parts (in the order of PARTS) when it stands at `base`. `stride` moves the legs, `moving` is 0 to 1.
function DogController.frames(base: CFrame, stride: number, moving: number, t: number, gaze: number): { CFrame }
	local frames: { CFrame } = {}
	local look = CFrame.new(NECK) * CFrame.Angles(0, gaze, 0) * CFrame.new(-NECK)
	local glad = if math.abs(gaze) > 0.05 then 2 else 1
	local bounce = CFrame.new(0, math.abs(math.sin(stride)) * 0.1 * moving, 0)
	local leg = 0
	for _, part in PARTS do
		if part.name == "Leg" then
			-- Legs swing from the hip, two and two across.
			leg += 1
			local swing = math.sin(stride) * 0.55 * moving * (if leg % 2 == 0 then -1 else 1)
			local hip = part.at + Vector3.new(0, part.size.Y / 2, 0)
			table.insert(
				frames,
				base * CFrame.new(hip) * CFrame.Angles(swing, 0, 0) * CFrame.new(0, -part.size.Y / 2, 0)
			)
		elseif part.name == "Tail" then
			local wag = math.sin(t * (if moving > 0.5 then 9 else 5) * glad) * 0.5
			local foot = part.at - Vector3.new(0, part.size.Y / 2, 0)
			table.insert(
				frames,
				base * bounce * CFrame.new(foot) * CFrame.Angles(0.5, 0, wag) * CFrame.new(0, part.size.Y / 2, 0)
			)
		elseif HEAD[part.name] then
			table.insert(frames, base * bounce * look * CFrame.new(part.at))
		else
			table.insert(frames, base * bounce * CFrame.new(part.at))
		end
	end
	return frames
end

local function buildDog(model: Model, coat: Coat, parent: Instance): Dog?
	local owner, hand = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChild("RightHand")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if owner == nil or not owner:IsA("BasePart") or hand == nil or humanoid == nil then
		return nil
	end
	local parts: { BasePart } = {}
	for _, shape in PARTS do
		local part = Instance.new("Part")
		part.Name, part.Size = shape.name, shape.size
		part.Color = if shape.name == "Ear"
			then coat.ears
			elseif shape.name == "Collar" then coat.collar
			elseif shape.name == "Nose" or shape.name == "Eye" then DARK
			else coat.body
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored, part.CastShadow = true, shape.name == "Body"
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		local round = Instance.new("SpecialMesh")
		round.MeshType = Enum.MeshType.Sphere
		round.Parent = part
		part.Parent = parent
		table.insert(parts, part)
		if shape.name == "Collar" then
			local from, to = Instance.new("Attachment"), Instance.new("Attachment")
			from.Parent, to.Parent = hand, part
			local leash = Instance.new("Beam")
			leash.Attachment0, leash.Attachment1 = from, to
			leash.Width0, leash.Width1 = 0.1, 0.1
			leash.FaceCamera = true
			leash.Color = ColorSequence.new(coat.collar)
			leash.Parent = part
		end
	end
	local stand = humanoid.HipHeight + owner.Size.Y / 2
	return {
		owner = owner,
		stand = stand,
		parts = parts,
		last = owner.Position,
		stride = 0,
		moving = 0,
		gaze = 0,
	}
end

function DogController.start()
	local walkers = Workspace:WaitForChild("Pedestrians", 120)
	if walkers == nil then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Dogs"
	folder.Parent = Workspace
	local dogs: { Dog } = {}
	local count = 0
	local function add(model: Instance)
		count += 1
		local number = table.find(Pedestrians.DOG_OWNERS, count)
		if number and model:IsA("Model") then
			local dog = buildDog(model, COATS[(number - 1) % #COATS + 1], folder)
			if dog then
				table.insert(dogs, dog)
			end
		end
	end
	for _, model in walkers:GetChildren() do
		add(model)
	end
	walkers.ChildAdded:Connect(add)

	RunService.PreRender:Connect(function(dt: number)
		local parts: { BasePart }, frames: { CFrame } = {}, {}
		local player = Players.LocalPlayer
		local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		for _, dog in dogs do
			local at = dog.owner.Position
			local walked = (at - dog.last).Magnitude
			dog.last = at
			dog.stride += math.min(walked, 1) * STRIDE
			dog.moving += ((if walked > 0.001 then 1 else 0) - dog.moving) * math.min(dt * 8, 1)
			local base = CFrame.new(at.X, at.Y - dog.stand, at.Z) * dog.owner.CFrame.Rotation * BESIDE
			local gaze = if root and root:IsA("BasePart") then DogController.gaze(base, root.Position) else 0
			dog.gaze += (gaze - dog.gaze) * math.min(dt * 6, 1)
			table.move(dog.parts, 1, #dog.parts, #parts + 1, parts)
			local placed = DogController.frames(base, dog.stride, dog.moving, os.clock(), dog.gaze)
			table.move(placed, 1, #placed, #frames + 1, frames)
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

return DogController
