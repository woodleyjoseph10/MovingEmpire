--!strict
-- Places a finished home on its lot: shell, walls you can touch, rooms with furniture, garden. Each home is a different
-- design, described by tools/city/homes/<lot name>.json (written by assets/blender/homes/homes.py; its axes: x to the
-- right seen from inside, y towards the street, floors at 0.4 and 12.4).
-- Meshes come from the uploaded packs and are kept in ServerStorage.AssetLibrary, where the game looks for them too.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityLook = require(script.Parent.CityLook)
local TimeOfDay = require(ReplicatedStorage.Shared.Config.TimeOfDay)

export type Library = { [string]: MeshPart }
type Row = { any }
export type Plan = {
	name: string,
	category: string,
	paint: { number },
	tiles: { number },
	across: number,
	deep: number,
	-- Middle and back edge of the lot in the home's axes.
	cx: number,
	yb: number,
	upper: boolean,
	-- The mesh group, for the two homes that came from the M7 look test; otherwise the home's name.
	mesh: string?,
	colliders: { { number } }, -- x, up, -y, size x, size up, size y, tilt in degrees
	items: { Row }, -- mesh, x, y, storey, yaw, height above the floor, scale
	lamps: { { number } }, -- x, y, storey
	pictures: { { number } }, -- x, y, storey, yaw, width, height
	spots: { { number } }, -- x, y
	props: { Row }, -- mesh, x, y, yaw, scale
	slabs: { Row }, -- kind, x0, x1, y0, y1, runs on to the street
}

-- Library folder -> uploaded pack (assets/AssetManifest.json).
local PACKS: { [string]: number } = {
	VehicleBodies = 129676777040293,
	-- The trucks before those of 2026-12-30: one is the "Golden Truck" figure of the shop.
	GoldenTruck = 102749863820037,
	Hats = 75546739570718,
	Crown = 133729888242682,
	Furniture = 90363446696542,
	Equipment = 110446387359789,
	BuildingParts = 113770653892829,
	Street = 76310187031159,
	Buildings = 98065815373341,
	CityA = 91356887046814,
	CityB = 90284217578148,
	House = 95112937941530,
	Cottage = 74649585773900,
	HomesCedar = 92148710828213,
	HomesElm = 85437841898029,
	HomesPark = 85611515165639,
	HomesEstate = 122379197970745,
	HomesLake = 86391864199399,
	HomesShore = 113391789414849,
	HomesSummit = 140606981242604,
	HomesHill = 72509454257716,
	Sedan = 83673898419718,
	StreetProps = 135500419600811,
	Park = 80045335722227,
	Lit = 78346373863283,
	Downtown = 93964181289649,
	DowntownSouth = 111708594485616,
	Roofs = 93464846581198,
	Nature = 78383739127140,
	Yards = 123426431046112,
	Rows = 121383849119482,
	Details = 121854658047083,
	Lot1 = 72280797027838,
	Lot2 = 111754147680715,
	Lot3 = 125344345038465,
	Lot4 = 115095375698265,
	Lot5 = 78649936805070,
	Lot6 = 70573636627891,
	LotDetails = 99555917004906,
	LotLife = 124351040589794,
}
-- The game copies these while playing (trucks, job items) and cannot add surfaces then: their library copies have them.
local IN_GAME =
	{ "VehicleBodies", "Furniture", "Equipment", "BuildingParts", "LotLife", "Hats", "Crown", "GoldenTruck" }
-- The older pack repeats names of the newer ones (Bench): take only these from it.
local ONLY: { [string]: { string } } = {
	StreetProps = { "ME_StopSign", "ME_BusStopShelter" },
	GoldenTruck = { "ME_StarterTruck" },
}
local FLOORS = { 0.4, 12.4 }
local rgb = Color3.fromRGB
local PAVING: { [string]: { top: number, color: Color3 } } = {
	Drive = { top = 0.07, color = rgb(198, 202, 209) },
	Path = { top = 0.09, color = CityLook.GROUND.path.color },
}
local WOOD, GLASS = rgb(182, 129, 79), rgb(85, 164, 207)
local PICTURES = {
	{ rgb(120, 200, 240), rgb(96, 176, 96) },
	{ rgb(255, 190, 120), rgb(226, 98, 78) },
	{ rgb(250, 170, 170), rgb(130, 100, 200) },
	{ rgb(180, 235, 220), rgb(50, 150, 160) },
	{ rgb(250, 214, 140), rgb(216, 120, 80) },
}

local BuildHome = {}

-- `name`: the lot, e.g. Home_Cedar1.
function BuildHome.plan(name: string): Plan?
	local plans = script.Parent and script.Parent:FindFirstChild("Homes")
	local module = plans and plans:FindFirstChild((name:gsub("^Home_", "")))
	return if module and module:IsA("ModuleScript") then (require :: any)(module) else nil
end

function BuildHome.loadLibrary(): Library
	local root: Instance = ServerStorage:FindFirstChild("AssetLibrary") or Instance.new("Folder")
	root.Name = "AssetLibrary"
	root.Parent = ServerStorage
	local library: Library = {}
	for name, id in PACKS do
		local pack: Instance = root:FindFirstChild(name) or Instance.new("Folder")
		if pack:GetAttribute("AssetId") ~= id then
			local model = assert(InsertService:LoadAsset(id), name)
			pack:ClearAllChildren()
			for _, item in model:GetDescendants() do
				if item:IsA("MeshPart") and (ONLY[name] == nil or table.find(ONLY[name], item.Name)) then
					if name == "VehicleBodies" then
						item:SetAttribute("OwnColors", true)
					end
					item.Parent = pack
				end
			end
			pack.Name = name
			pack:SetAttribute("AssetId", id)
			pack.Parent = root
		end
		for _, item in pack:GetChildren() do
			library[item.Name] = item :: MeshPart
			if table.find(IN_GAME, name) then
				CityLook.dress(item :: MeshPart)
			end
		end
	end
	return library
end

-- A mesh in the frame of its pack (origin on the ground, front -Z; importing turned it round). `tint`: the untextured
-- parts (paint, tiles, glass) take a plain colour.
local function mesh(library: Library, name: string, origin: CFrame, parent: Instance, tint: Color3?): MeshPart
	local source = assert(library[`ME_{name}`], name)
	local part = source:Clone()
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.CFrame = origin * CFrame.Angles(0, math.pi, 0) * CFrame.new(source.Position)
	if tint then
		part.TextureID = ""
		part.Color = tint
	else
		CityLook.dress(part)
	end
	part.Parent = parent
	return part
end

-- One piece standing at `origin`: pieces lie in a row in their pack, so recentre them.
local function prop(library: Library, name: string, origin: CFrame, parent: Instance, scale: number): MeshPart
	local part = mesh(library, name, origin, parent)
	part.Size *= scale
	part.CFrame = origin * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, part.Size.Y / 2, 0)
	return part
end

-- The glowing panes over a building's painted windows, if it has any; DayController shows them at dusk.
local function lit(library: Library, name: string, origin: CFrame, parent: Instance)
	if library[`ME_{name}_Lit`] then
		local part = mesh(library, `{name}_Lit`, origin, parent, TimeOfDay.WINDOW)
		part.Material, part.Transparency, part.CastShadow = Enum.Material.Neon, 1, false
	end
end

-- The roof covers of a building (assets/blender/city/roofs.py), one colour per kind.
local ROOFS: { [string]: Color3 } = {
	Gravel = rgb(209, 213, 221),
	Tar = rgb(122, 132, 153),
	Membrane = rgb(228, 229, 232),
	Deck = rgb(207, 168, 116),
	Sedum = rgb(91, 175, 71),
	Slate = rgb(68, 85, 122),
	SlatePurple = rgb(110, 75, 164),
	Shingle = rgb(217, 117, 95),
	Clay = rgb(194, 74, 67),
	Copper = rgb(67, 150, 145),
	Steel = rgb(189, 197, 208),
	Seam = rgb(106, 126, 167),
	SeamWhite = rgb(228, 229, 232),
	SeamRed = rgb(194, 74, 67),
	SeamGreen = rgb(62, 147, 58),
	SeamNavy = rgb(48, 72, 184),
	SeamOrange = rgb(207, 113, 45),
	SeamPurple = rgb(110, 75, 164),
	SeamMagenta = rgb(181, 73, 132),
	SeamTeal = rgb(44, 133, 126),
}

local function roofs(library: Library, name: string, origin: CFrame, parent: Instance)
	for kind, color in ROOFS do
		if library[`ME_{name}_Roof_{kind}`] then
			mesh(library, `{name}_Roof_{kind}`, origin, parent, color).CastShadow = false
		end
	end
end

-- Boards, ribs or a few raised bricks on the walls (assets/blender/city/details.py).
local function details(library: Library, name: string, origin: CFrame, parent: Instance, wall: Color3)
	for suffix, shade in { Boards = 0.2, Bricks = 0.16 } :: { [string]: number } do
		if library[`ME_{name}_{suffix}`] then
			mesh(library, `{name}_{suffix}`, origin, parent, wall:Lerp(rgb(96, 74, 70), shade)).CastShadow = false
		end
	end
end

local function block(parent: Instance, name: string, cframe: CFrame, size: Vector3, color: Color3?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Material = Enum.Material.SmoothPlastic
	part.CastShadow = false
	part.Size, part.CFrame = size, cframe
	if color then
		part.Color = color
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	else
		part.Transparency = 1
	end
	part.Parent = parent
	return part
end

local function gardenProp(library: Library, name: string, at: CFrame, parent: Instance, scale: number)
	local kind, larger = CityLook.plant(name, at.Position)
	prop(library, kind, at, parent, scale * larger)
	if name == "TreeStreet" then
		block(parent, "Trunk", at * CFrame.new(0, 4, 0), Vector3.new(1.6, 8, 1.6))
	end
end

local function light(parent: Instance, color: Color3, range: number)
	local point = Instance.new("PointLight")
	-- Dim: the light goes through walls, so the lamps of all rooms add up.
	point.Color, point.Range, point.Brightness = color, range, 0.18
	point.Parent = parent
end

-- Low planting along the front wall and bins by the drive, wherever no path, drive, porch or garden piece is.
local function beds(library: Library, plan: Plan, at: (number, number, number, number?) -> CFrame, shell: Model)
	local function free(x: number, y: number, room: number): boolean
		for _, s in plan.slabs do
			if x > s[2] - room and x < s[3] + room and y > s[4] - room and (s[6] or y < s[5] + room) then
				return false
			end
		end
		for _, g in plan.props do
			if math.abs(g[2] - x) < 3 + room and math.abs(g[3] - y) < 2 + room then
				return false
			end
		end
		return math.abs(x - plan.cx) < plan.across / 2 - room
	end
	-- How far the house reaches towards the street at x: anything that stands on the ground there.
	local function front(x: number, half: number): number?
		local far: number? = nil
		for _, c in plan.colliders do
			local y = -c[3] + c[6] / 2
			if math.abs(c[1] - x) < c[4] / 2 + half and c[2] - c[5] / 2 < 3.5 and y < plan.yb + plan.deep - 9 then
				far = math.max(far or y, y)
			end
		end
		return far
	end
	local kinds = if plan.category == "Estate"
		then { "Boxwood", "Boxwood", "Hydrangea" }
		else { "Hydrangea", "GrassTuft", "Boxwood", "GrassTuft" }
	local count = #plan.items
	for x = plan.cx - plan.across / 2 + 4, plan.cx + plan.across / 2 - 4, 3.6 do
		local wall = front(x, 1.8)
		if wall and free(x, wall + 1.7, 1.6) then
			count += 1
			local kind = kinds[count % #kinds + 1]
			prop(
				library,
				kind,
				at(x, 0, wall + 1.7, (count * 70) % 40 - 20),
				shell,
				if kind == "GrassTuft" then 0.8 else 0.62
			).CastShadow =
				false
		end
	end
	for _, s in plan.slabs do
		if s[1] == "Drive" and s[6] then
			local y = plan.yb + plan.deep * 0.62
			for _, x in { s[2] - 2.6, s[3] + 2.6 } do
				if free(x, y, 1) and (front(x, 2) or -math.huge) < y - 2 then
					prop(library, "WheelieBins", at(x, 0, y, 90), shell, 1)
					break
				end
			end
		end
	end
end

-- `lot`: the middle of the lot, -Z at the street. `kerbAt`: from the lot's front edge to the road, at an x in `lot`.
function BuildHome.build(library: Library, plan: Plan, lot: CFrame, kerbAt: (number) -> number, model: Model)
	local frame = lot * CFrame.new(-plan.cx, 0, plan.deep / 2 + plan.yb)
	local function at(x: number, up: number, y: number, yaw: number?): CFrame
		return frame * CFrame.new(x, up, -y) * CFrame.Angles(0, math.rad(yaw or 0), 0)
	end
	local design = plan.mesh or plan.name
	model:SetAttribute("Design", design)
	-- Shell and Interior stay separate: distance models (SLIM) only support parts that never change. Roblox makes them, and
	-- only for a place saved to Roblox with Team Create on.
	local shell, interior = Instance.new("Model"), Instance.new("Model")
	local collision, spots = Instance.new("Folder"), Instance.new("Folder")
	shell.Name, interior.Name, collision.Name, spots.Name = "Shell", "Interior", "Collision", "BoxSpots"
	shell.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
	for _, container in { shell, interior, collision, spots } :: { Instance } do
		container.Parent = model
	end

	local p, t = plan.paint, plan.tiles
	local paint, tiles = rgb(p[1], p[2], p[3]), CityLook.rich(rgb(t[1], t[2], t[3]))
	local siding = CityLook.siding(paint)
	local outside = { "Exterior", "Exterior_Paint", "Exterior_Glass", "Roof", "Roof_Paint", "Roof_Tiles" }
	for _, suffix in outside do
		local name = `{design}_{suffix}`
		if library[`ME_{name}`] then
			local tint = if suffix:find("Paint") then siding.color elseif suffix:find("Tiles") then tiles else nil
			-- Glass is not in the shell: it lights up at dusk, and a distance model only supports parts that never change.
			local glass = suffix:find("Glass") ~= nil
			local part = mesh(library, name, frame, if glass then model else shell, if glass then GLASS else tint)
			if suffix == "Roof_Tiles" and library[`ME_{design}_Roof_Rows`] then
				-- Rows of thick overlapping tiles over a sloping roof (assets/blender/homes/rows.py).
				mesh(library, `{design}_Roof_Rows`, frame, shell, tiles)
			end
			if glass then
				part.Material, part.CastShadow = Enum.Material.Glass, false
				part.Transparency, part.Reflectance = 0.3, 0
			end
		end
	end
	details(library, design, frame, shell, siding.color)
	lit(library, design, frame, model)
	if design ~= plan.name then
		mesh(library, `{plan.name}_Exterior`, frame, shell) -- its fence
	end
	mesh(library, `{design}_Ground`, frame, interior)
	if plan.upper then
		mesh(library, `{design}_Upper`, frame, interior)
	end
	for _, c in plan.colliders do
		local tilt = CFrame.Angles(-math.rad(c[7]), 0, 0)
		local wall =
			block(collision, "Collision", frame * CFrame.new(c[1], c[2], c[3]) * tilt, Vector3.new(c[4], c[5], c[6]))
		-- The camera stays on the player's side of opaque parts only, and the visible walls do not collide. So walls and
		-- floors are opaque, with a mesh scaled to nothing. Glass and railings are thinner: the camera sees through those.
		if c[5] <= 1.5 or math.min(c[4], c[6]) >= 0.9 then
			wall.Transparency = 0
			local unseen = Instance.new("BlockMesh")
			unseen.Scale = Vector3.zero
			unseen.Parent = wall
		end
	end

	-- Furniture keeps its ME_ name: PropertySystem swaps the first match for the job's item.
	for _, i in plan.items do
		local item = prop(library, i[1], at(i[2], FLOORS[i[4]] + i[6], i[3], i[5]), interior, i[7])
		item.CanCollide, item.CanQuery = i[1] ~= "Rug", true
		if i[1] == "TableLamp" or i[1] == "FloorLamp" then
			light(item, rgb(255, 206, 140), 10)
		end
	end
	for _, l in plan.lamps do
		local lamp = prop(library, "CeilingLight", at(l[1], FLOORS[l[3]] + 10.4, l[2]), interior, 1)
		-- Hung below the ceiling so the ceiling is lit too.
		local bulb = Instance.new("Attachment")
		bulb.Position = Vector3.new(0, -3, 0)
		bulb.Parent = lamp
		light(bulb, rgb(255, 226, 184), 20)
	end
	for index, picture in plan.pictures do
		local wall, w, h = at(picture[1], FLOORS[picture[3]] + 6.2, picture[2], picture[4]), picture[5], picture[6]
		local colors = PICTURES[(index + #plan.name + #plan.items) % #PICTURES + 1]
		block(interior, "Picture", wall, Vector3.new(w + 0.5, h + 0.5, 0.22), WOOD)
		block(interior, "Picture", wall * CFrame.new(0, 0, -0.08), Vector3.new(w, h, 0.16), colors[1])
		block(interior, "Picture", wall * CFrame.new(0, -h * 0.3, -0.11), Vector3.new(w, h * 0.4, 0.14), colors[2])
	end
	for index, s in plan.spots do
		-- The bottom face is the floor the item rests on.
		local spot =
			block(spots, string.format("Spot%02d", index), at(s[1], FLOORS[1] + 0.1, s[2]), Vector3.new(2, 0.2, 2))
		spot.CanCollide, spot.CanQuery, spot.CanTouch = false, false, false
	end

	local walkway = false
	for _, s in plan.slabs do
		local paving = PAVING[s[1]]
		local far = s[5]
		if s[6] then
			-- A path stops at the sidewalk, a drive crosses it. The kerb can be a curve: reach it on both sides.
			local kerb = math.max(kerbAt(s[2] - plan.cx), kerbAt(s[3] - plan.cx))
			far += if s[1] == "Drive" then kerb else kerb - CityLayout.CLASSES.Home.sidewalk
		end
		local size = Vector3.new(s[3] - s[2], 0.1, far - s[4])
		local slab = block(shell, s[1], at((s[2] + s[3]) / 2, paving.top - 0.05, (s[4] + far) / 2), size, paving.color)
		if s[6] and not walkway then
			slab.Name = "Walkway" -- the customer waits beside it (JobNpcSystem)
			walkway = true
		end
	end
	for _, g in plan.props do
		gardenProp(library, g[1], at(g[2], 0, g[3], g[4]), shell, g[5])
	end
	-- An office's planting is part of its model.
	if plan.category ~= "Office" then
		beds(library, plan, at, shell)
	end
end

-- A lot whose home is not finished: a small garden.
function BuildHome.garden(library: Library, lot: CFrame, across: number, deep: number, parent: Instance)
	for index, spot in { { -0.3, 0.25 }, { 0.28, 0.3 }, { 0.1, -0.12 }, { -0.33, -0.28 } } do
		local at = lot * CFrame.new(across * spot[1], 0, deep * spot[2]) * CFrame.Angles(0, index * 1.3, 0)
		gardenProp(library, "TreeStreet", at, parent, 0.75 + index * 0.1)
	end
	gardenProp(library, "Bench", lot * CFrame.new(across * 0.3, 0, -deep * 0.3), parent, 1)
	for _, side in { -1, 1 } do
		gardenProp(library, "Planter", lot * CFrame.new(side * 5, 0, -deep * 0.42), parent, 1)
	end
end

-- Text on one face of a part, hidden beyond `distance`.
function BuildHome.write(
	board: BasePart,
	face: Enum.NormalId,
	text: string,
	color: Color3,
	distance: number,
	font: Enum.Font?
)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud = face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 30
	gui.LightInfluence = 0.3
	-- Too small to read beyond this, and every sign costs a draw.
	gui.MaxDistance = distance
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	label.FontFace = Font.fromEnum(font or Enum.Font.GothamBold)
	label.TextScaled, label.TextColor3, label.Text = true, color, text
	label.Parent = gui
end

BuildHome.mesh, BuildHome.prop, BuildHome.block, BuildHome.gardenProp, BuildHome.lit, BuildHome.roofs, BuildHome.details =
	mesh, prop, block, gardenProp, lit, roofs, details

return BuildHome
