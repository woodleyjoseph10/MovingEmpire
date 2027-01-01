--!strict
-- The people of a job (M5): the customer who is moving, and up to three of the owner's hired
-- crew (from the real roster). They appear at the pickup when a job is accepted, react as it
-- progresses, move to the drop-off with the truck and cheer when it is done. They never collide or
-- block prompts; what the crew do for the job is CrewSystem. Talk to a customer with its T prompt.
-- It also builds the rig templates the client-side pedestrians are cloned from
-- (ReplicatedStorage.PedestrianRigs; see PedestrianController).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CastLayout = require(ReplicatedStorage.Shared.Logic.CastLayout)
local ContractSystem = require(script.Parent.ContractSystem)
local CrewPlaces = require(ReplicatedStorage.Shared.Logic.CrewPlaces)
local CrewSystem = require(script.Parent.CrewSystem)
local Dialogue = require(ReplicatedStorage.Shared.Logic.Dialogue)
local Dispatch = require(ReplicatedStorage.Shared.Logic.Dispatch)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local Npc = require(script.Parent.Parent.World.Npc)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)

type Contract = ContractSystem.Contract

type Cast = {
	contract: Contract,
	customer: Npc.Npc?,
	crew: { Npc.Npc },
	context: Dialogue.Context,
	greeted: boolean,
	-- At the drop-off (moved there when the truck left).
	moved: boolean,
	-- Everybody stands clear of the parked truck at the drop-off: the crew can start.
	settled: boolean,
	ended: boolean,
}

local PEDESTRIAN_RIGS = 6
local GREET_DISTANCE = 28
local LINE_SECONDS = 6
local CHECK_INTERVAL = 0.5
-- At the drop-off, how long to wait for the truck to stop before checking the cast is clear of it.
local SETTLE_SECONDS = 8

-- Customers wear soft pastels.
local PASTELS = {
	Color3.fromRGB(255, 170, 170),
	Color3.fromRGB(170, 210, 255),
	Color3.fromRGB(190, 240, 190),
	Color3.fromRGB(255, 225, 150),
	Color3.fromRGB(215, 190, 255),
}

local casts: { [string]: Cast } = {}

local JobNpcSystem = {
	-- The first ones on the owner's roster come along (CrewPlaces.onJob).
	MAX_CREW = 3,
}

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Beside a walk-in house's front walkway, and a point on the street to face; nil at a curbside site.
local function walkwaySpots(model: Model): (Vector3?, Vector3)
	local shell = model:FindFirstChild("Shell")
	local walkway = shell and shell:FindFirstChild("Walkway")
	if walkway and walkway:IsA("BasePart") then
		-- A house's front faces its local -Z (BuildJobHouses.luau), so LookVector points at the street.
		-- A little towards the house: some front fences meet the walkway at its middle.
		local spot = (walkway.CFrame * CFrame.new(-4, 0, 2)).Position
		return spot, spot + walkway.CFrame.LookVector * 20
	end
	return nil, Vector3.zero
end

-- Where the cast stands: at a walk-in house, beside its front walkway facing the street (the
-- item spots are indoors); at a curbside site, beside the item spots on the side away from the truck.
local function pickupSpots(contract: Contract): (Vector3, Vector3)
	local property = contract.property
	local beside, street = walkwaySpots(property.model)
	if beside then
		return beside, street
	end
	local centre = Vector3.zero
	for _, spot in property.boxSpots do
		centre += spot.Position
	end
	centre = if #property.boxSpots > 0 then centre / #property.boxSpots else property.zone.Position
	local away = flat(centre - property.zone.Position)
	if away.Magnitude < 0.5 then
		-- The first job at the base: the row of boxes lies right behind the truck. Stand at its far end, facing the
		-- player across it (SpawnSystem), so that nobody hides the boxes.
		local across = flat(property.zone.CFrame.RightVector)
		local spot = centre - across * 7
		return spot, spot + across * 20
	end
	return centre + away.Unit * 4, property.zone.Position
end

-- At the drop-off: beside a walk-in house's front walkway, or on the pad, near its edge on the house side.
local function dropOffSpots(contract: Contract): (Vector3, Vector3)
	local marker = contract.destination.marker
	local spot = walkwaySpots(contract.destination.model)
	if spot then
		return spot, marker.Position
	end
	local toward = flat(contract.destination.model:GetPivot().Position - marker.Position)
	if toward.Magnitude < 0.5 then
		toward = flat(marker.CFrame.LookVector)
	end
	-- The marker is a small centre part; the zone is the pad's footprint.
	local zone = contract.destination.zone
	local reach = math.max(math.min(zone.Size.X, zone.Size.Z) / 2 - 4, 0)
	return marker.Position + toward.Unit * reach, marker.Position
end

local function placeCast(cast: Cast, spot: Vector3, faceTo: Vector3)
	local points = CastLayout.positions(spot, faceTo, #cast.crew)
	if cast.customer then
		Npc.place(cast.customer, spot, faceTo)
	end
	for index, member in cast.crew do
		local offset = points[index + 1] - spot
		Npc.place(member, spot + offset, faceTo + offset)
	end
end

-- Once the truck has stopped on the pad, moves the cast if it stands where the truck parked.
local function clearOfTruck(cast: Cast)
	local contract = cast.contract
	local chassis = contract.truck.chassis
	local deadline = os.clock() + SETTLE_SECONDS
	while os.clock() < deadline and chassis.AssemblyLinearVelocity.Magnitude > 1 do
		task.wait(CHECK_INTERVAL)
	end
	if cast.ended or contract.ended or contract.truck.model.Parent == nil then
		return
	end
	local current, centre = dropOffSpots(contract)
	local zone = contract.destination.zone
	local reach = math.max(math.min(zone.Size.X, zone.Size.Z) / 2 - 4, 0)
	local boxCFrame, boxSize = contract.truck.model:GetBoundingBox()
	local pad = CFrame.new(centre) * zone.CFrame.Rotation
	local spot = CastLayout.clearSpot(current, pad, reach, #cast.crew, boxCFrame, boxSize)
	if spot ~= current then
		placeCast(cast, spot, centre)
	end
	cast.settled = true
end

function JobNpcSystem.boxMesh(): BasePart?
	local library = ServerStorage:FindFirstChild("AssetLibrary")
	local equipment = library and library:FindFirstChild("Equipment")
	local mesh = equipment and equipment:FindFirstChild("ME_BoxSmall")
	return if mesh and mesh:IsA("BasePart") then mesh else nil
end

local function contextFor(contract: Contract, seed: number): Dialogue.Context
	local items: { Dialogue.ItemLine } = {}
	local furniture = false
	for _, entry in contract.template.items do
		local definition = Furniture.get(entry.furnitureId)
		table.insert(items, { noun = if definition then definition.noun else "item", count = entry.count })
		furniture = furniture or (definition ~= nil and definition.size ~= "Small")
	end
	return {
		customerName = Dialogue.pickName(seed),
		destinationName = contract.destination.displayName,
		items = items,
		furniture = furniture,
	}
end

local function say(cast: Cast, text: string?)
	if text and cast.customer then
		Npc.say(cast.customer, text, LINE_SECONDS)
	end
end

local function destroyCast(cast: Cast)
	cast.ended = true
	if cast.customer then
		cast.customer.model:Destroy()
	end
	for _, member in cast.crew do
		member.model:Destroy()
	end
	table.clear(cast.crew)
end

local function addTalkPrompt(cast: Cast, customer: Npc.Npc)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Talk"
	prompt.ActionText = "Talk"
	prompt.ObjectText = cast.context.customerName
	-- T, not E: E picks up the items the customer stands beside.
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.GamepadKeyCode = Enum.KeyCode.DPadUp
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = customer.root
	prompt.Triggered:Connect(function(player: Player)
		if cast.ended then
			return
		end
		say(cast, Dialogue.talk(cast.contract.state, cast.context))
		Npc.gesture(customer, "wave")
		if player == cast.contract.owner then
			cast.greeted = true
			Npc.setMarker(customer, false)
		end
	end)
end

local function spawnCast(contract: Contract)
	local seed = (contract.owner.UserId * 7919 + os.time()) % 100000
	local cast: Cast = {
		contract = contract,
		customer = nil,
		crew = {},
		context = contextFor(contract, seed),
		greeted = false,
		moved = false,
		settled = false,
		ended = false,
	}
	casts[contract.id] = cast

	local customer = Npc.create(cast.context.customerName, {
		skin = Npc.SKIN_TONES[seed % #Npc.SKIN_TONES + 1],
		shirt = PASTELS[seed % #PASTELS + 1],
		pants = Color3.fromRGB(70, 80, 110),
	})
	local data = PlayerDataSystem.getData(contract.owner)
	local crew: { Npc.Npc } = {}
	local workers: { CrewSystem.Worker } = {}
	if data then
		local roster = Dispatch.present(data.employees, data.dispatches)
		local roles: { string } = {}
		for index, employee in roster do
			roles[index] = employee.role
		end
		local onJob = CrewPlaces.onJob(roles, JobNpcSystem.MAX_CREW)
		for index, employee in roster do
			local member = if onJob[index] then Npc.createCrew(employee, contract.owner, data.cosmetics.worn) else nil
			if member then
				table.insert(crew, member)
				table.insert(workers, { npc = member, role = employee.role, skill = employee.skill, index = #crew })
			end
		end
	end
	-- The rigs load asynchronously; the job may have ended meanwhile.
	if contract.ended or casts[contract.id] ~= cast then
		cast.customer = customer
		cast.crew = crew
		destroyCast(cast)
		return
	end
	cast.customer = customer
	cast.crew = crew
	local spot, faceTo = pickupSpots(contract)
	placeCast(cast, spot, faceTo)
	if customer then
		Npc.setMarker(customer, true)
		addTalkPrompt(cast, customer)
	end
	for _, worker in workers do
		task.spawn(CrewSystem.work, worker, contract, function(): boolean
			return not cast.ended and not contract.ended
		end, function(): boolean
			return cast.settled or not cast.moved
		end)
	end
end

local function onStateChanged(contract: Contract, old: string)
	if old == "Offered" then
		task.spawn(spawnCast, contract)
		return
	end
	local cast = casts[contract.id]
	if cast == nil or cast.ended then
		return
	end
	local state = contract.state
	say(cast, Dialogue.reaction(state, cast.context))
	if state == "InTransit" and not cast.moved then
		cast.moved = true
		local spot, faceTo = dropOffSpots(contract)
		placeCast(cast, spot, faceTo)
	elseif state == "Completed" then
		for _, member in cast.crew do
			Npc.gesture(member, "cheer")
		end
		if cast.customer then
			Npc.setMarker(cast.customer, false)
			Npc.gesture(cast.customer, "cheer")
		end
	elseif state == "Unloading" then
		if cast.customer then
			Npc.gesture(cast.customer, "point")
		end
		-- shortcut: checked once on arrival; a truck re-parked later can still overlap the cast.
		task.spawn(clearOfTruck, cast)
	end
end

-- Greets the owner the first time they walk up to the customer.
local function greetNearby()
	for _, cast in casts do
		local customer = cast.customer
		if cast.greeted or cast.ended or customer == nil then
			continue
		end
		local character = cast.contract.owner.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - customer.root.Position).Magnitude <= GREET_DISTANCE then
			cast.greeted = true
			say(cast, Dialogue.greeting(cast.context))
			Npc.gesture(customer, "wave")
		end
	end
end

function JobNpcSystem.init()
	ContractSystem.StateChanged:Connect(onStateChanged)
	ContractSystem.Ended:Connect(function(contract: Contract)
		local cast = casts[contract.id]
		if cast then
			casts[contract.id] = nil
			destroyCast(cast)
		end
	end)
end

-- Muted everyday outfits for pedestrians (style guide: they must not outshine job NPCs).
local PEDESTRIAN_SHIRTS = {
	Color3.fromRGB(120, 140, 160),
	Color3.fromRGB(160, 120, 110),
	Color3.fromRGB(110, 140, 115),
	Color3.fromRGB(175, 160, 130),
	Color3.fromRGB(135, 120, 160),
	Color3.fromRGB(200, 200, 205),
}

local function buildPedestrianRigs()
	local rigs = Instance.new("Folder")
	rigs.Name = "PedestrianRigs"
	for index = 1, PEDESTRIAN_RIGS do
		local npc = Npc.create(`Pedestrian{index}`, {
			skin = Npc.SKIN_TONES[(index - 1) % #Npc.SKIN_TONES + 1],
			shirt = PEDESTRIAN_SHIRTS[index],
			pants = if index % 2 == 0 then Color3.fromRGB(60, 65, 80) else Color3.fromRGB(95, 85, 75),
		})
		if npc then
			npc.bubble:Destroy()
			npc.marker:Destroy()
			npc.model.Parent = rigs
		end
	end
	rigs.Parent = ReplicatedStorage
end

function JobNpcSystem.start()
	task.spawn(buildPedestrianRigs)
	while true do
		task.wait(CHECK_INTERVAL)
		greetNearby()
	end
end

return JobNpcSystem
