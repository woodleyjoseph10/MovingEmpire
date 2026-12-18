--!strict
-- Ambient pedestrians (M5). Each client walks up to Pedestrians.MAX local NPCs back and forth
-- along clear sidewalk runs near its player; nothing is replicated or simulated by the server.
-- They move by tweening an anchored root (no humanoid physics), never collide, stop while a truck
-- is close, and are moved back near the player when left far behind.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Pedestrians = require(ReplicatedStorage.Shared.Config.Pedestrians)

type Walker = {
	model: Model,
	root: BasePart,
	height: number,
	run: { number },
	-- Walking toward the run's second point (true) or its first.
	forward: boolean,
	tween: Tween?,
	walk: AnimationTrack,
	idle: AnimationTrack,
	blocked: boolean,
	-- Standing at a run's end for a moment.
	resting: boolean,
}

local WALK_ANIMATION = "rbxassetid://913402848"
local IDLE_ANIMATION = "rbxassetid://507766388"
local CHECK_INTERVAL = 0.4
local RELOCATE_INTERVAL = 3
-- The default walk cycle matches 16 studs/s at speed 1; slow it to the stroll speed.
local WALK_ANIMATION_SPEED = 0.55

local localPlayer = Players.LocalPlayer
local walkers: { Walker } = {}
local folder: Folder? = nil
local random = Random.new()

local PedestrianController = {}

local function playerPosition(): Vector3?
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function runPoint(run: { number }, second: boolean): Vector3
	return if second
		then Vector3.new(run[3], Pedestrians.GROUND_Y, run[4])
		else Vector3.new(run[1], Pedestrians.GROUND_Y, run[2])
end

-- A random run whose middle is near `around` (any run if none is).
local function pickRun(around: Vector3): { number }
	local near: { { number } } = {}
	for _, run in Pedestrians.RUNS do
		local middle = (runPoint(run, false) + runPoint(run, true)) / 2
		if (middle - around).Magnitude <= Pedestrians.NEAR_DISTANCE then
			table.insert(near, run)
		end
	end
	local pool = if #near > 0 then near else Pedestrians.RUNS
	return pool[random:NextInteger(1, #pool)]
end

local function stand(walker: Walker, position: Vector3, facing: Vector3)
	local feet = position + Vector3.new(0, walker.height, 0)
	local look = Vector3.new(facing.X, feet.Y, facing.Z)
	walker.root.CFrame = if (look - feet).Magnitude > 0.1 then CFrame.lookAt(feet, look) else CFrame.new(feet)
end

local walkOn: (walker: Walker) -> ()

-- Tweens the walker from where it stands to the end of its run it is heading for.
function walkOn(walker: Walker)
	if walker.model.Parent == nil then
		return
	end
	local target = runPoint(walker.run, walker.forward)
	local from = walker.root.Position - Vector3.new(0, walker.height, 0)
	local distance = Vector3.new(target.X - from.X, 0, target.Z - from.Z).Magnitude
	stand(walker, from, target)
	local goal = CFrame.lookAt(
		target + Vector3.new(0, walker.height, 0),
		target + (target - from).Unit * 2 + Vector3.new(0, walker.height, 0)
	)
	local tween = TweenService:Create(
		walker.root,
		TweenInfo.new(math.max(distance / Pedestrians.WALK_SPEED, 0.1), Enum.EasingStyle.Linear),
		{ CFrame = goal }
	)
	walker.tween = tween
	walker.walk:Play(0.2)
	walker.walk:AdjustSpeed(WALK_ANIMATION_SPEED)
	tween.Completed:Connect(function(state: Enum.PlaybackState)
		if state ~= Enum.PlaybackState.Completed or walker.tween ~= tween then
			return
		end
		-- Rest at the end of the run, then turn back.
		walker.walk:Stop(0.3)
		walker.resting = true
		task.delay(random:NextNumber(1.5, 5), function()
			if walker.tween == tween then
				walker.resting = false
				walker.forward = not walker.forward
				walkOn(walker)
			end
		end)
	end)
	if not walker.blocked then
		tween:Play()
	end
end

-- Puts the walker at a random point of a run near `around` and starts it walking.
local function seat(walker: Walker, around: Vector3)
	if walker.tween then
		walker.tween:Cancel()
		walker.tween = nil
	end
	walker.run = pickRun(around)
	walker.forward = random:NextNumber() < 0.5
	walker.resting = false
	local a, b = runPoint(walker.run, false), runPoint(walker.run, true)
	stand(walker, a:Lerp(b, random:NextNumber(0.1, 0.9)), runPoint(walker.run, walker.forward))
	walkOn(walker)
end

local function spawnWalker(template: Model, around: Vector3): Walker?
	local model = template:Clone()
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil then
		model:Destroy()
		return nil
	end
	root.Anchored = true
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	model.Parent = folder
	local walkAnimation = Instance.new("Animation")
	walkAnimation.AnimationId = WALK_ANIMATION
	local idleAnimation = Instance.new("Animation")
	idleAnimation.AnimationId = IDLE_ANIMATION
	local walk = animator:LoadAnimation(walkAnimation)
	walk.Looped = true
	walk.Priority = Enum.AnimationPriority.Movement
	local idle = animator:LoadAnimation(idleAnimation)
	idle.Looped = true
	idle.Priority = Enum.AnimationPriority.Idle
	idle:Play()
	local walker: Walker = {
		model = model,
		root = root,
		height = humanoid.HipHeight + root.Size.Y / 2,
		run = Pedestrians.RUNS[1],
		forward = true,
		tween = nil,
		walk = walk,
		idle = idle,
		blocked = false,
		resting = false,
	}
	seat(walker, around)
	return walker
end

local vehicles: Instance? = nil

-- Stops walkers while a truck is close; they carry on once it has passed.
local function yieldToTrucks()
	local trucks: { Vector3 } = {}
	if vehicles then
		for _, truck in vehicles:GetChildren() do
			if truck:IsA("Model") then
				table.insert(trucks, truck:GetPivot().Position)
			end
		end
	end
	for _, walker in walkers do
		local position = walker.root.Position
		local blocked = false
		for _, truck in trucks do
			if Vector3.new(truck.X - position.X, 0, truck.Z - position.Z).Magnitude < Pedestrians.TRUCK_CLEARANCE then
				blocked = true
				break
			end
		end
		if blocked ~= walker.blocked then
			walker.blocked = blocked
			local tween = walker.tween
			if tween and not walker.resting then
				if blocked then
					tween:Pause()
					walker.walk:Stop(0.2)
				else
					tween:Play()
					walker.walk:Play(0.2)
					walker.walk:AdjustSpeed(WALK_ANIMATION_SPEED)
				end
			end
		end
	end
end

function PedestrianController.start()
	local rigs = ReplicatedStorage:WaitForChild("PedestrianRigs", 60)
	if rigs == nil then
		warn("[PedestrianController] no PedestrianRigs; pedestrians are off")
		return
	end
	local templates: { Model } = {}
	for _, child in rigs:GetChildren() do
		if child:IsA("Model") then
			table.insert(templates, child)
		end
	end
	if #templates == 0 then
		return
	end
	local created = Instance.new("Folder")
	created.Name = "Pedestrians"
	created.Parent = Workspace
	folder = created
	vehicles = Workspace:FindFirstChild("Vehicles")

	local sinceRelocate = 0
	while true do
		task.wait(CHECK_INTERVAL)
		vehicles = vehicles or Workspace:FindFirstChild("Vehicles")
		local around = playerPosition()
		if around then
			-- Add walkers one at a time up to the cap.
			if #walkers < Pedestrians.MAX then
				local walker = spawnWalker(templates[#walkers % #templates + 1], around)
				if walker then
					table.insert(walkers, walker)
				end
			end
			sinceRelocate += CHECK_INTERVAL
			if sinceRelocate >= RELOCATE_INTERVAL then
				sinceRelocate = 0
				for _, walker in walkers do
					if (walker.root.Position - around).Magnitude > Pedestrians.FAR_DISTANCE then
						seat(walker, around)
					end
				end
			end
		end
		yieldToTrucks()
	end
end

return PedestrianController
