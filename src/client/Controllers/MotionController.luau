--!strict
-- Small movements that give the work weight: whoever carries something holds it with both hands (Shared.Util.CarryPose)
-- and it sways (players and crew, on every screen), dust puffs up where
-- furniture is put down, what falls off a truck tumbles onto the road, and the back of your truck glows when the next step is there. Display only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CarryPose = require(ReplicatedStorage.Shared.Util.CarryPose)
local ContractLogic = require(ReplicatedStorage.Shared.Logic.ContractLogic)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local Handling = require(ReplicatedStorage.Shared.Logic.Handling)
local StateController = require(script.Parent.StateController)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Widgets = require(script.Parent.Parent.UI.Widgets)

type Carried = { hold: CFrame, walked: number, pace: number, age: number, letGo: () -> () }

-- The walking speed at which an item sways fully, and how fast the sway starts and stops (per second).
local FULL_PACE, PACE_RATE = 5, 5
local DUST_RANGE = 120
local DUST_COUNT: { [Furniture.Size]: number } = { Small = 16, Medium = 32, Large = 48 }
local DUST = Color3.fromRGB(226, 214, 192)
-- Seconds per pulse of the glow, and its transparency at most and at least.
local PULSE, FAINT, BRIGHT = 1.4, 0.85, 0.55

local MotionController = {}

local function sizeOf(item: Instance): Furniture.Size
	local size = item:GetAttribute("Size")
	return if size == "Medium" or size == "Large" then size else "Small"
end

local carried: { [Weld]: Carried } = {}
-- What the crew on a lot stand with (Server.World.Npc), and what lets go of it.
local props: { [BasePart]: () -> () } = {}

-- The hands of the carrier on the item, as Handling says.
local function grab(item: Instance, root: BasePart, carrier: BasePart): () -> ()
	local id = item:GetAttribute("FurnitureId")
	local definition = if type(id) == "string" then Furniture.get(id) else nil
	if definition == nil or carrier.Parent == nil then
		return function() end
	end
	local tool = definition.tool
	local owned: { [string]: boolean } = {}
	if tool and item:FindFirstChild("CarryTool") then
		owned[tool] = true
	end
	return CarryPose.start(carrier.Parent, root, Handling.hold(definition, owned))
end

local function poseProps()
	local people = Workspace:FindFirstChild("JobNpcs")
	for _, person in if people then people:GetChildren() else {} do
		local prop = person:FindFirstChild("HeldBox")
		if prop and prop:IsA("BasePart") and props[prop] == nil then
			local box = Furniture.get("CardboardBox") :: Furniture.FurnitureDefinition
			props[prop] = CarryPose.start(person, prop, Handling.hold(box, {}))
		end
	end
	for prop, letGo in props do
		if prop.Parent == nil then
			letGo()
			props[prop] = nil
		end
	end
end

local function sway(dt: number)
	local folder = Workspace:FindFirstChild("Furniture")
	local held: { [Weld]: boolean } = {}
	for _, item in if folder then folder:GetChildren() else {} do
		local root = item:GetAttribute("ItemState") == "Carried" and item:FindFirstChild("Root")
		local weld = root and root:FindFirstChild("CarryWeld")
		local carrier = weld and weld:IsA("Weld") and weld.Part0
		if not (weld and weld:IsA("Weld") and carrier) then
			continue
		end
		held[weld] = true
		local state = carried[weld]
		if state == nil then
			state = {
				hold = weld.C0,
				walked = 0,
				pace = 0,
				age = 0,
				letGo = grab(item, root :: BasePart, carrier),
			}
			carried[weld] = state
		end
		local velocity = carrier.AssemblyLinearVelocity
		local speed = Vector2.new(velocity.X, velocity.Z).Magnitude
		state.age += dt
		state.walked += speed * dt
		state.pace += (math.min(speed / FULL_PACE, 1) - state.pace) * math.min(PACE_RATE * dt, 1)
		weld.C0 = state.hold
			* Handling.sway(sizeOf(item), item:FindFirstChild("CarryTool") ~= nil, state.walked, state.pace, state.age)
	end
	for weld, state in carried do
		if not held[weld] then
			state.letGo()
			carried[weld] = nil
		end
	end
end

-- A low ring of dust round the foot of an item.
function MotionController.puff(root: BasePart, size: Furniture.Size, parent: Instance)
	local ground = Instance.new("Part")
	ground.Name = "Dust"
	ground.Anchored, ground.Transparency = true, 1
	ground.CanCollide, ground.CanQuery, ground.CanTouch, ground.CastShadow = false, false, false, false
	ground.Size = Vector3.new(root.Size.X + 0.6, 0.2, root.Size.Z + 0.6)
	ground.CFrame = root.CFrame * CFrame.new(0, 0.2 - root.Size.Y / 2, 0)
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Front, Enum.NormalId.Back } do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Color = ColorSequence.new(DUST)
		emitter.Size = NumberSequence.new(1.2, 3)
		emitter.Transparency = NumberSequence.new(0.1, 1)
		emitter.Lifetime = NumberRange.new(0.5, 0.9)
		emitter.Speed = NumberRange.new(3, 6)
		emitter.SpreadAngle = Vector2.new(25, 25)
		emitter.Rotation, emitter.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-60, 60)
		emitter.Acceleration, emitter.Drag = Vector3.new(0, 1.5, 0), 4
		emitter.EmissionDirection = face
		emitter.LightInfluence = 1
		emitter.Enabled = false
		emitter.Parent = ground
	end
	ground.Parent = parent
	for _, emitter in ground:GetChildren() do
		(emitter :: ParticleEmitter):Emit(DUST_COUNT[size] // 4)
	end
	task.delay(1.2, function()
		ground:Destroy()
	end)
end

-- From the height of a cargo floor to the road, with one small bounce.
local FALL_SECONDS, FALL_HEIGHT, BOUNCE = 0.45, 3.2, 0.7

-- How high above its place on the road an item is, `age` seconds after it left the truck; nil once it lies still.
function MotionController.fall(age: number): number?
	if age < FALL_SECONDS then
		return FALL_HEIGHT * (1 - (age / FALL_SECONDS) ^ 2)
	end
	local bounce = (age - FALL_SECONDS) / (FALL_SECONDS * 0.7)
	return if bounce < 1 then BOUNCE * 4 * bounce * (1 - bounce) else nil
end

local function tumble(item: Model)
	local rest = item:GetPivot()
	local age = 0
	while item.Parent and item:GetAttribute("ItemState") == "Dropped" do
		local height = MotionController.fall(age)
		if height == nil then
			break
		end
		item:PivotTo(rest * CFrame.new(0, height, 0) * CFrame.Angles(height * 0.35, 0, height * 0.12))
		age += RunService.PreRender:Wait()
	end
	-- Somebody may have picked it up in the middle of it: then its place is no longer ours to set.
	if item.Parent and item:GetAttribute("ItemState") == "Dropped" then
		item:PivotTo(rest)
	end
end

local function watchItem(item: Instance, folder: Folder)
	local before = item:GetAttribute("ItemState")
	item:GetAttributeChangedSignal("ItemState"):Connect(function()
		local now = item:GetAttribute("ItemState")
		local fell = before == "Loaded" and now == "Dropped"
		local putDown = before == "Carried" and (now == "Dropped" or now == "Delivered")
		before = now
		if not putDown and not fell then
			return
		end
		task.wait() -- its new place may arrive just after the attribute
		if fell and item:IsA("Model") then
			tumble(item)
		end
		local root, camera = item:FindFirstChild("Root"), Workspace.CurrentCamera
		if root and root:IsA("BasePart") and camera then
			if (root.Position - camera.CFrame.Position).Magnitude < DUST_RANGE then
				MotionController.puff(root, sizeOf(item), folder)
			end
		end
	end)
end

-- A soft pane across the back of a truck.
function MotionController.glow(truck: Instance, parent: Instance): BoxHandleAdornment?
	local chassis = truck:FindFirstChild("Chassis")
	local tailgate = chassis and chassis:FindFirstChild("Tailgate")
	local id = truck:GetAttribute("VehicleId")
	local vehicle = if type(id) == "string" then Vehicles.get(id) else nil
	if not (chassis and chassis:IsA("BasePart") and tailgate and tailgate:IsA("Attachment") and vehicle) then
		return nil
	end
	local height = vehicle.cargo.stack * 2
	-- You stand at the attachment, a step behind the truck; the pane belongs on its rear edge.
	local body = truck:FindFirstChild("Body")
	local rear = tailgate.Position.Z
	if body and body:IsA("BasePart") then
		rear = chassis.CFrame:PointToObjectSpace(body.Position).Z + body.Size.Z / 2 + 0.15
	end
	local pane = Instance.new("BoxHandleAdornment")
	pane.Name = "TailgateGlow"
	pane.Adornee = chassis
	pane.Color3 = Widgets.COLORS.gold
	pane.Size = Vector3.new(vehicle.cargo.width, height, 0.1)
	-- The attachment is a stud above the cargo floor.
	pane.CFrame = CFrame.new(0, tailgate.Position.Y + height / 2 - 1, rear)
	pane.Transparency = FAINT
	pane.Parent = parent
	return pane
end

local pane: BoxHandleAdornment? = nil

local function pulse(folder: Folder)
	local state = StateController.get()
	local job = state and state.contracts.active
	local wanted: Instance? = nil
	if job and ContractLogic.tailgateNext(job.state, job.carrying, job.loaded) then
		local vehicles = Workspace:FindFirstChild("Vehicles")
		for _, truck in if vehicles then vehicles:GetChildren() else {} do
			if truck:GetAttribute("TruckId") == job.truckId then
				wanted = truck:FindFirstChild("Chassis")
			end
		end
	end
	if pane and pane.Adornee ~= wanted then
		pane:Destroy()
		pane = nil
	end
	if wanted and pane == nil then
		pane = MotionController.glow(wanted.Parent :: Instance, folder)
	end
	if pane then
		local wave = (1 - math.cos(os.clock() / PULSE * math.pi * 2)) / 2
		pane.Transparency = FAINT + (BRIGHT - FAINT) * wave
	end
end

function MotionController.start()
	local folder = Instance.new("Folder")
	folder.Name = "Motion"
	folder.Parent = Workspace
	RunService.PreRender:Connect(function(dt: number)
		sway(dt)
		poseProps()
		pulse(folder)
	end)
	local furniture = Workspace:WaitForChild("Furniture")
	furniture.ChildAdded:Connect(function(item)
		watchItem(item, folder)
	end)
	for _, item in furniture:GetChildren() do
		watchItem(item, folder)
	end
end

return MotionController
