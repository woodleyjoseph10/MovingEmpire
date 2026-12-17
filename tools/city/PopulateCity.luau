--!strict
-- Moving Empire: populates the four districts with the imported building shells and street props
-- from ServerStorage.AssetLibrary. Run in Studio (Edit) with execute_luau after BuildCityGrid.luau.
-- Idempotent: rebuilds Workspace.City.Buildings and Workspace.City.Props from scratch.
-- Never touches Workspace.District (the gameplay layout); buildings are only placed where a box
-- query finds nothing from District, so job houses, lawns, the depot and destinations stay clear.
--
-- Placement is deliberate, not random: every block gets rows of buildings facing its streets
-- (front = toward the road), set back from the sidewalk; props follow a fixed spacing along roads.
-- Imported meshes face +Z when unrotated, so yaw = atan2(dir.X, dir.Z) turns the front toward dir.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local AVENUES = { -560, -280, 0, 280, 560 }
local STREETS = { -560, -220, -5, 100, 330, 560 }
local HALF, WALK = 12, 8
local EDGE = HALF + WALK -- road centre to block edge
local GROUND_TOP, WALK_TOP = 0.03, 0.1

local library = ServerStorage:FindFirstChild("AssetLibrary")
assert(library, "ServerStorage.AssetLibrary is missing")
local function mesh(name: string): MeshPart
	for _, folder in library:GetChildren() do
		local m = folder:FindFirstChild(name)
		if m and m:IsA("MeshPart") then
			return m
		end
	end
	error(`AssetLibrary has no {name}`)
end

local city = Workspace:FindFirstChild("City") or Instance.new("Folder")
city.Name = "City"
city.Parent = Workspace
for _, name in { "Buildings", "Props" } do
	local old = city:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
local buildings = Instance.new("Folder")
buildings.Name = "Buildings"
buildings.Parent = city
local props = Instance.new("Folder")
props.Name = "Props"
props.Parent = city
local landmarks = Instance.new("Folder")
landmarks.Name = "Landmarks"
landmarks.Parent = buildings

local counts: { [string]: number } = {}
local function yawToward(dir: Vector3): number
	return math.atan2(dir.X, dir.Z)
end

-- Clones a library mesh with its bounding-box bottom on `groundY`, centred at (x, z), front toward yaw.
local function place(
	name: string,
	parent: Instance,
	x: number,
	z: number,
	yaw: number,
	groundY: number,
	solid: boolean
): MeshPart
	local m = mesh(name):Clone()
	m.Anchored = true
	m.CanTouch = false
	m.CanCollide = solid
	m.CanQuery = solid
	m.CFrame = CFrame.new(x, groundY + m.Size.Y / 2, z) * CFrame.Angles(0, yaw, 0)
	m.Parent = parent
	if solid then
		-- Must be set after parenting: on an unparented clone the change is silently dropped.
		m.CollisionFidelity = Enum.CollisionFidelity.Box
	end
	counts[name] = (counts[name] or 0) + 1
	return m
end

-- True if the footprint (centre, yaw, size) is free of District parts and already placed buildings.
local occupancy = OverlapParams.new()
occupancy.FilterType = Enum.RaycastFilterType.Include
occupancy.FilterDescendantsInstances = { Workspace.District, buildings }
occupancy.RespectCanCollide = false
local function isFree(x: number, z: number, yaw: number, size: Vector3, margin: number): boolean
	local cf = CFrame.new(x, 20, z) * CFrame.Angles(0, yaw, 0)
	local box = Vector3.new(size.X + margin * 2, 40, size.Z + margin * 2)
	for _, part in Workspace:GetPartBoundsInBox(cf, box, occupancy) do
		-- Zones are invisible gameplay volumes that also cover the street; ignore them, but not the
		-- house and lawn parts next to them.
		if part.Name ~= "Zone" then
			return false
		end
	end
	return true
end

local function makeSign(parent: Instance, name: string, cf: CFrame, size: Vector3, text: string, bg: Color3, fg: Color3)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Size = size
	p.CFrame = cf
	p.Color = bg
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = parent
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = fg
	label.Parent = gui
end

------------------------------------------------------------------------------------------------
-- 1. Landmarks: Moving Empire HQ and vehicle storage beside the depot (depot block, z 20..80)
------------------------------------------------------------------------------------------------
local BRAND_BLUE = Color3.fromRGB(33, 97, 191)
local WHITE = Color3.fromRGB(245, 245, 240)
do
	-- Fronts face the street at z = -5 (toward -Z).
	local hq = place("ME_HQ_Office", landmarks, -130, 48, math.pi, GROUND_TOP, true)
	hq.Name = "MovingEmpireHQ"
	makeSign(
		landmarks,
		"HQSign",
		CFrame.new(-130, hq.Size.Y + 3, 48 - hq.Size.Z / 2 + 2),
		Vector3.new(40, 6, 0.6),
		"MOVING EMPIRE HQ",
		BRAND_BLUE,
		WHITE
	)
	local storage = place("ME_Warehouse", landmarks, 140, 48, math.pi, GROUND_TOP, true)
	storage.Name = "VehicleStorage"
	makeSign(
		landmarks,
		"StorageSign",
		CFrame.new(140, storage.Size.Y + 3, 48 - storage.Size.Z / 2 + 6),
		Vector3.new(50, 6, 0.6),
		"FLEET STORAGE & UPGRADES",
		BRAND_BLUE,
		WHITE
	)
	-- Staff parking west of the HQ: painted bays on the concrete apron.
	local lot = Instance.new("Folder")
	lot.Name = "HQParking"
	lot.Parent = landmarks
	for i = 0, 7 do
		local stripe = Instance.new("Part")
		stripe.Name = "Bay"
		stripe.Anchored = true
		stripe.CanCollide = false
		stripe.CanQuery = false
		stripe.CanTouch = false
		stripe.Size = Vector3.new(0.3, 0.02, 10)
		stripe.CFrame = CFrame.new(-250 + i * 9, GROUND_TOP + 0.01, 30)
		stripe.Color = WHITE
		stripe.Material = Enum.Material.SmoothPlastic
		stripe.Parent = lot
	end
end

------------------------------------------------------------------------------------------------
-- 1b. Fleet display: the three future trucks parked nose-to-street between the depot yard
--     (x <= 48) and the fleet storage (x >= 97), off the trucks' route to the street.
--     Display only: they are not drivable (no chassis template yet).
------------------------------------------------------------------------------------------------
local depotSkipped: { string } = {}
do
	local pad = Instance.new("Part")
	pad.Name = "FleetDisplayPad"
	pad.Anchored = true
	pad.CanCollide = false
	pad.CanQuery = false
	pad.CanTouch = false
	pad.Size = Vector3.new(42, 0.06, 40)
	pad.CFrame = CFrame.new(73, GROUND_TOP + 0.03, 38)
	pad.Color = Color3.fromRGB(120, 122, 126)
	pad.Material = Enum.Material.Concrete
	local FRONT_Z = 22
	local trucks: { { name: string, x: number } } = {
		{ name = "ME_CargoVan", x = 60 },
		{ name = "ME_MediumTruck", x = 73.5 },
		{ name = "ME_LargeTruck", x = 87.5 },
	}
	for _, truck in trucks do
		local name, x = truck.name, truck.x
		local size = mesh(name).Size
		local z = FRONT_Z + size.Z / 2
		if isFree(x, z, math.pi, size, 1) then
			place(name, landmarks, x, z, math.pi, GROUND_TOP, true).Name = `Display_{name}`
		else
			table.insert(depotSkipped, name)
		end
	end
	pad.Parent = landmarks -- after the trucks: isFree would count the pad as taken space
	makeSign(
		landmarks,
		"FleetSign",
		CFrame.new(73, 16, 56),
		Vector3.new(34, 5, 0.6),
		"MOVING EMPIRE FLEET",
		BRAND_BLUE,
		WHITE
	)
end

------------------------------------------------------------------------------------------------
-- 1c. Depot equipment: moving gear stacked beside the garage (x -30..30, z 66..78), outside
--     the yard and clear of the return point. Decoration only: not collidable, not pickups.
------------------------------------------------------------------------------------------------
do
	local gear = Instance.new("Folder")
	gear.Name = "DepotEquipment"
	gear.Parent = props
	type Gear = { name: string, x: number, z: number, yaw: number, y: number }
	local items: { Gear } = {}
	local function stack(x: number, z: number, yaw: number, names: { string })
		local y = 0
		for _, name in names do
			table.insert(items, { name = name, x = x, z = z, yaw = yaw, y = y })
			y += mesh(name).Size.Y
		end
	end
	stack(-42, 68, 0, { "ME_BoxLarge", "ME_BoxMedium", "ME_BoxSmall" })
	stack(-42, 72, 0.2, { "ME_BoxLarge", "ME_BoxLarge" })
	stack(-45.5, 70, -0.1, { "ME_BoxMedium", "ME_BoxMedium", "ME_BoxSmall" })
	stack(-36, 70, math.pi, { "ME_LoadingRamp" })
	stack(-39.5, 76, math.pi, { "ME_HandTruck" })
	stack(-37, 76, math.pi, { "ME_HandTruck" })
	stack(36, 68, 0, { "ME_FurnitureDolly", "ME_FurnitureDolly", "ME_FurnitureDolly" })
	stack(40, 68, 0, { "ME_FurnitureDolly", "ME_MovingBlanket", "ME_MovingBlanket", "ME_MovingBlanket" })
	stack(38, 74, math.pi / 2, { "ME_BoxLarge", "ME_BoxMedium" })
	for _, it in items do
		place(it.name, gear, it.x, it.z, it.yaw, GROUND_TOP + it.y, false)
	end
	-- A fence closes off the back of each gear corner.
	for _, x in { -42, -34, 34, 42 } do
		place("ME_FenceSection", gear, x, 80.5, math.pi, GROUND_TOP, false)
	end
end

------------------------------------------------------------------------------------------------
-- 2. District rows: each block edge gets buildings facing its street
------------------------------------------------------------------------------------------------
type Catalog = { names: { string }, gap: number, setback: number, mailbox: boolean, tree: boolean }
local CATALOGS: { [string]: Catalog } = {
	Residential = {
		names = {
			"ME_HouseSmall_A",
			"ME_HouseMedium_B",
			"ME_HouseLarge_A",
			"ME_HouseSmall_B",
			"ME_HouseMedium_A",
			"ME_HouseLarge_B",
		},
		gap = 16,
		setback = 14,
		mailbox = true,
		tree = true,
	},
	Commercial = {
		names = { "ME_ShopRow", "ME_Restaurant", "ME_StripMall", "ME_ShopRow", "ME_Restaurant" },
		gap = 12,
		setback = 6,
		mailbox = false,
		tree = false,
	},
	Downtown = {
		names = {
			"ME_OfficeTower",
			"ME_ApartmentMidrise",
			"ME_ApartmentTower",
			"ME_ApartmentMidrise",
			"ME_OfficeTower",
			"ME_ApartmentTower",
		},
		gap = 10,
		setback = 4,
		mailbox = false,
		tree = false,
	},
	Industrial = {
		names = { "ME_Warehouse", "ME_IndustrialShed", "ME_IndustrialShed", "ME_Warehouse" },
		gap = 18,
		setback = 10,
		mailbox = false,
		tree = false,
	},
}

local function districtOf(x1: number, z1: number): string?
	if z1 == -5 and x1 >= -280 and x1 < 280 then
		return nil -- depot block: landmarks only
	end
	if z1 < -5 then
		return if x1 < 280 then "Residential" else "Commercial"
	end
	return if x1 < 0 then "Industrial" else "Downtown"
end

-- Walk one block edge from a to b (along `along`), placing catalog items facing `out`.
local cursorIndex: { [string]: number } = {}
-- `depth` is the block's extent behind this edge: a building deeper than that (with its setback)
-- would reach the street on the far side, so that design is skipped on this edge.
local function fillEdge(district: string, a: Vector3, b: Vector3, out: Vector3, depth: number)
	local cat = CATALOGS[district]
	local along = (b - a).Unit
	local length = (b - a).Magnitude
	local yaw = yawToward(out)
	local cursor = 4
	local tries = 0
	while cursor < length and tries < 60 do
		tries += 1
		local i = (cursorIndex[district] or 0) % #cat.names + 1
		local name = cat.names[i]
		local size = mesh(name).Size
		if cursor + size.X > length - 4 then
			break
		end
		if cat.setback + size.Z > depth - 4 then
			cursorIndex[district] = i
			continue
		end
		local base = a + along * (cursor + size.X / 2) - out * (cat.setback + size.Z / 2)
		if isFree(base.X, base.Z, yaw, size, 3) then
			local b2 = place(name, buildings, base.X, base.Z, yaw, GROUND_TOP, true)
			b2:SetAttribute("District", district)
			cursorIndex[district] = i
			local front = base + out * (size.Z / 2 + cat.setback)
			if cat.mailbox then
				local mb = front - out * 1.5 + along * (size.X / 2 - 2)
				place("ME_Mailbox", props, mb.X, mb.Z, yaw, GROUND_TOP, false)
			end
			if cat.tree then
				local t = front - out * (cat.setback * 0.5) - along * (size.X / 2 - 3)
				place(if i % 2 == 0 then "ME_TreeRound" else "ME_TreePine", props, t.X, t.Z, 0, GROUND_TOP, false)
			end
			cursor += size.X + cat.gap
		else
			cursor += 10
		end
	end
end

for i = 1, #AVENUES - 1 do
	for j = 1, #STREETS - 1 do
		local district = districtOf(AVENUES[i], STREETS[j])
		if district then
			local x1, x2 = AVENUES[i] + EDGE, AVENUES[i + 1] - EDGE
			local z1, z2 = STREETS[j] + EDGE, STREETS[j + 1] - EDGE
			-- north edge (street at z1, front toward -Z), south (+Z), west (-X), east (+X)
			fillEdge(district, Vector3.new(x1, 0, z1), Vector3.new(x2, 0, z1), Vector3.new(0, 0, -1), z2 - z1)
			fillEdge(district, Vector3.new(x2, 0, z2), Vector3.new(x1, 0, z2), Vector3.new(0, 0, 1), z2 - z1)
			fillEdge(district, Vector3.new(x1, 0, z2), Vector3.new(x1, 0, z1), Vector3.new(-1, 0, 0), x2 - x1)
			fillEdge(district, Vector3.new(x2, 0, z1), Vector3.new(x2, 0, z2), Vector3.new(1, 0, 0), x2 - x1)
		end
	end
	task.wait()
end

------------------------------------------------------------------------------------------------
-- 3. Neighbourhood park in the residential block between Maple St and the Willow/Aspen avenue
------------------------------------------------------------------------------------------------
do
	local park = Instance.new("Folder")
	park.Name = "Park"
	park.Parent = props
	local cx, cz = -160, -112
	for k = 0, 11 do
		local ang = k / 12 * math.pi * 2
		local r = if k % 2 == 0 then 34 else 26
		local x, z = cx + math.cos(ang) * r, cz + math.sin(ang) * r * 1.6
		if isFree(x, z, 0, Vector3.new(8, 1, 8), 2) then
			place(if k % 3 == 0 then "ME_TreePine" else "ME_TreeRound", park, x, z, 0, GROUND_TOP, false)
		end
	end
	for k = 0, 3 do
		local ang = k / 4 * math.pi * 2 + math.pi / 4
		local x, z = cx + math.cos(ang) * 12, cz + math.sin(ang) * 18
		place("ME_Bench", park, x, z, yawToward(Vector3.new(cx - x, 0, cz - z)), GROUND_TOP, false)
	end
	place("ME_Bush", park, cx, cz, 0, GROUND_TOP, false)
	place("ME_TrashCan", park, cx + 6, cz + 20, 0, GROUND_TOP, false)
end

------------------------------------------------------------------------------------------------
-- 4. Street props along every road segment
------------------------------------------------------------------------------------------------
local GAPS = { -- driveways and drop-offs where nothing may stand on the sidewalk
	{ minX = -50, maxX = 50, minZ = 0, maxZ = 20 },
	{ minX = 110, maxX = 190, minZ = -215, maxZ = -195 },
}
local function inGap(x: number, z: number): boolean
	for _, g in GAPS do
		if x > g.minX and x < g.maxX and z > g.minZ and z < g.maxZ then
			return true
		end
	end
	return false
end
local function nearIntersection(x: number, z: number): boolean
	for _, ax in AVENUES do
		for _, sz in STREETS do
			if math.abs(x - ax) < EDGE + 6 and math.abs(z - sz) < EDGE + 6 then
				return true
			end
		end
	end
	return false
end
local function districtAt(x: number, z: number): string
	if z < -5 then
		return if x < 280 then "Residential" else "Commercial"
	end
	if z < 100 and x > -280 and x < 280 then
		return "Industrial"
	end
	return if x < 0 then "Industrial" else "Downtown"
end

-- The street light's origin is its pole base, at the back of its bounding box: shift the box so
-- the pole stands at the sidewalk point and the arm reaches over the road.
local lightSize = mesh("ME_StreetLight").Size
local function streetLight(x: number, z: number, towardRoad: Vector3)
	local c = Vector3.new(x, 0, z) + towardRoad * (lightSize.Z / 2 - 0.7)
	place("ME_StreetLight", props, c.X, c.Z, yawToward(towardRoad), WALK_TOP, false)
end

local function decorateSide(p: Vector3, towardRoad: Vector3, along: Vector3, k: number)
	-- Main Street (x = 0) does not run through the depot block.
	local onMainInDepot = math.abs(p.X) < EDGE + 1 and p.Z > -5 and p.Z < 100 and towardRoad.X ~= 0
	-- The spacing loops run one step past the last avenue/street; nothing stands beyond the grid.
	local beyond = math.abs(p.X) > AVENUES[#AVENUES] + EDGE or math.abs(p.Z) > STREETS[#STREETS] + EDGE
	if beyond or onMainInDepot or inGap(p.X, p.Z) or nearIntersection(p.X, p.Z) then
		return
	end
	local district = districtAt(p.X - towardRoad.X * 10, p.Z - towardRoad.Z * 10)
	if k % 2 == 0 then
		streetLight(p.X, p.Z, towardRoad)
	elseif district == "Residential" then
		local h = p + towardRoad * 5
		place("ME_FireHydrant", props, h.X, h.Z, yawToward(towardRoad), WALK_TOP, false)
	elseif district == "Downtown" or district == "Commercial" then
		local b = p + along * 3
		if k % 3 == 1 then
			place("ME_BusStopShelter", props, b.X, b.Z, yawToward(towardRoad), WALK_TOP, false)
		else
			place("ME_Bench", props, b.X, b.Z, yawToward(towardRoad), WALK_TOP, false)
			local t = b + along * 5
			place("ME_TrashCan", props, t.X, t.Z, 0, WALK_TOP, false)
		end
	elseif district == "Industrial" then
		place("ME_ParkingSign", props, p.X, p.Z, yawToward(towardRoad), WALK_TOP, false)
	end
end

local SPACING = 56
-- Props stand 1.5 studs inside the sidewalk's outer edge.
local OFFSET = EDGE - 1.5
for _, x in AVENUES do
	local k = 0
	for z = STREETS[1], STREETS[#STREETS], SPACING do
		k += 1
		decorateSide(Vector3.new(x - OFFSET, 0, z), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), k)
		decorateSide(Vector3.new(x + OFFSET, 0, z + SPACING / 2), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), k + 1)
	end
	task.wait()
end
for _, z in STREETS do
	local k = 0
	for x = AVENUES[1], AVENUES[#AVENUES], SPACING do
		k += 1
		decorateSide(Vector3.new(x, 0, z - OFFSET), Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), k)
		decorateSide(Vector3.new(x + SPACING / 2, 0, z + OFFSET), Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), k + 1)
	end
	task.wait()
end

-- Intersections: traffic lights around the depot and Main Street, stop signs elsewhere, and a
-- street-name post on one corner of each.
local SIGNALISED =
	{ ["0|-5"] = true, ["0|-220"] = true, ["-280|-5"] = true, ["280|-5"] = true, ["280|100"] = true, ["0|100"] = true }
for _, ax in AVENUES do
	for _, sz in STREETS do
		if ax == 0 and sz > -5 and sz < 100 then
			continue
		end
		local key = `{ax}|{sz}`
		for _, c in { { -1, -1 }, { 1, 1 } } do
			local px, pz = ax + c[1] * (HALF + 2), sz + c[2] * (HALF + 2)
			if inGap(px, pz) then
				continue
			end
			-- face the traffic arriving along the avenue toward this corner
			local face = Vector3.new(0, 0, c[2])
			place(
				if SIGNALISED[key] then "ME_TrafficLight" else "ME_StopSign",
				props,
				px,
				pz,
				yawToward(face),
				WALK_TOP,
				false
			)
		end
		local nx, nz = ax + (HALF + 2), sz - (HALF + 2)
		if not inGap(nx, nz) then
			place("ME_StreetNameSign", props, nx, nz, 0, WALK_TOP, false)
		end
	end
end

ChangeHistoryService:SetWaypoint("Populate city")
local lines = {}
for name, n in counts do
	table.insert(lines, `{name}={n}`)
end
table.sort(lines)
local skipped = if #depotSkipped > 0 then `\nnot placed (space taken): {table.concat(depotSkipped, ", ")}` else ""
return `{#buildings:GetDescendants()} building instances, {#props:GetDescendants()} prop instances\n`
	.. table.concat(lines, " ")
	.. skipped
