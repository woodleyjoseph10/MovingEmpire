--!strict
-- Ambient pedestrians (M5). Each client walks up to Pedestrians.MAX local NPCs back and forth
-- along clear sidewalk runs near its player; nothing is replicated or simulated by the server.
-- They move by tweening an anchored root (no humanoid physics), never collide, stop while a truck
-- is close, and are moved back near the player when left far behind.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityLife = require(ReplicatedStorage.Shared.Config.CityLife)
local Pedestrians = require(ReplicatedStorage.Shared.Config.Pedestrians)
local Weather = require(ReplicatedStorage.Shared.Logic.Weather)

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
	-- When this one may wave again.
	greets: number,
	-- Of the walk it is on; 1 is a stroll.
	pace: number,
	umbrella: Umbrella?,
}
type Umbrella = { parts: { BasePart }, hold: AnimationTrack, open: boolean }

local WALK_ANIMATION = "rbxassetid://913402848"
local IDLE_ANIMATION = "rbxassetid://507766388"
local WAVE_ANIMATION = "rbxassetid://507770239"
-- An arm held out in front, as with a tool.
local HOLD_ANIMATION = "rbxassetid://507768375"
-- They wave at the player who comes this close, once in so many seconds.
local GREET_RANGE, GREET_PAUSE = 11, 40
local CHECK_INTERVAL = 0.4
local RELOCATE_INTERVAL = 3
-- The default walk cycle matches 16 studs/s at speed 1; slow it to the stroll speed.
local WALK_ANIMATION_SPEED = 0.55
local UMBRELLA_COLORS = {
	Color3.fromRGB(70, 92, 132),
	Color3.fromRGB(168, 74, 70),
	Color3.fromRGB(208, 172, 92),
	Color3.fromRGB(84, 122, 104),
}
local STICK_COLOR = Color3.fromRGB(74, 62, 56)
-- One of its eight corner pieces.
local CANOPY = Vector3.new(2, 1.2, 2)
-- Umbrellas open from this much rain.
local WET = 0.2

local localPlayer = Players.LocalPlayer
local walkers: { Walker } = {}
local runs: { { number } } = Pedestrians.RUNS
local folder: Folder? = nil
local random = Random.new()
-- Stays 0 on the old map, where it never rains.
local rain = 0

local PedestrianController = {}

-- How much faster than a stroll people walk in this rain (0 to 1).
function PedestrianController.pace(wet: number): number
	return 1 + (CityLife.HURRY - 1) * wet
end

local function playerPosition(): Vector3?
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function runPoint(run: { number }, second: boolean): Vector3
	local ground = run[5] or Pedestrians.GROUND_Y
	return if second then Vector3.new(run[3], ground, run[4]) else Vector3.new(run[1], ground, run[2])
end

-- A random run whose middle is near `around` (any run if none is).
local function pickRun(around: Vector3): { number }
	local near: { { number } } = {}
	for _, run in runs do
		local middle = (runPoint(run, false) + runPoint(run, true)) / 2
		if (middle - around).Magnitude <= Pedestrians.NEAR_DISTANCE then
			table.insert(near, run)
		end
	end
	local pool = if #near > 0 then near else runs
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
	walker.pace = PedestrianController.pace(rain)
	local tween = TweenService:Create(
		walker.root,
		TweenInfo.new(math.max(distance / (Pedestrians.WALK_SPEED * walker.pace), 0.1), Enum.EasingStyle.Linear),
		{ CFrame = goal }
	)
	walker.tween = tween
	walker.walk:Play(0.2)
	walker.walk:AdjustSpeed(WALK_ANIMATION_SPEED * walker.pace)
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

-- A closed-away umbrella in the right hand; nil for a rig without one.
function PedestrianController.umbrella(model: Model, animator: Animator, color: Color3): Umbrella?
	local hand = model:FindFirstChild("RightHand")
	if hand == nil or not hand:IsA("BasePart") then
		return nil
	end
	local parts: { BasePart } = {}
	local function add(part: BasePart, tint: Color3, size: Vector3, at: CFrame)
		part.Name, part.Size, part.Color = "Umbrella", size, tint
		part.Material, part.Transparency = Enum.Material.SmoothPlastic, 1
		part.Massless, part.CastShadow = true, false
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = hand, part, at
		weld.Parent = part
		part.Parent = model
		table.insert(parts, part)
	end
	-- The held-out hand points forward, so up is its -Z; the stick leans back over the head.
	local up = CFrame.Angles(-math.pi / 2, 0, 0)
	local stick = up * CFrame.Angles(0.3, 0, 0.28)
	add(Instance.new("Part"), STICK_COLOR, Vector3.new(0.14, 3.4, 0.14), stick * CFrame.new(0, 1.3, 0))
	-- Two four-sided roofs, one an eighth of a turn further, make an eight-sided canopy in two shades.
	local top = CFrame.new((stick * CFrame.new(0, 2.7, 0)).Position) * up * CFrame.Angles(0.12, 0, 0.12)
	for corner = 0, 7 do
		local tint = if corner % 2 == 0 then color else color:Lerp(Color3.new(1, 1, 1), 0.14)
		add(
			Instance.new("CornerWedgePart"),
			tint,
			CANOPY,
			top * CFrame.Angles(0, corner * math.pi / 4, 0) * CFrame.new(-CANOPY.X / 2, 0, CANOPY.Z / 2)
		)
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = HOLD_ANIMATION
	local hold = animator:LoadAnimation(animation)
	hold.Looped = true
	-- Over the wave, which uses the same arm.
	hold.Priority = Enum.AnimationPriority.Action2
	return { parts = parts, hold = hold, open = false }
end

local function openUmbrellas(open: boolean)
	for _, walker in walkers do
		local umbrella = walker.umbrella
		if umbrella and umbrella.open ~= open then
			umbrella.open = open
			for _, part in umbrella.parts do
				part.Transparency = if open then 0 else 1
			end
			if open then
				umbrella.hold:Play(0.3)
			else
				umbrella.hold:Stop(0.3)
			end
		end
	end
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
		run = runs[1],
		forward = true,
		tween = nil,
		walk = walk,
		idle = idle,
		blocked = false,
		resting = false,
		greets = 0,
		pace = 1,
	}
	-- Every second one has an umbrella, but whoever walks a dog needs that hand.
	local number = #walkers + 1
	if number % 2 == 1 and not table.find(Pedestrians.DOG_OWNERS, number) then
		local color = UMBRELLA_COLORS[number // 2 % #UMBRELLA_COLORS + 1]
		walker.umbrella = PedestrianController.umbrella(model, animator, color)
	end
	seat(walker, around)
	return walker
end

-- Whether someone with these eyes notices the player.
function PedestrianController.sees(eyes: CFrame, player: Vector3): boolean
	local offset = player - eyes.Position
	return offset.Magnitude < GREET_RANGE and offset:Dot(eyes.LookVector) > 0
end

local function greet(around: Vector3)
	local now = os.clock()
	for _, walker in walkers do
		if now >= walker.greets and PedestrianController.sees(walker.root.CFrame, around) then
			walker.greets = now + GREET_PAUSE
			local humanoid = walker.model:FindFirstChildOfClass("Humanoid")
			local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
			if animator then
				local animation = Instance.new("Animation")
				animation.AnimationId = WAVE_ANIMATION
				local wave = animator:LoadAnimation(animation)
				wave.Looped = false
				wave.Priority = Enum.AnimationPriority.Action
				wave:Play(0.25)
				wave.Ended:Once(function()
					wave:Destroy()
				end)
			end
			return -- one at a time, not a crowd in step
		end
	end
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
					walker.walk:AdjustSpeed(WALK_ANIMATION_SPEED * walker.pace)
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
	local district = Workspace:WaitForChild("District", 60)
	local city = district ~= nil and district:GetAttribute("Layout") == CityLayout.ID
	if city then
		runs = {}
		for _, run in Pedestrians.M8_RUNS do
			-- On the raised sidewalks; the park paths are at ground level.
			table.insert(runs, { run[1], run[2], run[3], run[4], CityLayout.SIDEWALK_TOP })
		end
		table.move(Pedestrians.PARK_RUNS, 1, #Pedestrians.PARK_RUNS, #runs + 1, runs)
	end
	local created = Instance.new("Folder")
	created.Name = "Pedestrians"
	created.Parent = Workspace
	folder = created
	vehicles = Workspace:FindFirstChild("Vehicles")

	local most = if UserInputService.TouchEnabled then Pedestrians.MAX_TOUCH else Pedestrians.MAX
	local sinceRelocate = 0
	while true do
		task.wait(CHECK_INTERVAL)
		if city then
			rain = Weather.rain(Workspace:GetServerTimeNow())
			openUmbrellas(rain > WET)
		end
		vehicles = vehicles or Workspace:FindFirstChild("Vehicles")
		local around = playerPosition()
		if around then
			greet(around)
			-- Add walkers one at a time up to the cap.
			if #walkers < most then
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
