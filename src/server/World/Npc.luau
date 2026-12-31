--!strict
-- Builds the job NPCs (customers and crew): an anchored, non-colliding R15 rig with a speech
-- bubble, an optional nameplate, cap and "!" marker, and the default Roblox R15 animations.
-- NPCs never collide, block raycasts or take part in physics, so they cannot get in the way of
-- trucks, items or prompts. Look: docs/STYLE_GUIDE.md (Characters).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Bonuses = require(ReplicatedStorage.Shared.Logic.Bonuses)
local CollisionGroups = require(script.Parent.CollisionGroups)
local Dress = require(ReplicatedStorage.Shared.Util.Dress)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local Handling = require(ReplicatedStorage.Shared.Logic.Handling)
local WalkPath = require(ReplicatedStorage.Shared.Logic.WalkPath)

export type AnimationName = "idle" | "wave" | "cheer" | "point" | "carry" | "sit" | "walk"

export type Npc = {
	model: Model,
	root: BasePart,
	head: BasePart,
	humanoid: Humanoid,
	bubble: BillboardGui,
	bubbleText: TextLabel,
	marker: BillboardGui,
	tracks: { [AnimationName]: AnimationTrack },
	-- Bumped by every say(); a bubble hides only if no newer line replaced it.
	sayToken: number,
	-- Bumped by every place() and walk(): a newer one ends the walk before it.
	walkToken: number,
	prop: BasePart?,
}

export type Look = {
	skin: Color3,
	shirt: Color3,
	-- Arms; defaults to the shirt colour (crew wear a vest over a navy shirt).
	sleeves: Color3?,
	pants: Color3,
	-- Crew cap colour; nil = no cap.
	cap: Color3?,
}

-- Default R15 animations (the ids in every character's Animate script). "carry" is the
-- arms-forward tool hold, used while wrapping.
local ANIMATION_IDS: { [AnimationName]: string } = {
	idle = "rbxassetid://507766388",
	wave = "rbxassetid://507770239",
	cheer = "rbxassetid://507770677",
	point = "rbxassetid://507770453",
	carry = "rbxassetid://507768375",
	sit = "rbxassetid://2506281703",
	walk = "rbxassetid://913402848",
}

local LOOPED: { [AnimationName]: boolean } = { idle = true, carry = true, sit = true, walk = true }

local BUBBLE_DISTANCE = 70
local NAMEPLATE_DISTANCE = 45
-- The walk cycle matches this many studs per second at speed 1.
local WALK_CYCLE = 16
-- From the seat to the middle of the root part while the sit animation plays.
local SEATED = 1.3

-- Crew uniform (style guide): blue overalls over an orange shirt, a cap in the role's colour.
local BLUE, ORANGE = Color3.fromRGB(48, 72, 184), Color3.fromRGB(207, 113, 45)
local ROLE_COLORS: { [string]: Color3 } = {
	Mover = Color3.fromRGB(90, 200, 120),
	Packer = Color3.fromRGB(255, 140, 30),
	Driver = Color3.fromRGB(70, 150, 255),
	Dispatcher = Color3.fromRGB(255, 200, 60),
}

local Npc = {}

Npc.SKIN_TONES = {
	Color3.fromRGB(255, 220, 177),
	Color3.fromRGB(234, 192, 134),
	Color3.fromRGB(198, 134, 66),
	Color3.fromRGB(141, 85, 36),
	Color3.fromRGB(95, 60, 40),
}

local function folder(): Folder
	local existing = Workspace:FindFirstChild("JobNpcs")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "JobNpcs"
	created.Parent = Workspace
	return created
end

local function billboard(parent: BasePart, name: string, size: UDim2, offset: Vector3, distance: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Size = size
	gui.StudsOffsetWorldSpace = offset
	gui.MaxDistance = distance
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Parent = parent
	return gui
end

local function addCap(head: BasePart, color: Color3, model: Model)
	local crown = Instance.new("Part")
	crown.Name = "Cap"
	crown.Shape = Enum.PartType.Cylinder
	crown.Size = Vector3.new(0.45, head.Size.X * 1.02, head.Size.Z * 1.02)
	crown.Color = color
	crown.Material = Enum.Material.SmoothPlastic
	crown.CFrame = head.CFrame * CFrame.new(0, head.Size.Y * 0.42, 0) * CFrame.Angles(0, 0, math.rad(90))
	local brim = Instance.new("Part")
	brim.Name = "CapBrim"
	brim.Size = Vector3.new(head.Size.X * 0.9, 0.12, 0.6)
	brim.Color = color
	brim.Material = Enum.Material.SmoothPlastic
	brim.CFrame = head.CFrame * CFrame.new(0, head.Size.Y * 0.28, -head.Size.Z / 2 - 0.2)
	for _, part in { crown, brim } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
	end
end

-- Builds an NPC (yields while the rig loads). `title` adds a nameplate line under the name.
function Npc.create(name: string, look: Look, title: string?, titleColor: Color3?): Npc?
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = look.skin
	description.TorsoColor = look.shirt
	description.LeftArmColor = look.sleeves or look.shirt
	description.RightArmColor = look.sleeves or look.shirt
	description.LeftLegColor = look.pants
	description.RightLegColor = look.pants
	local ok, result = pcall(function(): Model
		return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
	end)
	if not ok then
		warn(`[Npc] could not build {name}: {result}`)
		return nil
	end
	local model = result :: Model
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local head = model:FindFirstChild("Head")
	if humanoid == nil or root == nil or not root:IsA("BasePart") or head == nil or not head:IsA("BasePart") then
		model:Destroy()
		return nil
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			part.CollisionGroup = CollisionGroups.NPC
		end
	end
	root.Anchored = true
	if look.cap then
		addCap(head, look.cap, model)
	end

	local bubble = billboard(head, "Bubble", UDim2.fromOffset(260, 70), Vector3.new(0, 2.8, 0), BUBBLE_DISTANCE)
	bubble.Enabled = false
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.fromScale(0.5, 1)
	frame.Size = UDim2.fromOffset(0, 0)
	frame.AutomaticSize = Enum.AutomaticSize.XY
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.Parent = bubble
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(30, 79, 160)
	stroke.Thickness = 2
	stroke.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = frame
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromOffset(0, 0)
	text.AutomaticSize = Enum.AutomaticSize.XY
	text.FontFace = Font.fromEnum(Enum.Font.BuilderSansBold)
	text.TextSize = 17
	text.TextColor3 = Color3.fromRGB(18, 28, 52)
	text.TextWrapped = true
	text.Parent = frame
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(240, 200)
	limit.Parent = text

	local marker = billboard(head, "Marker", UDim2.fromOffset(40, 46), Vector3.new(0, 3.6, 0), BUBBLE_DISTANCE * 2)
	marker.AlwaysOnTop = true
	marker.Enabled = false
	local mark = Instance.new("TextLabel")
	mark.Size = UDim2.fromScale(1, 1)
	mark.BackgroundTransparency = 1
	mark.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	mark.TextScaled = true
	mark.Text = "!"
	mark.TextColor3 = Color3.fromRGB(255, 200, 60)
	mark.TextStrokeTransparency = 0
	mark.TextStrokeColor3 = Color3.fromRGB(80, 50, 0)
	mark.Parent = marker

	if title then
		local plate = billboard(head, "Nameplate", UDim2.fromOffset(160, 36), Vector3.new(0, 2, 0), NAMEPLATE_DISTANCE)
		local nameLabel = Instance.new("TextLabel")
		nameLabel.Size = UDim2.fromScale(1, 0.55)
		nameLabel.BackgroundTransparency = 1
		nameLabel.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
		nameLabel.TextScaled = true
		nameLabel.Text = name
		nameLabel.TextColor3 = Color3.new(1, 1, 1)
		nameLabel.TextStrokeTransparency = 0.3
		nameLabel.Parent = plate
		local titleLabel = Instance.new("TextLabel")
		titleLabel.Position = UDim2.fromScale(0, 0.55)
		titleLabel.Size = UDim2.fromScale(1, 0.45)
		titleLabel.BackgroundTransparency = 1
		titleLabel.FontFace = Font.fromEnum(Enum.Font.BuilderSansExtraBold)
		titleLabel.TextScaled = true
		titleLabel.Text = title
		titleLabel.TextColor3 = titleColor or Color3.fromRGB(255, 200, 60)
		titleLabel.TextStrokeTransparency = 0.3
		titleLabel.Parent = plate
	end

	-- Animations load only on a rig that is in the DataModel.
	model.Parent = folder()
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local tracks = {} :: { [AnimationName]: AnimationTrack }
	for animationName, id in ANIMATION_IDS do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local track = animator:LoadAnimation(animation)
		track.Looped = LOOPED[animationName] == true
		track.Priority = if animationName == "idle"
			then Enum.AnimationPriority.Idle
			elseif animationName == "walk" or animationName == "sit" then Enum.AnimationPriority.Movement
			else Enum.AnimationPriority.Action
		tracks[animationName] = track
	end

	tracks.idle:Play()
	return {
		model = model,
		root = root,
		head = head,
		humanoid = humanoid,
		bubble = bubble,
		bubbleText = text,
		marker = marker,
		tracks = tracks,
		sayToken = 0,
		walkToken = 0,
		prop = nil,
	}
end

-- One of a company's hired crew, in uniform (yields). The same person always looks the same. `worn` is the live table of
-- the owner's looks: read only when the rig is there, so a change meanwhile is not missed.
function Npc.createCrew(employee: Bonuses.EmployeeRecord, owner: Player, worn: { [string]: string }): Npc?
	local sum = 0
	for index = 1, #employee.id do
		sum += string.byte(employee.id, index)
	end
	local roleColor = ROLE_COLORS[employee.role] or ROLE_COLORS.Mover
	local npc = Npc.create(employee.name, {
		skin = Npc.SKIN_TONES[sum % #Npc.SKIN_TONES + 1],
		shirt = BLUE,
		sleeves = ORANGE,
		pants = BLUE,
		cap = roleColor,
	}, employee.role, roleColor)
	if npc then
		npc.model:SetAttribute("Owner", owner.UserId)
		Dress.wear(npc.model, worn)
	end
	return npc
end

local groundParams = RaycastParams.new()
groundParams.RespectCanCollide = true

-- From the ground to the middle of the root part.
function Npc.height(npc: Npc): number
	return npc.humanoid.HipHeight + npc.root.Size.Y / 2
end

local function stopWalk(npc: Npc)
	npc.walkToken += 1
	npc.model:SetAttribute("Walk", nil)
	npc.tracks.walk:Stop(0.2)
end

-- Walks along the points on the ground (yields). The clients move the rig (CrewController); here it jumps to where it
-- got to at the end. False when `goOn` or a newer place()/walk() ended it early.
function Npc.walk(npc: Npc, points: { Vector3 }, speed: number, goOn: () -> boolean): boolean
	local length = WalkPath.length(points)
	if length < 0.1 then
		return true
	end
	stopWalk(npc)
	local token = npc.walkToken
	local up = Vector3.new(0, Npc.height(npc), 0)
	local raised: { Vector3 } = {}
	local sent: { { number } } = {}
	for index, point in points do
		raised[index] = point + up
		sent[index] = { raised[index].X, raised[index].Y, raised[index].Z }
	end
	local at = Workspace:GetServerTimeNow()
	npc.model:SetAttribute("Walk", HttpService:JSONEncode({ points = sent, at = at, speed = speed }))
	npc.tracks.walk:Play(0.2)
	npc.tracks.walk:AdjustSpeed(speed / WALK_CYCLE)
	local arrived = false
	while not arrived and goOn() and npc.walkToken == token do
		task.wait(0.1)
		arrived = (Workspace:GetServerTimeNow() - at) * speed >= length
	end
	if npc.walkToken ~= token or npc.model.Parent == nil then
		return false
	end
	stopWalk(npc)
	npc.root.CFrame = WalkPath.at(raised, (Workspace:GetServerTimeNow() - at) * speed)
	return arrived
end

-- Holds the arms out in front, for work with something that is not a `prop`.
function Npc.pose(npc: Npc, holding: boolean)
	if holding then
		npc.tracks.carry:Play(0.2)
	else
		npc.tracks.carry:Stop(0.2)
	end
end

-- Stands the NPC on the ground below `position`, facing `lookAt`.
function Npc.place(npc: Npc, position: Vector3, lookAt: Vector3)
	groundParams.FilterDescendantsInstances = { folder() }
	local hit = Workspace:Raycast(position + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), groundParams)
	local ground = if hit then hit.Position else position
	local feet = ground + Vector3.new(0, Npc.height(npc), 0)
	local facing = Vector3.new(lookAt.X, feet.Y, lookAt.Z)
	if (facing - feet).Magnitude < 0.1 then
		facing = feet + Vector3.new(0, 0, -1)
	end
	npc.tracks.sit:Stop(0)
	stopWalk(npc)
	npc.model:PivotTo(CFrame.lookAt(feet, facing))
end

-- Seats the NPC: `seat` is the middle of the top of the seat, facing the way it looks.
function Npc.sit(npc: Npc, seat: CFrame)
	npc.model:PivotTo(seat * CFrame.new(0, SEATED, 0))
	npc.tracks.sit:Play(0)
end

function Npc.say(npc: Npc, text: string, seconds: number)
	npc.sayToken += 1
	local token = npc.sayToken
	npc.bubbleText.Text = text
	npc.bubble.Enabled = true
	task.delay(seconds, function()
		if npc.sayToken == token and npc.model.Parent ~= nil then
			npc.bubble.Enabled = false
		end
	end)
end

-- Plays a one-shot gesture over the idle loop.
function Npc.gesture(npc: Npc, animationName: AnimationName)
	local track = npc.tracks[animationName]
	if track then
		track:Play(0.2)
	end
end

-- Holds a copy of `prop`, a cardboard box; nil puts it away. The clients put the hands on it (MotionController).
function Npc.carry(npc: Npc, prop: BasePart?)
	if npc.prop then
		npc.prop:Destroy()
		npc.prop = nil
	end
	if prop == nil then
		return
	end
	local held = prop:Clone()
	held.Name = "HeldBox"
	held.Anchored = false
	held.CanCollide = false
	held.CanQuery = false
	held.CanTouch = false
	held.Massless = true
	local box = Furniture.get("CardboardBox") :: Furniture.FurnitureDefinition
	held.CFrame = npc.root.CFrame * Handling.hold(box, {}).offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = npc.root
	weld.Part1 = held
	weld.Parent = held
	held.Parent = npc.model
	npc.prop = held
end

-- Bobs the "!" marker so it reads as "talk to me".
function Npc.setMarker(npc: Npc, visible: boolean)
	npc.marker.Enabled = visible
	if visible then
		local tween = TweenService:Create(
			npc.marker,
			TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ StudsOffsetWorldSpace = Vector3.new(0, 4.1, 0) }
		)
		tween:Play()
	end
end

return Npc
