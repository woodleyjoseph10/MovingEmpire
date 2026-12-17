--!strict
-- Read-only access to the district layout authored in the place file (Workspace.District).
-- Code never hard-codes positions: everything comes from named parts here.
--
-- Expected layout:
--   Workspace.District
--     Depot
--       TruckSpawns (Folder of Parts; each part's CFrame is a parking spot, facing -Z)
--       ReturnPoint (Part; where players go after a completed job)
--     Properties
--       <Model> (attribute DisplayName)
--         Zone (Part; the house and its driveway)
--         BoxSpots (Folder of Parts; where contract items spawn)
--     Destinations
--       <Model> (attribute DisplayName)
--         Zone (Part; where the truck parks and boxes are dropped off)
--         Marker (Part; waypoint position)

local Workspace = game:GetService("Workspace")

export type Property = {
	name: string,
	displayName: string,
	model: Model,
	zone: BasePart,
	boxSpots: { BasePart },
}

export type Destination = {
	name: string,
	displayName: string,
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
	if destinations == nil then
		return result
	end
	for _, model in destinations:GetChildren() do
		if model:IsA("Model") then
			local zone = childPart(model, "Zone")
			local marker = childPart(model, "Marker")
			if zone and marker then
				local displayName = model:GetAttribute("DisplayName")
				table.insert(result, {
					name = model.Name,
					displayName = if type(displayName) == "string" then displayName else model.Name,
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

function District.getTruckSpawns(): { BasePart }
	local folder = getFolder()
	local depot = folder and folder:FindFirstChild("Depot")
	return sortedParts(depot and depot:FindFirstChild("TruckSpawns"))
end

function District.getReturnPoint(): BasePart?
	local folder = getFolder()
	local depot = folder and folder:FindFirstChild("Depot")
	return if depot then childPart(depot, "ReturnPoint") else nil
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
	if #District.getTruckSpawns() == 0 then
		warn("[District] no truck spawns")
		ok = false
	end
	return ok
end

return District
