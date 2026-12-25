--!strict
-- Life in the air: leaves that drift down from the trees near you, and now and then a flock of birds overhead.
-- Local only, built from plain parts (nothing to upload).

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

type Leaf = { part: Part, from: Vector3, ground: number, turn: number, age: number }
type Flock = { parts: { BasePart }, from: CFrame, age: number }

local LEAVES, LEAVES_TOUCH = 16, 8
-- Trees between these distances from the camera drop leaves.
local TREE_NEAR, TREE_FAR = 12, 80
local FALL, SWING = 2.4, 1.6
local WIND = Vector3.new(1.1, 0, 0.5)
-- Seconds a leaf lies on the ground.
local REST = 3
local LEAF_COLORS = {
	Color3.fromRGB(122, 190, 62),
	Color3.fromRGB(70, 150, 60),
	Color3.fromRGB(236, 190, 70),
	Color3.fromRGB(230, 140, 60),
}

local BIRDS, BIRDS_TOUCH = 5, 3
local BIRD_COLOR = Color3.fromRGB(58, 66, 92)
-- Above the tallest buildings; they cross the sky from one side to the other.
local HEIGHT, SPAN, BIRD_SPEED = 105, 520, 30
local PAUSE = NumberRange.new(12, 30)

local random = Random.new()

local AmbientController = {}

-- Where a leaf is `age` seconds after it left `from`; it never sinks below `ground`.
function AmbientController.leafAt(from: Vector3, ground: number, turn: number, age: number): CFrame
	local fall = math.max(from.Y - ground, 0) / FALL
	local t = math.min(age, fall)
	local swing = math.sin(t * 1.7 + turn) * SWING
	local at = from + WIND * t + Vector3.new(math.cos(turn), 0, math.sin(turn)) * swing
	local tilt = if age < fall then math.cos(t * 1.7 + turn) * 0.7 else 0
	return CFrame.new(at.X, math.max(from.Y - FALL * t, ground), at.Z)
		* CFrame.Angles(0, turn + t * 0.8, 0)
		* CFrame.Angles(tilt, 0, tilt)
end

-- A leaf's whole life in seconds.
function AmbientController.leafLife(from: Vector3, ground: number): number
	return math.max(from.Y - ground, 0) / FALL + REST
end

-- A small ellipsoid that nothing touches; PigeonController uses it too.
function AmbientController.decoration(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.Color = name, size, color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored, part.CastShadow = true, false
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	local round = Instance.new("SpecialMesh")
	round.MeshType = Enum.MeshType.Sphere
	round.Parent = part
	part.Parent = parent
	return part
end

local trees: { [BasePart]: boolean } = {}

local function watchTrees(city: Instance)
	local function add(thing: Instance)
		if thing:IsA("BasePart") and string.sub(thing.Name, 1, 7) == "ME_Tree" then
			trees[thing] = true
		end
	end
	city.DescendantAdded:Connect(add)
	city.DescendantRemoving:Connect(function(thing)
		if thing:IsA("BasePart") then
			trees[thing] = nil
		end
	end)
	for _, thing in city:GetDescendants() do
		add(thing)
	end
end

local function dropLeaf(leaf: Leaf, near: { BasePart })
	local tree = near[random:NextInteger(1, #near)]
	local size, angle = tree.Size, random:NextNumber(0, math.pi * 2)
	-- Just inside the edge of the crown.
	local out = math.min(size.X, size.Z) * 0.42
	leaf.from = tree.Position + Vector3.new(math.cos(angle) * out, size.Y * 0.1, math.sin(angle) * out)
	leaf.ground = tree.Position.Y - size.Y / 2 + 0.12
	leaf.turn, leaf.age = angle, 0
	leaf.part.Color = LEAF_COLORS[random:NextInteger(1, #LEAF_COLORS)]
end

-- The parts of one bird: body, left wing, right wing.
local function birdFrames(frame: CFrame, flap: number): (CFrame, CFrame, CFrame)
	return frame,
		frame * CFrame.new(-0.3, 0.2, 0) * CFrame.Angles(0, 0, -flap) * CFrame.new(-1.6, 0, 0),
		frame * CFrame.new(0.3, 0.2, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(1.6, 0, 0)
end

function AmbientController.start()
	local folder = Instance.new("Folder")
	folder.Name = "Ambient"
	folder.Parent = Workspace
	local city = Workspace:WaitForChild("City", 60)
	if city then
		watchTrees(city)
	end
	local touch = UserInputService.TouchEnabled
	local leaves: { Leaf } = {}
	local flock: Flock? = nil
	local nextFlock = random:NextNumber(3, PAUSE.Min)
	local near: { BasePart } = {}
	local sinceTrees, sinceLeaf = math.huge, 0

	RunService.PreRender:Connect(function(dt: number)
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local eye = camera.CFrame.Position
		local parts: { BasePart }, frames: { CFrame } = {}, {}

		sinceTrees += dt
		sinceLeaf += dt
		if sinceTrees > 1 then
			sinceTrees = 0
			near = {}
			for tree in trees do
				local away = (tree.Position - eye).Magnitude
				if away > TREE_NEAR and away < TREE_FAR then
					table.insert(near, tree)
				end
			end
		end
		if #near > 0 and sinceLeaf > 0.6 and #leaves < (if touch then LEAVES_TOUCH else LEAVES) then
			sinceLeaf = 0
			local part = AmbientController.decoration("Leaf", Vector3.new(1, 0.1, 0.55), LEAF_COLORS[1], folder)
			local leaf: Leaf = { part = part, from = Vector3.zero, ground = 0, turn = 0, age = 0 }
			dropLeaf(leaf, near)
			table.insert(leaves, leaf)
		end
		for index = #leaves, 1, -1 do
			local leaf = leaves[index]
			leaf.age += dt
			if leaf.age > AmbientController.leafLife(leaf.from, leaf.ground) then
				if #near == 0 then
					leaf.part:Destroy()
					table.remove(leaves, index)
					continue
				end
				dropLeaf(leaf, near)
			end
			table.insert(parts, leaf.part)
			table.insert(frames, AmbientController.leafAt(leaf.from, leaf.ground, leaf.turn, leaf.age))
		end

		if flock == nil then
			nextFlock -= dt
			if nextFlock <= 0 then
				local new: Flock = { parts = {}, from = CFrame.identity, age = 0 }
				local middle = Vector3.new(eye.X, HEIGHT, eye.Z)
				new.from = CFrame.new(middle)
					* CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
					* CFrame.new(random:NextNumber(-60, 60), 0, SPAN / 2)
				for _ = 1, if touch then BIRDS_TOUCH else BIRDS do
					table.insert(
						new.parts,
						AmbientController.decoration("Bird", Vector3.new(0.9, 0.8, 2.6), BIRD_COLOR, folder)
					)
					for _ = 1, 2 do
						table.insert(
							new.parts,
							AmbientController.decoration("Wing", Vector3.new(3.4, 0.16, 1.2), BIRD_COLOR, folder)
						)
					end
				end
				flock = new
			end
		end
		local flying = flock
		if flying then
			flying.age += dt
			for bird = 1, #flying.parts // 3 do
				-- A loose V behind the first one.
				local row = bird // 2
				local side = if bird % 2 == 0 then -1 else 1
				local lift = math.sin(flying.age * 0.9 + bird) * 1.5
				local frame = flying.from * CFrame.new(side * row * 7, lift, row * 6 - BIRD_SPEED * flying.age)
				local flap = math.sin(flying.age * 9 + bird * 1.3) * 0.6 + 0.1
				local body, left, right = birdFrames(frame, flap)
				local first = bird * 3 - 2
				table.move(flying.parts, first, first + 2, #parts + 1, parts)
				table.move({ body, left, right }, 1, 3, #frames + 1, frames)
			end
			if flying.age * BIRD_SPEED > SPAN then
				for _, part in flying.parts do
					part:Destroy()
				end
				flock = nil
				nextFlock = random:NextNumber(PAUSE.Min, PAUSE.Max)
				return
			end
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

return AmbientController
