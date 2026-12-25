--!strict
-- Read-only access to the district layout authored in the place file (Workspace.District).
-- Code never hard-codes positions: everything comes from named parts here.
--
-- Expected layout:
--   Workspace.District
--     Lots
--       <Folder> (one company lot, for one player; docs/COMPANY_BASE.md)
--         Yard (Part; the ground of the lot: whatever is above it is "at the base")
--         TruckSpawns (Folder of Parts; each part's CFrame is a parking spot, facing -Z)
--         ReturnPoint (SpawnLocation; where the player starts and comes home to)
--         Sign (Part with a SurfaceGui and TextLabel per side; the company's name)
--         OfficeStep, YardStep (what is built there: LotSystem swaps them for a step from ServerStorage.CompanyLots)
--         UpgradeSign (Part with a ProximityPrompt tagged "UpgradePrompt"; opens the Company menu)
--         EquipmentRack (optional Part; bought equipment stands on its boards, LotLifeSystem)
--         an office has a prompt named DeskPrompt, with the same tag, in its reception desk
--     Depot (a map without Lots: one lot that everybody shares, without a Sign)
--     Properties
--       <Model> (attributes DisplayName, optional District: Shared.Config.Districts id)
--         Zone (Part; the house and its driveway)
--         BoxSpots (Folder of Parts; where contract items spawn)
--         Marker (optional Part, as below: the place is also a drop-off)
--     Destinations
--       <Model> (attributes DisplayName, optional District)
--         Zone (Part; where the truck parks and boxes are dropped off)
--         Marker (Part; waypoint position)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Districts = require(ReplicatedStorage.Shared.Config.Districts)

export type Lot = {
	name: string,
	folder: Instance,
	yard: BasePart,
	bays: { BasePart },
	returnPoint: BasePart,
	sign: BasePart?,
	rack: BasePart?,
}

export type Property = {
	name: string,
	displayName: string,
	-- Shared.Config.Districts id.
	district: string,
	model: Model,
	zone: BasePart,
	boxSpots: { BasePart },
}

export type Destination = {
	name: string,
	displayName: string,
	district: string,
	model: Model,
	zone: BasePart,
	marker: BasePart,
}

local District = {}

local function getFolder(): Instance?
	return Workspace:FindFirstChild("District")
end

local function childPart(parent: Instance, name: string): BasePart?
	local child = parent:FindFirstChild(name)
	if child and child:IsA("BasePart") then
		return child
	end
	return nil
end

-- A site's district: its District attribute, then Districts.PROPERTY_DISTRICTS, then the
-- default district.
local function districtOf(model: Model): string
	local attribute = model:GetAttribute("District")
	if type(attribute) == "string" and Districts.get(attribute) ~= nil then
		return attribute
	end
	return Districts.PROPERTY_DISTRICTS[model.Name] or Districts.DEFAULT_ID
end

local function sortedParts(container: Instance?): { BasePart }
	local parts: { BasePart } = {}
	if container then
		for _, child in container:GetChildren() do
			if child:IsA("BasePart") then
				table.insert(parts, child)
			end
		end
	end
	table.sort(parts, function(a: BasePart, b: BasePart): boolean
		return a.Name < b.Name
	end)
	return parts
end

function District.getProperties(): { Property }
	local result: { Property } = {}
	local folder = getFolder()
	local properties = folder and folder:FindFirstChild("Properties")
	if properties == nil then
		return result
	end
	for _, model in properties:GetChildren() do
		if model:IsA("Model") then
			local zone = childPart(model, "Zone")
			local spots = sortedParts(model:FindFirstChild("BoxSpots"))
			if zone and #spots > 0 then
				local displayName = model:GetAttribute("DisplayName")
				table.insert(result, {
					name = model.Name,
					displayName = if type(displayName) == "string" then displayName else model.Name,
					district = districtOf(model),
					model = model,
					zone = zone,
					boxSpots = spots,
				})
			else
				warn(`[District] property {model.Name} is missing Zone or BoxSpots`)
			end
		end
	end
	table.sort(result, function(a: Property, b: Property): boolean
		return a.name < b.name
	end)
	return result
end

function District.getDestinations(): { Destination }
	local result: { Destination } = {}
	local folder = getFolder()
	local destinations = folder and folder:FindFirstChild("Destinations")
	local properties = folder and folder:FindFirstChild("Properties")
	local models = if destinations then destinations:GetChildren() else {}
	for _, model in if properties then properties:GetChildren() else {} do
		if childPart(model, "Marker") then
			table.insert(models, model)
		end
	end
	for _, model in models do
		if model:IsA("Model") then
			local zone = childPart(model, "Zone")
			local marker = childPart(model, "Marker")
			if zone and marker then
				local displayName = model:GetAttribute("DisplayName")
				table.insert(result, {
					name = model.Name,
					displayName = if type(displayName) == "string" then displayName else model.Name,
					district = districtOf(model),
					model = model,
					zone = zone,
					marker = marker,
				})
			else
				warn(`[District] destination {model.Name} is missing Zone or Marker`)
			end
		end
	end
	table.sort(result, function(a: Destination, b: Destination): boolean
		return a.name < b.name
	end)
	return result
end

-- The company lots by name.
function District.getLots(): { Lot }
	local result: { Lot } = {}
	local folder = getFolder()
	local lots = folder and folder:FindFirstChild("Lots")
	local depot = folder and folder:FindFirstChild("Depot")
	for _, item in if lots then lots:GetChildren() elseif depot then { depot } else {} do
		local yard, returnPoint = childPart(item, "Yard"), childPart(item, "ReturnPoint")
		local bays = sortedParts(item:FindFirstChild("TruckSpawns"))
		if yard and returnPoint and #bays > 0 then
			table.insert(result, {
				name = item.Name,
				folder = item,
				yard = yard,
				bays = bays,
				returnPoint = returnPoint,
				sign = childPart(item, "Sign"),
				rack = childPart(item, "EquipmentRack"),
			})
		else
			warn(`[District] lot {item.Name} is missing Yard, ReturnPoint or TruckSpawns`)
		end
	end
	table.sort(result, function(a: Lot, b: Lot): boolean
		return a.name < b.name
	end)
	return result
end

-- Logs what is missing; returns true when contracts can run.
function District.validate(): boolean
	local ok = true
	if getFolder() == nil then
		warn("[District] Workspace.District is missing; contracts are unavailable")
		return false
	end
	if #District.getProperties() == 0 then
		warn("[District] no valid properties")
		ok = false
	end
	if #District.getDestinations() == 0 then
		warn("[District] no valid destinations")
		ok = false
	end
	if #District.getLots() == 0 then
		warn("[District] no company lots")
		ok = false
	end
	return ok
end

return District
