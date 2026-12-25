--!strict
-- People who do something other than walk: sit on benches, chat, wait for the bus, picnic and play. Local only, like the
-- walkers (PedestrianController). Who may use which piece of the city is in Shared.Config.Pedestrians.SPOTS.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Pedestrians = require(ReplicatedStorage.Shared.Config.Pedestrians)

type Person = {
	model: Model,
	act: string,
	phase: number,
	-- How far the head turns to the other talker, in radians.
	look: number,
	-- Neck and right shoulder: turned by hand on people who sit, because a gesture animation would stand them up.
	neck: Attachment?,
	neckRest: CFrame,
	shoulder: Attachment?,
	shoulderRest: CFrame,
	gestures: { AnimationTrack },
	nextGesture: number,
}
type Group = { piece: BasePart, people: { Person } }

local IDLE = "rbxassetid://507766388"
local SIT = "rbxassetid://2506281703"
local GESTURES: { [string]: { string } } = {
	Talk = { "rbxassetid://507770818", "rbxassetid://507770453" }, -- laugh, point
	Play = { "rbxassetid://507770677", "rbxassetid://507770239" }, -- cheer, wave
}
local CHECK_INTERVAL = 1
local KID_SCALE = 0.65
-- From the seat to the middle of the root part while the sit animation plays.
local SEATED = 1.3

local random = Random.new()

local SpotController = {}

-- Where the root part goes. `base`: the middle of the underside of the piece. `stand` is its height above the feet, `scale` the size of the person.
function SpotController.frame(base: CFrame, place: Pedestrians.Place, stand: number, scale: number): CFrame
	local up = if place.act == "Sit" or place.act == "SitTalk" then SEATED else stand
	return base * CFrame.new(place.x, place.height + up * scale, place.z) * CFrame.Angles(0, math.rad(place.turn), 0)
end

-- How a seated talker holds head and arm at `t`: one talks with an arm up while the other nods, then they swap.
function SpotController.chat(t: number, first: boolean): (CFrame, CFrame)
	local turn = math.sin(t * 0.7) * (if first then 1 else -1)
	local talking = math.clamp(turn * 3, 0, 1)
	local nod = math.sin(t * 5) * 0.08 * (1 - talking)
	return CFrame.Angles(nod, math.sin(t * 1.1) * 0.12, 0),
		CFrame.Angles(talking * (0.9 + math.sin(t * 6) * 0.25), 0, talking * 0.25)
end

-- How far someone at `from` turns the head to look at `to`; a neck stops at 50 degrees.
function SpotController.look(from: CFrame, to: Vector3): number
	local at = from:PointToObjectSpace(to)
	return math.clamp(math.atan2(-at.X, -at.Z), -0.87, 0.87)
end

local function rest(model: Model, joint: string): (Attachment?, CFrame)
	local constraint = model:FindFirstChild(joint, true)
	local attachment = if constraint and constraint:IsA("AnimationConstraint") then constraint.Attachment0 else nil
	return attachment, if attachment then attachment.CFrame else CFrame.identity
end

local function spawnPerson(template: Model, piece: BasePart, place: Pedestrians.Place, parent: Instance): Person?
	local model = template:Clone()
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil then
		model:Destroy()
		return nil
	end
	local stand = humanoid.HipHeight + root.Size.Y / 2
	local scale = if place.kid then KID_SCALE else 1
	model:ScaleTo(scale)
	root.Anchored = true
	root.CFrame = SpotController.frame(piece.CFrame * CFrame.new(0, -piece.Size.Y / 2, 0), place, stand, scale)
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	model.Parent = parent
	local function load(id: string, looped: boolean): AnimationTrack
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local track = animator:LoadAnimation(animation)
		track.Looped = looped
		track.Priority = if looped then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Action
		return track
	end
	load(if place.act == "Sit" or place.act == "SitTalk" then SIT else IDLE, true):Play(0)
	local gestures: { AnimationTrack } = {}
	for _, id in GESTURES[place.act] or {} do
		table.insert(gestures, load(id, false))
	end
	local neck, neckRest = rest(model, "Neck")
	local shoulder, shoulderRest = rest(model, "RightShoulder")
	return {
		model = model,
		act = place.act,
		phase = 0,
		look = 0,
		neck = neck,
		neckRest = neckRest,
		shoulder = shoulder,
		shoulderRest = shoulderRest,
		gestures = gestures,
		nextGesture = os.clock() + random:NextNumber(1, 6),
	}
end

local pieces: { [BasePart]: { { Pedestrians.Place } } } = {}
local groups: { Group } = {}

local function leave(index: number)
	for _, person in groups[index].people do
		person.model:Destroy()
	end
	table.remove(groups, index)
end

local function watchPieces(city: Instance)
	local function add(thing: Instance)
		local spot = Pedestrians.SPOTS[thing.Name]
		if spot and thing:IsA("BasePart") then
			pieces[thing] = spot
		end
	end
	city.DescendantAdded:Connect(add)
	city.DescendantRemoving:Connect(function(thing)
		if thing:IsA("BasePart") and pieces[thing] then
			pieces[thing] = nil
			for index = #groups, 1, -1 do
				if groups[index].piece == thing then
					leave(index)
				end
			end
		end
	end)
	for _, thing in city:GetDescendants() do
		add(thing)
	end
end

-- A piece near the player that nobody uses, and where the player would not see people appear.
local function freePiece(around: Vector3): BasePart?
	local camera = Workspace.CurrentCamera
	local free: { BasePart } = {}
	for piece in pieces do
		local distance = (piece.Position - around).Magnitude
		if distance > Pedestrians.SPOT_NEAR then
			continue
		end
		if camera and distance < Pedestrians.SPOT_SEEN then
			local _, visible = camera:WorldToViewportPoint(piece.Position)
			if visible then
				continue
			end
		end
		local used = false
		for _, group in groups do
			used = used or group.piece == piece
		end
		if not used then
			table.insert(free, piece)
		end
	end
	return if #free > 0 then free[random:NextInteger(1, #free)] else nil
end

function SpotController.start()
	local rigs = ReplicatedStorage:WaitForChild("PedestrianRigs", 60)
	local city = Workspace:WaitForChild("City", 60)
	if rigs == nil or city == nil then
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
	local folder = Instance.new("Folder")
	folder.Name = "SpotPeople"
	folder.Parent = Workspace
	watchPieces(city)

	RunService.PreRender:Connect(function()
		local t = os.clock()
		for _, group in groups do
			for index, person in group.people do
				if person.act == "SitTalk" and person.neck and person.shoulder then
					local head, arm = SpotController.chat(t + person.phase, index == 1)
					person.neck.CFrame = person.neckRest * CFrame.Angles(0, person.look, 0) * head
					person.shoulder.CFrame = person.shoulderRest * arm
				end
			end
		end
	end)

	local most = if UserInputService.TouchEnabled then Pedestrians.SPOT_MAX_TOUCH else Pedestrians.SPOT_MAX
	while true do
		task.wait(CHECK_INTERVAL)
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root == nil or not root:IsA("BasePart") then
			continue
		end
		local people, now = 0, os.clock()
		for index = #groups, 1, -1 do
			local group = groups[index]
			if (group.piece.Position - root.Position).Magnitude > Pedestrians.SPOT_FAR then
				leave(index)
				continue
			end
			people += #group.people
			for _, person in group.people do
				if #person.gestures > 0 and now > person.nextGesture then
					person.nextGesture = now + random:NextNumber(4, 9)
					person.gestures[random:NextInteger(1, #person.gestures)]:Play(0.3)
				end
			end
		end
		local piece = if people < most then freePiece(root.Position) else nil
		if piece then
			local choices = pieces[piece]
			local places = choices[random:NextInteger(1, #choices)]
			if people + #places <= most then
				local group: Group = { piece = piece, people = {} }
				local phase, first = random:NextNumber(0, 20), random:NextInteger(1, #templates)
				for index, place in places do
					local template = templates[(first + index - 2) % #templates + 1]
					local person = spawnPerson(template, piece, place, folder)
					if person then
						person.phase = phase
						table.insert(group.people, person)
					end
				end
				local one, other = group.people[1], group.people[2]
				if one and other then
					one.look = SpotController.look(one.model:GetPivot(), other.model:GetPivot().Position)
					other.look = SpotController.look(other.model:GetPivot(), one.model:GetPivot().Position)
				end
				table.insert(groups, group)
			end
		end
	end
end

return SpotController
