--!strict
-- Builds the M3 job sites at server start: curbside pickups and drop-offs in the Commercial,
-- Downtown and Industrial districts plus a second Residential drop-off, as Properties and
-- Destinations under Workspace.District (the layout District.luau reads). The hand-built
-- houses stay in the place file; these sites live in source so they are version controlled.
--
-- Each site is a loading zone over the near half of the road and the sidewalk (the truck parks
-- in the lane, items sit on the sidewalk), painted in its district's colour with a sign.
-- Positions were checked clear of buildings and props in Studio (see docs/M3_PROGRESSION.md).
-- Every site also gets a district sign, hand-built houses included.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Districts = require(ReplicatedStorage.Shared.Config.Districts)

type SiteKind = "Property" | "Destination"

type SiteDefinition = {
	kind: SiteKind,
	name: string,
	displayName: string,
	district: string,
	-- Zone centre (x, z) and size (x, z) on the ground plane.
	center: Vector2,
	size: Vector2,
	-- Item spots (x, z) on the sidewalk; properties only.
	spots: { Vector2 },
}

-- Road and sidewalk tops are at 0.1 (tools/city/BuildCityGrid.luau).
local GROUND_Y = 0.1
local ZONE_HEIGHT = 16
local SIGN_MAX_DISTANCE = 180
-- Homes stand side by side: at the full distance their names pile up in the sky.
local HOME_SIGN_MAX_DISTANCE = 80

local function line(axis: "x" | "z", fixed: number, from: number, to: number): { Vector2 }
	local points: { Vector2 } = {}
	for value = from, to, 6 do
		table.insert(points, if axis == "x" then Vector2.new(value, fixed) else Vector2.new(fixed, value))
	end
	return points
end

local SITES: { SiteDefinition } = {
	{
		kind = "Destination",
		name = "Destination_PineStreet",
		displayName = "Pine Street Apartments",
		district = "Residential",
		center = Vector2.new(-140, -229),
		size = Vector2.new(40, 30),
		spots = {},
	},
	{
		kind = "Property",
		name = "Site_MarketRow",
		displayName = "Market Row Shops",
		district = "Commercial",
		center = Vector2.new(420, -229),
		size = Vector2.new(40, 30),
		spots = line("x", -236, 408, 432),
	},
	{
		kind = "Property",
		name = "Site_CornerBakery",
		displayName = "Corner Bakery",
		district = "Commercial",
		center = Vector2.new(350, -17),
		size = Vector2.new(40, 24),
		spots = line("x", -21, 338, 362),
	},
	{
		kind = "Destination",
		name = "Destination_HarborStorefront",
		displayName = "Harbor Storefront",
		district = "Commercial",
		center = Vector2.new(292, -400),
		size = Vector2.new(24, 40),
		spots = {},
	},
	{
		kind = "Property",
		name = "Site_CityTower",
		displayName = "City Tower Offices",
		district = "Downtown",
		center = Vector2.new(140, 110),
		size = Vector2.new(40, 20),
		spots = line("x", 116, 128, 152),
	},
	{
		kind = "Property",
		name = "Site_HarborOffices",
		displayName = "Harbor Offices",
		district = "Downtown",
		center = Vector2.new(290, 215),
		size = Vector2.new(20, 40),
		spots = line("z", 296, 203, 227),
	},
	{
		kind = "Destination",
		name = "Destination_TechHub",
		displayName = "Tech Hub Campus",
		district = "Downtown",
		center = Vector2.new(420, 320),
		size = Vector2.new(40, 20),
		spots = {},
	},
	{
		kind = "Property",
		name = "Site_NorthWarehouse",
		displayName = "North Warehouse",
		district = "Industrial",
		center = Vector2.new(-140, 112),
		size = Vector2.new(40, 24),
		spots = line("x", 116, -152, -128),
	},
	{
		kind = "Property",
		name = "Site_FreightYard",
		displayName = "Freight Yard",
		district = "Industrial",
		center = Vector2.new(-292, 215),
		size = Vector2.new(24, 40),
		spots = line("z", -296, 203, 227),
	},
	{
		kind = "Destination",
		name = "Destination_Logistics",
		displayName = "Logistics Center",
		district = "Industrial",
		center = Vector2.new(-420, 318),
		size = Vector2.new(40, 24),
		spots = {},
	},
}

local JobSiteSystem = {
	SITES = SITES,
}

local function part(name: string, size: Vector3, position: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.Position = position
	p.Parent = parent
	return p
end

-- A floating sign naming the site and its district, in the district colour.
local function addSign(model: Model, zone: BasePart, displayName: string, districtId: string)
	if model:FindFirstChild("SiteSign") then
		return
	end
	local district = Districts.get(districtId)
	local color = if district then district.color else Color3.new(1, 1, 1)
	local anchor = part("SiteSign", Vector3.one, zone.Position + Vector3.new(0, ZONE_HEIGHT / 2 + 4, 0), model)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(240, 56)
	gui.MaxDistance = if model:FindFirstChild("Shell") then HOME_SIGN_MAX_DISTANCE else SIGN_MAX_DISTANCE
	gui.LightInfluence = 0
	gui.Parent = anchor
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.6)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeTransparency = 0.4
	title.Text = displayName
	title.Parent = gui
	local subtitle = Instance.new("TextLabel")
	subtitle.Position = UDim2.fromScale(0, 0.6)
	subtitle.Size = UDim2.fromScale(1, 0.4)
	subtitle.BackgroundTransparency = 1
	subtitle.Font = Enum.Font.GothamBold
	subtitle.TextScaled = true
	subtitle.TextColor3 = color
	subtitle.TextStrokeTransparency = 0.4
	local suffix = if district and district.permitCost > 0 then ` · Level {district.requiredLevel}+` else ""
	subtitle.Text = (if district then district.displayName else districtId) .. suffix
	subtitle.Parent = gui
end

local function buildSite(site: SiteDefinition, properties: Instance, destinations: Instance)
	local parent = if site.kind == "Property" then properties else destinations
	if parent:FindFirstChild(site.name) then
		return -- already built (e.g. saved into the place by accident)
	end
	local district = Districts.get(site.district)
	local model = Instance.new("Model")
	model.Name = site.name
	model:SetAttribute("DisplayName", site.displayName)
	model:SetAttribute("District", site.district)

	local center = Vector3.new(site.center.X, GROUND_Y, site.center.Y)
	local zone = part(
		"Zone",
		Vector3.new(site.size.X, ZONE_HEIGHT, site.size.Y),
		center + Vector3.new(0, ZONE_HEIGHT / 2, 0),
		model
	)
	-- Painted loading bay (decoration; sits just above the road markings).
	local pad = part("LoadingBay", Vector3.new(site.size.X, 0.02, site.size.Y), center + Vector3.new(0, 0.03, 0), model)
	pad.Transparency = 0.6
	pad.Material = Enum.Material.SmoothPlastic
	pad.Color = if district then district.color else Color3.new(1, 1, 1)

	if site.kind == "Property" then
		local spots = Instance.new("Folder")
		spots.Name = "BoxSpots"
		for index, spot in site.spots do
			-- The spot's bottom face is the floor the item rests on.
			part(
				`Spot{string.format("%02d", index)}`,
				Vector3.new(2, 0.2, 2),
				Vector3.new(spot.X, GROUND_Y + 0.1, spot.Y),
				spots
			)
		end
		spots.Parent = model
	else
		part("Marker", Vector3.new(2, 2, 2), center + Vector3.new(0, 1, 0), model)
	end
	addSign(model, zone, site.displayName, site.district)
	model.PrimaryPart = zone
	model.Parent = parent
end

-- Builds every site missing from Workspace.District and labels the existing ones.
function JobSiteSystem.build(): number
	local district = Workspace:FindFirstChild("District")
	local properties = district and district:FindFirstChild("Properties")
	local destinations = district and district:FindFirstChild("Destinations")
	if properties == nil or destinations == nil then
		warn("[JobSiteSystem] Workspace.District is incomplete; no job sites built")
		return 0
	end
	local built = 0
	-- These positions belong to the old road grid. The M8 map brings its own sites.
	for _, site in if district and district:GetAttribute("Layout") == CityLayout.ID then {} else SITES do
		if (if site.kind == "Property" then properties else destinations):FindFirstChild(site.name) == nil then
			buildSite(site, properties, destinations)
			built += 1
		end
	end
	for _, folder in { properties, destinations } do
		for _, model in folder:GetChildren() do
			local zone = model:FindFirstChild("Zone")
			if model:IsA("Model") and zone and zone:IsA("BasePart") then
				local attribute = model:GetAttribute("District")
				local districtId = if type(attribute) == "string"
					then attribute
					else Districts.PROPERTY_DISTRICTS[model.Name] or Districts.DEFAULT_ID
				local displayName = model:GetAttribute("DisplayName")
				addSign(model, zone, if type(displayName) == "string" then displayName else model.Name, districtId)
			end
		end
	end
	return built
end

function JobSiteSystem.init()
	JobSiteSystem.build()
end

return JobSiteSystem
