--!strict
-- Spawns and despawns trucks, decides who may drive them, and keeps their movement honest.
--
-- Driving model: the truck slides on a frictionless skid and is moved by a LinearVelocity
-- (plane mode: no sideways drift, gravity free) and an AngularVelocity (yaw only; pitch and
-- roll held at zero so it cannot flip). The authorized driver gets network ownership and
-- their client sets the constraint targets (VehicleController). The server's own targets
-- stay zero, so a truck nobody drives holds still. The server checks the way it made every
-- SANITY_INTERVAL and resets trucks that move impossibly (Logic.MoveBudget).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local BayOccupancy = require(script.Parent.Parent.Logic.BayOccupancy)
local CargoLayout = require(ReplicatedStorage.Shared.Logic.CargoLayout)
local CollisionGroups = require(script.Parent.Parent.World.CollisionGroups)
local Janitor = require(ReplicatedStorage.Shared.Util.Janitor)
local MoveBudget = require(script.Parent.Parent.Logic.MoveBudget)
local Seating = require(ReplicatedStorage.Shared.Logic.Seating)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local TruckDoor = require(ReplicatedStorage.Shared.Util.TruckDoor)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

export type Truck = {
	id: string,
	definition: Vehicles.VehicleDefinition,
	-- Top speed / acceleration multiplier from company bonuses (1 = the definition's numbers).
	speedMultiplier: number,
	ownerUserId: number,
	-- The job it is working on, if any: the truck outlives its jobs (FleetSystem).
	contractId: string?,
	model: Model,
	chassis: BasePart,
	seat: VehicleSeat,
	-- Cargo floor (cells) and its front-centre point on the bed; loaded items sit relative to it.
	cargo: CargoLayout.Spec,
	cargoOrigin: Attachment,
	-- Just behind the rear of the cargo floor: where players load and unload.
	tailgate: Attachment,
	-- The roll-up door at the back. Driving with it open loses the load (SpillSystem).
	doorOpen: boolean,
	spawnPart: BasePart,
	-- The bays of its owner's lot: it is put back in one of these.
	bays: { BasePart },
	lastGoodCFrame: CFrame,
	-- How far it may have moved by the next check (Logic.MoveBudget).
	moveBudget: number,
	-- While os.clock() is below this, the server holds the truck after a reset.
	heldUntil: number,
	driver: Player?,
	janitor: Janitor.Janitor,
}

local SANITY_INTERVAL = 0.5
local SPEED_TOLERANCE = 1.6
-- After a reset the server keeps network ownership this long, so the driver's in-flight
-- physics updates cannot move the truck back (which would trigger another reset).
local RESET_HOLD_SECONDS = 1
local FALL_LIMIT_Y = -50
-- Ball skids under the chassis corners (V-1). The flat chassis settles a few hundredths of a
-- stud into the ground under its weight, and pitch and roll are held steady, so its edge caught
-- on the seam between any two ground parts, even flush ones. The skids hold the chassis
-- SKID_DROP above the ground and their curved faces ride over seams and small steps.
local SKID_DIAMETER = 1.2
local SKID_DROP = 0.15
local SKID_INSET_X = 0.65
local SKID_INSET_Z = 0.8
-- Top of the template's bed (Frame) above the chassis centre, before scaling.
local CARGO_FLOOR_Y = 1.5

local trucks: { [string]: Truck } = {}
local occupiedSpawns: { [BasePart]: string } = {}
local vehiclesFolder: Folder? = nil

local VehicleSystem = {
	-- (truck, player) when someone not allowed to drive is removed from the seat.
	AccessDenied = Signal.new() :: Signal.Signal<Truck, Player>,
	-- (player) when they take the driver's seat of their truck.
	DriverSeated = Signal.new() :: Signal.Signal<Player>,
}

local function getVehiclesFolder(): Folder
	local folder = vehiclesFolder
	if folder == nil or folder.Parent == nil then
		local newFolder = Instance.new("Folder")
		newFolder.Name = "Vehicles"
		newFolder.Parent = Workspace
		vehiclesFolder = newFolder
		return newFolder
	end
	return folder
end

-- Who may drive a truck. M1: only its owner. Crews (M4) extend this.
function VehicleSystem.canDrive(player: Player, truck: Truck): boolean
	return player.UserId == truck.ownerUserId
end

function VehicleSystem.get(id: string): Truck?
	return trucks[id]
end

-- Every spawned truck (read-only use: Studio test probe).
function VehicleSystem.listAll(): { Truck }
	local result: { Truck } = {}
	for _, truck in trucks do
		table.insert(result, truck)
	end
	return result
end

-- A truck without a driver stands (setDriver stops it). Its own number can't be trusted then: somebody who walks against it
-- makes the server read up to 27 studs/s, and the load fell out of a parked truck.
function VehicleSystem.getSpeed(truck: Truck): number
	return if truck.driver == nil then 0 else truck.chassis.AssemblyLinearVelocity.Magnitude
end

function VehicleSystem.isStationary(truck: Truck): boolean
	return VehicleSystem.getSpeed(truck) <= Vehicles.STATIONARY_SPEED
end

function VehicleSystem.getPosition(truck: Truck): Vector3
	return truck.chassis.Position
end

local function ejectOccupant(seat: VehicleSeat)
	local humanoid = seat.Occupant
	if humanoid then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		humanoid.Sit = false
		humanoid.Jump = true
	end
end

local function stopTruck(truck: Truck)
	truck.chassis.AssemblyLinearVelocity = Vector3.zero
	truck.chassis.AssemblyAngularVelocity = Vector3.zero
end

local function setDriver(truck: Truck, player: Player?)
	truck.driver = player
	truck.model:SetAttribute("DriverUserId", if player then player.UserId else nil)
	local ok, err = pcall(function()
		truck.chassis:SetNetworkOwner(player)
	end)
	if not ok then
		warn(`[VehicleSystem] could not set network owner: {err}`)
	end
	if player == nil then
		stopTruck(truck)
	end
end

-- Hands the truck back to its seated driver once a reset hold is over.
local function releaseHold(truck: Truck)
	if trucks[truck.id] ~= truck or os.clock() < truck.heldUntil then
		return
	end
	local driver = truck.driver
	if driver and truck.seat.Occupant ~= nil then
		setDriver(truck, driver)
	end
end

-- Puts a character that just left the seat beside the driver's door, so nobody ends up
-- stuck inside the cab.
local function placeOutside(truck: Truck, player: Player)
	local character = player.Character
	if character == nil then
		return
	end
	-- The seat faces -Z, so the driver's door (left) is -X in the seat's space.
	local exit = truck.seat.CFrame * CFrame.new(-4.5, 1.5, 0)
	task.defer(function()
		if character.Parent ~= nil and trucks[truck.id] == truck then
			character:PivotTo(CFrame.lookAlong(exit.Position, truck.seat.CFrame.LookVector))
		end
	end)
end

local function onOccupantChanged(truck: Truck)
	local humanoid = truck.seat.Occupant
	if humanoid == nil then
		local previous = truck.driver
		setDriver(truck, nil)
		if previous then
			placeOutside(truck, previous)
		end
		return
	end
	local character = humanoid.Parent
	local player = if character and character:IsA("Model") then Players:GetPlayerFromCharacter(character) else nil
	-- Deferred: Roblox is still attaching the SeatWeld here, and can't be stopped until it has.
	if player == nil or not VehicleSystem.canDrive(player, truck) then
		task.defer(ejectOccupant, truck.seat)
		if player then
			VehicleSystem.AccessDenied:Fire(truck, player)
		end
		return
	end
	if player:GetAttribute("CarryingItemId") ~= nil then
		-- Carrying restriction: hands must be free to drive.
		task.defer(ejectOccupant, truck.seat)
		VehicleSystem.AccessDenied:Fire(truck, player)
		return
	end
	setDriver(truck, player)
	VehicleSystem.DriverSeated:Fire(player)
end

-- Adds the four frictionless, massless ball skids (see SKID_DIAMETER). Called on the template
-- clone before placement, so the spawn height already includes them; rig() welds them and
-- attachBody() hides them with the other template parts.
local function addSkids(model: Model, chassis: BasePart)
	local half = chassis.Size / 2
	local radius = SKID_DIAMETER / 2
	local y = -half.Y - SKID_DROP + radius
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local skid = Instance.new("Part")
			skid.Name = "Skid"
			skid.Shape = Enum.PartType.Ball
			skid.Size = Vector3.one * SKID_DIAMETER
			skid.CFrame = chassis.CFrame * CFrame.new(sx * (half.X - SKID_INSET_X), y, sz * (half.Z - SKID_INSET_Z))
			skid.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1)
			skid.Massless = true
			skid.CanTouch = false
			skid.CastShadow = false
			skid.Parent = model
		end
	end
end

-- The cargo origin (front centre of the cargo floor) and tailgate attachments, placed in the
-- template's unscaled coordinates so model:ScaleTo moves them with the truck.
local function buildCargoPoints(chassis: BasePart, definition: Vehicles.VehicleDefinition): (Attachment, Attachment)
	local scale = definition.scale
	local cargo = definition.cargo
	local origin = Instance.new("Attachment")
	origin.Name = "CargoOrigin"
	origin.Position = Vector3.new(0, CARGO_FLOOR_Y, cargo.front / scale)
	origin.Parent = chassis
	local tailgate = Instance.new("Attachment")
	tailgate.Name = "Tailgate"
	tailgate.Position = Vector3.new(0, CARGO_FLOOR_Y + 1, (cargo.front + cargo.length + 1.5) / scale)
	tailgate.Parent = chassis
	return origin, tailgate
end

-- Welds every part to the chassis and adds the drive constraints (server targets = 0).
local function rig(model: Model, chassis: BasePart)
	local mass = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CollisionGroup = CollisionGroups.TRUCK
			if not part.Massless then
				mass += part:GetMass()
			end
			if part ~= chassis then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = chassis
				weld.Part1 = part
				weld.Parent = part
			end
		end
	end

	-- With RelativeTo = Attachment0, plane mode drives along the attachment's own X axis
	-- (PlaneVelocity.X) and Y axis (PlaneVelocity.Y). Point X forward (-Z) and Y right (+X).
	local attachment = Instance.new("Attachment")
	attachment.Name = "DriveAttachment"
	attachment.CFrame = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, -1), Vector3.new(1, 0, 0))
	attachment.Parent = chassis

	-- The chassis is a frictionless skid: the drive constraints alone decide how it moves.
	chassis.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1)

	local linear = Instance.new("LinearVelocity")
	linear.Name = "Drive"
	linear.Attachment0 = attachment
	linear.RelativeTo = Enum.ActuatorRelativeTo.Attachment0
	linear.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	linear.PlaneVelocity = Vector2.zero
	linear.MaxForce = mass * 60
	linear.Parent = chassis

	local angular = Instance.new("AngularVelocity")
	angular.Name = "Steer"
	angular.Attachment0 = attachment
	angular.RelativeTo = Enum.ActuatorRelativeTo.World
	angular.AngularVelocity = Vector3.zero
	angular.MaxTorque = mass * 2000
	angular.Parent = chassis
end

-- The mesh of a truck from ServerStorage.AssetLibrary.VehicleBodies, at its size on the road. It never collides.
local function newBody(definition: Vehicles.VehicleDefinition): BasePart?
	local bodyName = definition.body
	if bodyName == nil then
		return nil
	end
	local library = ServerStorage:FindFirstChild("AssetLibrary")
	local bodies = library and library:FindFirstChild("VehicleBodies")
	local source = bodies and bodies:FindFirstChild(bodyName)
	if source == nil or not source:IsA("BasePart") then
		warn(`[VehicleSystem] body {bodyName} not found`)
		return nil
	end
	local body = source:Clone()
	body.Name = "Body"
	body:SetAttribute("Vehicle", definition.id) -- Shared.Util.Brand puts the company logo on it
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Size *= definition.scale * (definition.bodyScale or 1)
	return body
end

-- A truck of the company that nobody drives now: it only stands in the bay, on its wheels. Nil without its mesh.
function VehicleSystem.buildParked(definition: Vehicles.VehicleDefinition, bay: BasePart): Model?
	local body = newBody(definition)
	if body == nil then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = definition.id
	local offset = definition.bodyOffset or CFrame.identity
	body.Anchored = true
	body.CFrame = bay.CFrame * CFrame.new(0, (body.Size.Y - bay.Size.Y) / 2, 0) * offset.Rotation
	body.Parent = model
	local solid = Instance.new("Part")
	solid.Name = "Collision"
	solid.Anchored = true
	solid.CanTouch = false
	solid.Transparency = 1
	solid.Size = body.Size
	solid.CFrame = body.CFrame
	solid.Parent = model
	if definition.door then
		TruckDoor.build(body, definition.door)
	end
	return model
end

-- Welds the body (see Vehicles config) to the chassis after rig(). It is massless, so driving and cargo
-- physics stay those of the template's parts, which are hidden only once the body is in place.
-- Without the mesh the template keeps its own look.
local function attachBody(model: Model, chassis: BasePart, definition: Vehicles.VehicleDefinition, scale: number)
	local body = newBody(definition)
	if body == nil then
		return
	end
	body.Anchored = false
	body.Massless = true
	local offset = definition.bodyOffset or CFrame.identity
	body.CFrame = chassis.CFrame * (offset - offset.Position + offset.Position * scale)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = chassis
	weld.Part1 = body
	weld.Parent = body
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Transparency = 1
		end
	end
	body.Parent = model
	if definition.door then
		TruckDoor.build(body, definition.door)
	end
end

export type SpawnOptions = {
	vehicleId: string,
	-- Cargo floor with the company's stacking upgrades (Shared.Logic.Business.truckCargo).
	cargo: CargoLayout.Spec,
	speedMultiplier: number,
}

-- Spawns the owner's chosen truck at a free one of `spawns`, the bays of their lot.
function VehicleSystem.spawnTruck(owner: Player, spawns: { BasePart }, options: SpawnOptions): (Truck?, string?)
	local definition = Vehicles.get(options.vehicleId)
	if definition == nil then
		return nil, `no vehicle definition {options.vehicleId}`
	end
	local speedMultiplier = math.clamp(options.speedMultiplier, 1, 2)
	-- A bay needs no active truck assigned to it AND nothing physically parked in it (another
	-- player's truck can be left in a bay whose own truck is gone). Characters never block.
	local characters: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	local spawnPart = BayOccupancy.choose(spawns, function(bay: BasePart): boolean
		return occupiedSpawns[bay] ~= nil
	end, function(bay: BasePart): boolean
		return BayOccupancy.isBlocked(bay, characters)
	end)
	if spawnPart == nil then
		return nil, "every parking spot is taken or blocked"
	end
	local templates = ServerStorage:FindFirstChild("Templates")
	local template = templates and templates:FindFirstChild(definition.template)
	if template == nil or not template:IsA("Model") then
		return nil, `missing template ServerStorage.Templates.{definition.template}`
	end

	local model = template:Clone()
	local chassis = model:FindFirstChild("Chassis")
	local seat = model:FindFirstChildWhichIsA("VehicleSeat", true)
	if chassis == nil or not chassis:IsA("BasePart") or seat == nil then
		model:Destroy()
		return nil, "truck template needs a Chassis part and a VehicleSeat"
	end
	for _, child in chassis:GetChildren() do
		if child:IsA("Attachment") and string.match(child.Name, "^Slot%d+$") then
			child:Destroy()
		end
	end
	local cargoOrigin, tailgate = buildCargoPoints(chassis, definition)

	local id = HttpService:GenerateGUID(false)
	model.Name = `Truck_{owner.Name}`
	model.PrimaryPart = chassis
	-- The owner always has their truck loaded, so the arrow back to it works from anywhere.
	model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	model:AddPersistentPlayer(owner)
	model:SetAttribute("TruckId", id)
	model:SetAttribute("OwnerUserId", owner.UserId)
	model:SetAttribute("VehicleId", definition.id)
	model:SetAttribute("SpeedMultiplier", speedMultiplier)

	-- Place on the spot (spot part's bottom face = ground) before unanchoring.
	-- The template is authored upright, so its bounding box bottom is the ground contact.
	local groundCFrame = spawnPart.CFrame * CFrame.new(0, -spawnPart.Size.Y / 2, 0)
	addSkids(model, chassis)
	if definition.scale ~= 1 then
		model:ScaleTo(definition.scale)
	end
	local boxCFrame, boxSize = model:GetBoundingBox()
	local chassisHeight = chassis.Position.Y - (boxCFrame.Position.Y - boxSize.Y / 2)
	model:PivotTo(groundCFrame * CFrame.new(0, chassisHeight + 0.05, 0))
	rig(model, chassis)
	attachBody(model, chassis, definition, definition.scale)
	model.Parent = getVehiclesFolder()

	local truck: Truck = {
		id = id,
		definition = definition,
		speedMultiplier = speedMultiplier,
		ownerUserId = owner.UserId,
		contractId = nil,
		model = model,
		chassis = chassis,
		seat = seat,
		cargo = options.cargo,
		cargoOrigin = cargoOrigin,
		tailgate = tailgate,
		doorOpen = false,
		spawnPart = spawnPart,
		bays = spawns,
		lastGoodCFrame = chassis.CFrame,
		moveBudget = 0,
		heldUntil = 0,
		driver = nil,
		janitor = Janitor.new(),
	}
	trucks[id] = truck
	occupiedSpawns[spawnPart] = id

	seat.CanTouch = false -- only the prompt seats anyone; bumping into the seat never does
	truck.janitor:Add(seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		onOccupantChanged(truck)
	end))

	-- Server-side prompt to take the driver's seat (handled here; no remote involved).
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DrivePrompt"
	prompt.ActionText = "Drive"
	prompt.ObjectText = definition.displayName
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.Parent = seat
	truck.janitor:Add(prompt.Triggered:Connect(function(player: Player)
		VehicleSystem.requestSeat(truck, player)
	end))
	setDriver(truck, nil)
	return truck, nil
end

-- Seats `player` as the driver if they may drive this truck.
function VehicleSystem.requestSeat(truck: Truck, player: Player)
	if trucks[truck.id] ~= truck or truck.seat.Occupant ~= nil then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 or Seating.isSeated(humanoid) then
		return
	end
	if not VehicleSystem.canDrive(player, truck) or player:GetAttribute("CarryingItemId") ~= nil then
		VehicleSystem.AccessDenied:Fire(truck, player)
		return
	end
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") or (root.Position - truck.seat.Position).Magnitude > 16 then
		return
	end
	truck.seat:Sit(humanoid)
end

function VehicleSystem.despawnTruck(id: string)
	local truck = trucks[id]
	if truck == nil then
		return
	end
	trucks[id] = nil
	if occupiedSpawns[truck.spawnPart] == id then
		occupiedSpawns[truck.spawnPart] = nil
	end
	truck.janitor:Cleanup()
	ejectOccupant(truck.seat)
	truck.model:Destroy()
end

-- Opens or shuts the door at the back. Clients roll it (TruckDoorController).
function VehicleSystem.setDoor(truck: Truck, open: boolean)
	truck.doorOpen = open
	truck.model:SetAttribute("DoorOpen", open)
end

-- Gives the truck a job, or takes it away.
function VehicleSystem.setContract(truck: Truck, contractId: string?)
	truck.contractId = contractId
	truck.model:SetAttribute("ContractId", contractId)
end

-- Applies the company's upgrades to an empty truck.
function VehicleSystem.configure(truck: Truck, cargo: CargoLayout.Spec, speedMultiplier: number)
	truck.cargo = cargo
	truck.speedMultiplier = math.clamp(speedMultiplier, 1, 2)
	truck.model:SetAttribute("SpeedMultiplier", truck.speedMultiplier)
end

local function moveTruck(truck: Truck, cframe: CFrame)
	pcall(function()
		truck.chassis:SetNetworkOwner(nil)
	end)
	truck.model:PivotTo(cframe)
	stopTruck(truck)
	truck.lastGoodCFrame = cframe
	truck.moveBudget = 0
	truck.heldUntil = os.clock() + RESET_HOLD_SECONDS
	task.delay(RESET_HOLD_SECONDS, releaseHold, truck)
end

-- Where a truck that fell out of the world goes: its own bay, or another clear bay when
-- something (another player's truck) is parked in it, so trucks are never stacked.
local function landingFor(truck: Truck): CFrame
	local ignore: { Instance } = { truck.model }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local bay = BayOccupancy.chooseLanding(truck.spawnPart, truck.bays, function(candidate: BasePart): boolean
		return occupiedSpawns[candidate] ~= nil
	end, function(candidate: BasePart): boolean
		return BayOccupancy.isBlocked(candidate, ignore)
	end)
	return bay.CFrame * CFrame.new(0, 4, 0)
end

local function resetTruck(truck: Truck, cframe: CFrame, reason: string)
	warn(`[VehicleSystem] reset truck {truck.id} ({reason})`)
	moveTruck(truck, cframe)
end

-- Puts the truck back in a bay of its owner's lot, without its driver.
function VehicleSystem.sendToBay(truck: Truck)
	ejectOccupant(truck.seat)
	moveTruck(truck, landingFor(truck))
end

local function sanityCheck(dt: number)
	for _, truck in trucks do
		if os.clock() < truck.heldUntil then
			continue
		end
		local cframe = truck.chassis.CFrame
		local maxSpeed = truck.definition.maxSpeed * truck.speedMultiplier * SPEED_TOLERANCE + 5
		local moved = (cframe.Position - truck.lastGoodCFrame.Position).Magnitude
		if cframe.Position.Y < FALL_LIMIT_Y then
			resetTruck(truck, landingFor(truck), "fell out of the world")
			continue
		end
		local budget, possible = MoveBudget.spend(truck.moveBudget, moved, maxSpeed, dt)
		if possible then
			truck.moveBudget = budget
			truck.lastGoodCFrame = cframe
		else
			resetTruck(truck, truck.lastGoodCFrame, "moved faster than the truck can drive")
		end
	end
end

function VehicleSystem.init()
	getVehiclesFolder()
end

function VehicleSystem.start()
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed >= SANITY_INTERVAL then
			sanityCheck(elapsed)
			elapsed = 0
		end
	end)
end

return VehicleSystem
