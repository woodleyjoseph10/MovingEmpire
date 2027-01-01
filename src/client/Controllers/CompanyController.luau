--!strict
-- The company management window, opened with the tiles on the main screen (every device), the upgrade sign or the
-- reception desk on the player's own lot, C or the gamepad's D-pad left. Goals and Settings are pages of it.
-- Shows the mirrored state against the shared catalogs and sends CompanyAction
-- requests; the server re-checks every one (prices, levels, roster size, ownership).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Base = require(ReplicatedStorage.Shared.Config.Base)
local BaseController = require(script.Parent.BaseController)
local Bonuses = require(ReplicatedStorage.Shared.Logic.Bonuses)
local Brand = require(ReplicatedStorage.Shared.Util.Brand)
local Business = require(ReplicatedStorage.Shared.Logic.Business)
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local CompanyMenu = require(script.Parent.Parent.UI.CompanyMenu)
local CompanyName = require(ReplicatedStorage.Shared.Logic.CompanyName)
local ContractPanel = require(script.Parent.Parent.UI.ContractPanel)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Dispatch = require(ReplicatedStorage.Shared.Logic.Dispatch)
local Districts = require(ReplicatedStorage.Shared.Config.Districts)
local Dress = require(ReplicatedStorage.Shared.Util.Dress)
local Employees = require(ReplicatedStorage.Shared.Config.Employees)
local Equipment = require(ReplicatedStorage.Shared.Config.Equipment)
local Language = require(script.Parent.Parent.UI.Language)
local LooksController = require(script.Parent.LooksController)
local Objectives = require(ReplicatedStorage.Shared.Config.Objectives)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Widgets = require(script.Parent.Parent.UI.Widgets)
local Window = require(script.Parent.Parent.UI.Window)

type PageName = CompanyMenu.PageName

local CONFIRM_SECONDS = 3
-- Jobs to choose from for a driver, the best paid ones.
local DRIVER_JOBS = 3
local SIGN_TAG = "UpgradePrompt"

local localPlayer = Players.LocalPlayer
local COLORS = Widgets.COLORS

local CompanyController = {}

local menu: CompanyMenu.CompanyMenu? = nil
local currentPage: PageName = "Overview"
local confirmFireId: string? = nil
local confirmFireUntil = 0
-- What was typed as the company's name but not saved yet.
local nameDraft: string? = nil
-- The truck in the bay of the Trucks page; nil is the one being driven.
local viewedTruck: string? = nil

local function send(action: Types.CompanyActionKind, id: string)
	ClientNet.fireCompanyAction({ action = action, id = id })
end

local function toSet(ids: { string }): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, id in ids do
		set[id] = true
	end
	return set
end

-- A row of buttons at the bottom of a card, sharing its width.
local function buttonRow(card: Instance, order: number): Frame
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 46)
	row.BackgroundTransparency = 1
	row.Parent = card
	Widgets.list(row, 8, true).HorizontalFlex = Enum.UIFlexAlignment.Fill
	return row
end

local function statusButton(row: Frame, text: string, color: Color3, onClick: (() -> ())?): TextButton
	local b = Widgets.button(row, text, color, 60, 42)
	b.TextSize = if Widgets.isCompact() then 15 else 18
	if onClick then
		b.Activated:Connect(function()
			onClick()
		end)
	end
	return b
end

-- A button that costs money: green when there is enough of it.
local function buyButton(row: Frame, verb: string, price: number, money: number, onClick: () -> ())
	statusButton(
		row,
		`{Language.text(verb)} {Widgets.money(price)}`,
		if money >= price then COLORS.accept else COLORS.disabled,
		onClick
	)
end

-- A title between cards, on a strip of tape.
local function heading(content: Instance, text: string, order: number)
	Widgets.tape(content, string.upper(text), if Widgets.isCompact() then 13 else 17).LayoutOrder = order
end

-- What a page is about, written on the cardboard.
local function lede(content: Instance, text: string, order: number)
	Widgets.label(content, text, if Widgets.isCompact() then 13 else 16, true, COLORS.tapeText).LayoutOrder = order
end

local function line(
	card: Instance,
	text: string,
	order: number,
	size: number?,
	color: Color3?,
	bold: boolean?
): TextLabel
	local fontSize = (size or 13) + (if Widgets.isCompact() then 0 else 2)
	local l = Widgets.label(card, text, fontSize, bold, color or COLORS.inkSoft)
	if bold and (size or 13) >= 16 then
		-- Card titles use the display font.
		l.FontFace = Widgets.FONTS.display
	end
	l.LayoutOrder = order
	return l
end

-- A card with a coloured band on top for its name, and room for something small at the right end of the band. Returns
-- the part to fill.
local function bandCard(
	parent: Instance,
	order: number,
	share: number,
	name: string,
	color: Color3,
	right: string?,
	locked: boolean?
): Frame
	local compact = Widgets.isCompact()
	local card = Widgets.card(parent, order, if locked then COLORS.paperOff else nil)
	card.Name = name
	card.Size = Widgets.share(share)
	local padding = card:FindFirstChildOfClass("UIPadding")
	if padding then
		padding:Destroy()
	end
	local band = Instance.new("Frame")
	band.Name = "Band"
	band.Size = UDim2.new(1, 0, 0, if compact then 28 else 38)
	band.BackgroundColor3 = if locked then COLORS.disabled else color
	band.Parent = card
	Widgets.corner(band, 9)
	Widgets.stroke(band, COLORS.outline, 3)
	Widgets.shade(band, 0.12)
	Widgets.padding(band, 0, 12)
	local title = Widgets.title(band, name, if compact then 15 else 20)
	title.AutomaticSize, title.Size = Enum.AutomaticSize.None, UDim2.fromScale(1, 1)
	if right then
		local small = Widgets.title(
			band,
			right,
			if compact then 14 else 18,
			if string.find(right, "★") then COLORS.gold else nil
		)
		small.AutomaticSize, small.Size = Enum.AutomaticSize.None, UDim2.fromScale(1, 1)
		small.TextXAlignment = Enum.TextXAlignment.Right
	end
	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.LayoutOrder = 1
	inner.Size, inner.AutomaticSize = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y
	inner.BackgroundTransparency = 1
	inner.Parent = card
	Widgets.list(inner, 6)
	Widgets.padding(inner, if compact then 4 else 8, if compact then 9 else 12)
	return inner
end

-- A picture on cardboard at the left, text beside it. Returns the part for the text.
local function pictured(parent: Instance, icon: string, size: number): Frame
	local both = Instance.new("Frame")
	both.Size, both.AutomaticSize = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y
	both.BackgroundTransparency = 1
	both.LayoutOrder = 1
	both.Parent = parent
	local photo = Instance.new("Frame")
	photo.Name = "Photo"
	photo.Size = UDim2.fromOffset(size, size)
	photo.BackgroundColor3 = COLORS.kraft
	photo.Parent = both
	Widgets.corner(photo, 7)
	Widgets.stroke(photo, COLORS.outline, 2)
	local picture = Widgets.icon(photo, icon, size - 6)
	picture.Position = UDim2.fromOffset(3, 3)
	local text = Instance.new("Frame")
	text.Position = UDim2.fromOffset(size + 10, 0)
	text.Size, text.AutomaticSize = UDim2.new(1, -size - 10, 0, 0), Enum.AutomaticSize.Y
	text.BackgroundTransparency = 1
	text.Parent = both
	Widgets.list(text, 3)
	return text
end

local function bonusSummary(bonuses: Bonuses.Totals): string
	local parts: { string } = {}
	if bonuses.payoutBonus > 0 then
		table.insert(parts, `Pay {Widgets.percent(bonuses.payoutBonus)}`)
	end
	if bonuses.xpBonus > 0 then
		table.insert(parts, `XP {Widgets.percent(bonuses.xpBonus)}`)
	end
	if bonuses.carrySpeedBonus > 0 then
		table.insert(parts, `Carry speed {Widgets.percent(bonuses.carrySpeedBonus)}`)
	end
	if bonuses.truckSpeedBonus > 0 then
		table.insert(parts, `Truck speed {Widgets.percent(bonuses.truckSpeedBonus)}`)
	end
	if bonuses.extraStack > 0 then
		table.insert(parts, `Boxes stack +{bonuses.extraStack}`)
	end
	if bonuses.towSeconds > 0 then
		table.insert(parts, `Free tow {bonuses.towSeconds // 60} min sooner`)
	end
	return if #parts > 0 then Language.join(parts, " · ") else "None yet: buy equipment and hire a crew."
end

local function effectText(effect: Equipment.Effect, times: number): string
	local parts: { string } = {}
	if effect.payoutBonus then
		table.insert(parts, `Pay {Widgets.percent(effect.payoutBonus * times)}`)
	end
	if effect.xpBonus then
		table.insert(parts, `XP {Widgets.percent(effect.xpBonus * times)}`)
	end
	if effect.carrySpeedBonus then
		table.insert(parts, `Carry speed {Widgets.percent(effect.carrySpeedBonus * times)}`)
	end
	if effect.truckSpeedBonus then
		table.insert(parts, `Truck speed {Widgets.percent(effect.truckSpeedBonus * times)}`)
	end
	if effect.extraStack then
		table.insert(parts, `Boxes stack +{effect.extraStack * times}`)
	end
	if effect.towSeconds then
		table.insert(parts, `Free tow {effect.towSeconds * times // 60} min sooner`)
	end
	return Language.join(parts, " · ")
end

-- The company's name, for the sign over the gate. The server lets Roblox check it.
local function renderName(content: Instance, current: string)
	local card = bandCard(content, 1, 1, "Company name", COLORS.accent)
	local row = buttonRow(card, 2)
	local box = Widgets.input(row, nameDraft or current, CompanyName.default(localPlayer.DisplayName))
	box.Size = UDim2.new(1, -140, 0, 42)
	local hint = Widgets.label(
		card,
		`{CompanyName.MIN} to {CompanyName.MAX} letters, on the sign over your gate. Leave it empty for your own name.`,
		if Widgets.isCompact() then 13 else 15,
		false,
		COLORS.inkSoft
	)
	hint.LayoutOrder = 3
	local function save()
		local name = CompanyName.clean(box.Text)
		if name == nil then
			hint.TextColor3 = COLORS.danger
		elseif name ~= current then
			send("Rename", name)
		end
	end
	box:GetPropertyChangedSignal("Text"):Connect(function()
		nameDraft = box.Text
	end)
	box.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			save()
		end
	end)
	local button = Widgets.button(row, "Save", COLORS.accept, 110, 42)
	button.LayoutOrder = 2
	button.Activated:Connect(save)
end

local function renderOverview(content: ScrollingFrame, state: Types.PlayerStateView)
	local company = state.company
	local business = state.business
	local compact = Widgets.isCompact()

	-- The way to the next level, with what waits there.
	local level = bandCard(
		content,
		1,
		1,
		`Company level {company.level}`,
		COLORS.action,
		if company.isMaxLevel
			then `{Widgets.count(company.totalXp)} XP`
			else `{Widgets.count(company.xpIntoLevel)} / {Widgets.count(company.xpForLevel)} XP`
	)
	Widgets.padding(level, if compact then 10 else 14, if compact then 14 else 20)
	local road, setShare = Widgets.road(level, if compact then 18 else 26, 1)
	road.Name = "LevelRoad"
	setShare(if company.isMaxLevel then 1 else company.xpIntoLevel / math.max(company.xpForLevel, 1))
	local nextUnlock = Business.nextUnlock(company.level)
	if nextUnlock then
		line(level, `At level {nextUnlock.level}: {Language.join(nextUnlock.names, ", ")}`, 2, 14, COLORS.inkGold, true)
	end

	local both = Widgets.columns(content, 2)
	local stats = bandCard(both, 1, 2, "The books", COLORS.positive)
	line(stats, `{Widgets.money(company.lifetimeEarnings)} earned`, 1, 17, COLORS.inkMoney, true)
	line(stats, `{company.contractsCompleted} jobs completed`, 2, 15, COLORS.ink, true)
	line(stats, `Wages: {Widgets.money(business.bonuses.wagesPerJob)} per job`, 3)

	local ops = bandCard(both, 2, 2, "Next job", COLORS.purple)
	local truck = Vehicles.get(business.selectedVehicle)
	local cargo = Business.truckCargo(business.selectedVehicle, business.bonuses.extraStack)
	line(ops, if truck then truck.displayName else "?", 1, 17, COLORS.ink, true)
	line(
		ops,
		`Fits {if cargo then Language.text(Business.cargoText(cargo)) else "?"} · crew {#business.employees} / {business.employeeCapacity}`,
		2
	)
	line(ops, `Bonuses: {bonusSummary(business.bonuses)}`, 3, 13, COLORS.inkGold, true)
	renderName(content, company.name)
end

-- A scale model of what comes next on the player's own lot (LotSystem sends it). Nothing left to build: the icon.
local function planPicture(parent: Instance, track: string, upgrade: Base.Step?, size: UDim2)
	local plans = localPlayer:WaitForChild("PlayerGui"):FindFirstChild("BasePlans")
	local design = if upgrade and plans then plans:FindFirstChild(track) else nil
	if design == nil or not design:IsA("Model") then
		local picture = Widgets.icon(parent, if track == "Office" then "office" else "garage", 0)
		picture.Size = size
		return
	end
	local view = Instance.new("ViewportFrame")
	view.Name = "Picture"
	view.Size = size
	view.BackgroundTransparency = 1
	view.Ambient, view.LightColor = Color3.fromRGB(170, 178, 200), Color3.fromRGB(255, 246, 228)
	view.LightDirection = Vector3.new(-0.6, -1, 0.7)
	view.Parent = parent
	-- Faint lines like on the paper of an architect.
	for index = 1, 11 do
		local upright = index <= 7
		local at = if upright then index / 8 else (index - 7) / 5
		local rule = Instance.new("Frame")
		rule.Name = "Rule"
		rule.Position = if upright then UDim2.fromScale(at, 0) else UDim2.fromScale(0, at)
		rule.Size = if upright then UDim2.new(0, 1, 1, 0) else UDim2.new(1, 0, 0, 1)
		rule.BackgroundColor3, rule.BackgroundTransparency = Color3.fromRGB(190, 215, 255), 0.75
		rule.BorderSizePixel = 0
		rule.ZIndex = 0
		rule.Parent = view
	end
	local model = design:Clone()
	local middle, extent = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 25
	-- From the street, like everybody sees it, and from a little above.
	local lot = BaseController.ownLot()
	local street = if lot then BaseController.street(lot) else -Vector3.zAxis
	local way = (street + street:Cross(Vector3.yAxis) * 0.75 + Vector3.new(0, 0.55, 0)).Unit
	if track == "Yard" and upgrade and lot then
		-- A yard is only lines on the ground: show it full, a truck in every bay.
		way = (street + street:Cross(Vector3.yAxis) * 0.35 + Vector3.new(0, 0.7, 0)).Unit
		local slab = Instance.new("Part")
		slab.Size = Vector3.new(extent.X + 6, 0.1, extent.Z + 6)
		slab.CFrame = CFrame.new(middle.Position.X, 0, middle.Position.Z)
		slab.Color = COLORS.road
		slab.Parent = model
		local spawns, trucks = lot:FindFirstChild("TruckSpawns"), Vehicles.list()
		for number = 1, upgrade.bays do
			local bay = spawns and spawns:FindFirstChild(`Spot{number}`)
			local truck = LooksController.truckModel(trucks[(number - 1) % #trucks + 1].id)
			if truck and bay and bay:IsA("BasePart") then
				truck:PivotTo(bay.CFrame * CFrame.new(0, truck:GetExtentsSize().Y / 2, 0) * truck:GetPivot().Rotation)
				truck.Parent = model
			end
		end
	end
	camera.CFrame = CFrame.lookAt(
		middle.Position + way * extent.Magnitude * (if track == "Yard" then 1.75 else 1.8),
		middle.Position
	)
	camera.Parent = view
	view.CurrentCamera = camera
	model.Parent = view
end

local TRACK_NAMES = { Office = "Office", Yard = "Truck yard" }
local BLUEPRINT = Color3.fromRGB(34, 84, 176)

-- Building plans: what stands on the lot, the steps so far, and what comes next.
local function renderBase(content: ScrollingFrame, state: Types.PlayerStateView)
	local base = state.business.base
	local compact = Widgets.isCompact()
	lede(content, "Build up your lot on Depot Avenue. Everyone in the city sees it.", 2)
	for index, track in Base.TRACKS do
		local current, upgrade = Base.current(base, track), Base.next(base, track)
		local plan = Widgets.card(content, 10 + index, BLUEPRINT)
		plan.Name = track
		Widgets.stroke(plan, Color3.fromRGB(150, 190, 255), 2, 0.35).BorderStrokePosition =
			Enum.BorderStrokePosition.Inner
		local both = Instance.new("Frame")
		both.Size, both.AutomaticSize = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y
		both.BackgroundTransparency = 1
		both.Parent = plan
		local width = if compact then 150 else 260
		planPicture(
			both,
			track,
			upgrade,
			if compact then UDim2.fromOffset(width, 124) else UDim2.fromOffset(width, 190)
		)
		local text = Instance.new("Frame")
		text.Position = UDim2.fromOffset(width + 14, 0)
		text.Size, text.AutomaticSize = UDim2.new(1, -width - 14, 0, 0), Enum.AutomaticSize.Y
		text.BackgroundTransparency = 1
		text.Parent = both
		Widgets.list(text, if compact then 4 else 8)

		-- One square per step: done, the next one, later ones.
		local steps = Instance.new("Frame")
		steps.Name = "Steps"
		steps.LayoutOrder = 1
		steps.Size = UDim2.new(1, 0, 0, if compact then 22 else 30)
		steps.BackgroundTransparency = 1
		steps.Parent = text
		Widgets.list(steps, 5, true)
		local name = Widgets.inline(steps, TRACK_NAMES[track], if compact then 15 else 20)
		name.LayoutOrder = 0
		for _, step in Base.STEPS[track] do
			local square = Instance.new("TextLabel")
			square.Name = step.id
			square.LayoutOrder = step.index
			square.Size = if compact then UDim2.fromOffset(20, 20) else UDim2.fromOffset(28, 28)
			square.BackgroundColor3 = if step.index <= current.index
				then COLORS.accept
				elseif step.index == current.index + 1 then COLORS.tabActive
				else COLORS.track
			square.FontFace = Widgets.FONTS.display
			square.TextSize = if compact then 12 else 16
			square.TextColor3 = COLORS.text
			square.Text = if step.index <= current.index then "✓" else tostring(step.index)
			square.Parent = steps
			Widgets.corner(square, 6)
			Widgets.stroke(square, COLORS.outline, 2)
		end

		local shown = upgrade or current
		local big = Widgets.title(text, shown.displayName, if compact then 18 else 28)
		big.LayoutOrder = 2
		Widgets.label(text, shown.description, if compact then 13 else 17, true, COLORS.gold).LayoutOrder = 3
		local row = buttonRow(text, 4)
		if upgrade == nil then
			statusButton(row, "✓ All built", COLORS.positive, nil)
		elseif state.company.level < upgrade.requiredLevel then
			statusButton(row, `Level {upgrade.requiredLevel}`, COLORS.disabled, nil)
		else
			buyButton(row, "Build", upgrade.price, state.money, function()
				send("UpgradeBase", upgrade.id)
			end)
		end
	end
end

-- The truck itself, in the paint and logo the player chose.
local function truckPicture(
	parent: Instance,
	vehicleId: string,
	state: Types.PlayerStateView,
	distance: number
): ViewportFrame
	local view = Instance.new("ViewportFrame")
	view.Name = "Picture"
	view.BackgroundTransparency = 1
	view.Ambient, view.LightColor = Color3.fromRGB(176, 180, 196), Color3.fromRGB(255, 246, 228)
	view.LightDirection = Vector3.new(-0.5, -0.8, 1)
	view.Parent = parent
	local truck = LooksController.truckModel(vehicleId)
	if truck == nil then
		return view
	end
	Dress.paint(truck, state.business.looks.worn.Paint)
	Brand.trucks(truck, state.business.looks.worn)
	local size = truck:GetExtentsSize()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = CFrame.lookAt(Vector3.new(-0.95, 0.5, -1).Unit * size.Magnitude * distance, Vector3.zero)
	camera.Parent = view
	view.CurrentCamera = camera
	truck.Parent = view
	return view
end

-- What a truck can do, each from 0 to 1 beside the best of all trucks, and as text.
type Skill = { name: string, share: number, text: string }
local function skillsOf(vehicle: Vehicles.VehicleDefinition, extraStack: number): { Skill }
	local function room(id: string): number
		local cargo = Business.truckCargo(id, extraStack)
		return if cargo then cargo.width * cargo.length * cargo.stack else 0
	end
	local best = { room = 1, speed = 1, pickup = 1, brakes = 1, turn = math.huge }
	for _, other in Vehicles.list() do
		best.room = math.max(best.room, room(other.id))
		best.speed = math.max(best.speed, other.maxSpeed)
		best.pickup = math.max(best.pickup, other.acceleration)
		best.brakes = math.max(best.brakes, other.braking)
		best.turn = math.min(best.turn, other.turnRadius)
	end
	local cargo = Business.truckCargo(vehicle.id, extraStack)
	return {
		{
			name = "Cargo",
			share = room(vehicle.id) / best.room,
			text = if cargo then `{cargo.width} x {cargo.length} x {cargo.stack}` else "?",
		},
		{ name = "Speed", share = vehicle.maxSpeed / best.speed, text = tostring(vehicle.maxSpeed) },
		{ name = "Acceleration", share = vehicle.acceleration / best.pickup, text = tostring(vehicle.acceleration) },
		{ name = "Brakes", share = vehicle.braking / best.brakes, text = tostring(vehicle.braking) },
		{ name = "Turning", share = best.turn / vehicle.turnRadius, text = tostring(vehicle.turnRadius) },
	}
end

-- A bay of the yard with one truck in it, its data sheet, and all trucks in a row below.
local function renderFleet(content: ScrollingFrame, state: Types.PlayerStateView)
	local business = state.business
	local owned = toSet(business.ownedVehicles)
	local bays = Base.bays(business.base)
	local compact = Widgets.isCompact()
	local vehicle = Vehicles.get(viewedTruck or business.selectedVehicle)
	if vehicle == nil then
		return
	end
	local isOwned = owned[vehicle.id] == true
	local locked = state.company.level < vehicle.requiredLevel
	local row = if compact then 50 else 96
	local page = Instance.new("Frame")
	page.Name = "Garage"
	page.LayoutOrder = 1
	page.Size = UDim2.new(1, 0, 1, -12)
	page.BackgroundTransparency = 1
	page.Parent = content
	-- On very low screens the page scrolls instead of the sheet losing rows.
	local low = Instance.new("UISizeConstraint")
	low.MinSize = Vector2.new(0, if compact then 222 else 0)
	low.Parent = page

	local bay = Instance.new("Frame")
	bay.Name = "Bay"
	bay.Size = UDim2.new(0.54, 0, 1, -row - 14)
	bay.BackgroundColor3 = COLORS.road
	bay.ClipsDescendants = true
	bay.Parent = page
	Widgets.corner(bay, 10)
	Widgets.stroke(bay, COLORS.outline, 3)
	for side = -1, 1, 2 do
		-- The painted lines of the bay, wider towards the viewer.
		local paint = Instance.new("Frame")
		paint.Name = "Paint"
		paint.AnchorPoint = Vector2.new(0.5, 0.5)
		paint.Position = UDim2.fromScale(0.5 + side * 0.41, 0.66)
		paint.Size = UDim2.new(0, if compact then 6 else 10, 0.9, 0)
		paint.Rotation = -side * 16
		paint.BackgroundColor3 = COLORS.gold
		paint.BackgroundTransparency = 0.15
		paint.BorderSizePixel = 0
		paint.Parent = bay
	end
	local view = truckPicture(bay, vehicle.id, state, 1.75)
	view.Size = UDim2.new(1, 0, 1, if compact then -14 else -20)
	view.Position = UDim2.fromOffset(0, if compact then 14 else 20)
	local yard = Widgets.tape(bay, `YARD {#business.ownedVehicles} / {bays}`, if compact then 12 else 15)
	yard.Position = UDim2.fromOffset(8, if compact then 7 else 12)
	if isOwned then
		local yours = Widgets.stamp(bay, "YOURS", if compact then 13 else 20, COLORS.money)
		yours.AnchorPoint = Vector2.new(1, 0)
		yours.Position = UDim2.new(1, -12, 0, if compact then 8 else 14)
	end

	local sheet = Widgets.card(page, 1, if locked then COLORS.paperOff else nil)
	sheet.Name = "Sheet"
	sheet.AutomaticSize = Enum.AutomaticSize.None
	sheet.Position = UDim2.new(0.54, 12, 0, 0)
	sheet.Size = UDim2.new(0.46, -12, 1, -row - 14)
	local spacing = sheet:FindFirstChildOfClass("UIListLayout")
	if spacing then
		spacing.Padding = UDim.new(0, if compact then 1 else 5)
	end
	if compact then
		local inside = sheet:FindFirstChildOfClass("UIPadding")
		if inside then
			inside.PaddingTop, inside.PaddingBottom = UDim.new(0, 5), UDim.new(0, 5)
		end
	end
	Widgets.heading(sheet, vehicle.displayName, if compact then 17 else 27).LayoutOrder = 1
	if not compact then
		Widgets.label(sheet, vehicle.description, 15, false, COLORS.inkSoft).LayoutOrder = 2
	end
	for index, skill in skillsOf(vehicle, business.bonuses.extraStack) do
		local entry = Instance.new("Frame")
		entry.Name = skill.name
		entry.LayoutOrder = 2 + index
		entry.Size = UDim2.new(1, 0, 0, if compact then 14 else 27)
		entry.BackgroundTransparency = 1
		entry.Parent = sheet
		local size = if compact then 12 else 16
		local name = Widgets.label(entry, skill.name, size, true)
		name.AutomaticSize, name.Size, name.TextWrapped = Enum.AutomaticSize.X, UDim2.fromScale(0, 1), false
		local bar, fill = Widgets.bar(entry, if compact then 8 else 13, COLORS.accent)
		bar.AnchorPoint = Vector2.new(0, 0.5)
		bar.Position = UDim2.new(0, if compact then 52 else 74, 0.5, 0)
		bar.Size = UDim2.new(1, if compact then -130 else -178, 0, if compact then 8 else 13)
		fill.Size = UDim2.fromScale(math.clamp(skill.share, 0, 1), 1)
		Widgets.fit(name, entry, if compact then 84 else 112, bar) -- what the bar leaves on its left, and a gap
		local value = Widgets.label(entry, skill.text, size, true, COLORS.inkSoft)
		value.AutomaticSize, value.Size = Enum.AutomaticSize.None, UDim2.fromScale(1, 1)
		value.TextXAlignment = Enum.TextXAlignment.Right
	end
	-- The button stands at the bottom of the sheet, whatever is above it.
	local foot = Instance.new("Frame")
	foot.Name = "Foot"
	foot.AnchorPoint = Vector2.new(0, 1)
	foot.Position = UDim2.new(0.54, 26, 1, -row - 14 - (if compact then 7 else 12))
	foot.Size = UDim2.new(0.46, -40, 0, 46)
	foot.BackgroundTransparency = 1
	foot.ZIndex = 2
	foot.Parent = page
	local buttons = buttonRow(foot, 1)
	if isOwned and business.selectedVehicle == vehicle.id then
		statusButton(buttons, "✓ Your truck", COLORS.positive, nil)
	elseif isOwned then
		statusButton(buttons, "Drive this one", COLORS.action, function()
			send("SelectVehicle", vehicle.id)
		end)
	elseif locked then
		statusButton(buttons, `Level {vehicle.requiredLevel}`, COLORS.disabled, nil)
	elseif #business.ownedVehicles >= bays then
		statusButton(buttons, "Yard full: upgrade", COLORS.action, function()
			CompanyController.show("Base")
		end)
	else
		buyButton(buttons, "Buy", vehicle.price, state.money, function()
			send("BuyVehicle", vehicle.id)
		end)
	end

	local all = Instance.new("Frame")
	all.Name = "All"
	all.AnchorPoint = Vector2.new(0, 1)
	all.Position = UDim2.fromScale(0, 1)
	all.Size = UDim2.new(1, 0, 0, row)
	all.BackgroundTransparency = 1
	all.Parent = page
	Widgets.list(all, 8, true).HorizontalFlex = Enum.UIFlexAlignment.Fill
	for index, other in Vehicles.list() do
		local has = owned[other.id] == true
		local button = Widgets.button(
			all,
			"",
			if other.id == vehicle.id then COLORS.tabActive elseif has then COLORS.kraftDark else COLORS.disabled,
			60,
			row - 6
		)
		button.Name = other.id
		button.LayoutOrder = index
		local small = truckPicture(button, other.id, state, 1.25)
		small.Size = UDim2.new(1, 0, 1, if compact then -12 else -20)
		local word = Widgets.inline(
			button,
			if other.id == business.selectedVehicle
				then "✓ Driving"
				elseif has then "Yours"
				elseif state.company.level < other.requiredLevel then `Level {other.requiredLevel}`
				else Widgets.money(other.price),
			if compact then 12 else 16,
			if has then nil else COLORS.gold
		)
		word.AnchorPoint = Vector2.new(0.5, 1)
		word.Position = UDim2.new(0.5, 0, 1, -3)
		word.TextXAlignment = Enum.TextXAlignment.Center
		button.Activated:Connect(function()
			viewedTruck = other.id
			CompanyController.render()
		end)
	end
end

local function stars(skill: number): string
	return string.rep("★", skill) .. string.rep("☆", Employees.MAX_SKILL - skill)
end

-- The roads of the drivers that are out, moved on every second.
type Running = { trip: Dispatch.Trip, setShare: (number, boolean?) -> (), label: TextLabel }
local running: { Running } = {}

local function updateRunning()
	local now = Workspace:GetServerTimeNow()
	for _, entry in running do
		local trip = entry.trip
		local left = math.max(0, trip.endsAt - now)
		entry.setShare(1 - left / math.max(1, trip.endsAt - trip.startedAt))
		entry.label.Text = `+{Widgets.money(trip.pay)} in {ContractPanel.clock(left)}`
	end
end

-- A driver's own jobs: the one they are on, or the ones they can be sent on.
local function renderDriver(card: Frame, beside: Frame, state: Types.PlayerStateView, employee: Types.EmployeeView)
	local business = state.business
	local buttons = card:FindFirstChild("Buttons") :: Frame
	local trip = Dispatch.tripOf(business.trips, employee.id)
	if trip then
		local template, vehicle = Contracts.get(trip.templateId), Vehicles.get(trip.vehicleId)
		line(
			beside,
			`On a {if template then template.title else "job"} with the {if vehicle
				then vehicle.displayName
				else "truck"}`,
			4,
			14,
			COLORS.ink,
			true
		)
		local label = Widgets.heading(beside, "", if Widgets.isCompact() then 14 else 17, COLORS.inkMoney)
		label.LayoutOrder = 5
		local lane = Instance.new("Frame")
		lane.LayoutOrder = 6
		lane.Size = UDim2.new(1, 0, 0, if Widgets.isCompact() then 20 else 30)
		lane.BackgroundTransparency = 1
		lane.Parent = beside
		local road, setShare = Widgets.road(lane, if Widgets.isCompact() then 12 else 18)
		road.Position = UDim2.fromOffset(0, if Widgets.isCompact() then 6 else 8)
		table.insert(running, { trip = trip, setShare = setShare, label = label })
		statusButton(
			buttons,
			if trip.again then "Repeat: On" else "Repeat: Off",
			if trip.again then COLORS.accept else COLORS.tab,
			function()
				send("Dispatch", employee.id)
			end
		)
		return
	end
	local jobs = Dispatch.jobs({
		level = state.company.level,
		districts = toSet(business.districts),
		employees = business.employees,
		owned = toSet(business.ownedVehicles),
		selected = business.selectedVehicle,
		extraStack = business.bonuses.extraStack,
		trips = business.trips,
	}, employee.skill)
	if #jobs == 0 then
		line(beside, "Can do jobs without you, but needs a free truck.", 4, 13, COLORS.inkGold, true)
		statusButton(buttons, "Get a truck", COLORS.action, function()
			CompanyController.show("Fleet")
		end)
		return
	end
	line(card, "Send out on jobs, again and again until you say stop:", 4, 14, COLORS.ink, true)
	local row = buttonRow(card, 5)
	row.Size = UDim2.new(1, 0, 0, 58)
	for index = 1, math.min(#jobs, DRIVER_JOBS) do
		local job = jobs[index]
		local button = statusButton(
			row,
			`{Language.text(job.template.title)}\n+{Widgets.money(job.terms.pay)} · {ContractPanel.clock(
				job.terms.seconds
			)}`,
			COLORS.accept,
			function()
				send("Dispatch", `{employee.id}|{job.template.id}`)
			end
		)
		button.Size = UDim2.fromOffset(60, 54)
		button.TextSize = if Widgets.isCompact() then 13 else 16
		button.LayoutOrder = index
	end
end

local ROLE_COLORS: { [string]: Color3 } = {
	Mover = COLORS.accent,
	Packer = COLORS.purple,
	Driver = COLORS.action,
	Dispatcher = COLORS.positive,
}

-- Name badges: the crew, then who can be hired.
local function renderCrew(content: ScrollingFrame, state: Types.PlayerStateView)
	local business = state.business
	local photo = if Widgets.isCompact() then 54 else 84
	lede(
		content,
		`Crew {#business.employees} / {business.employeeCapacity} · wages {Widgets.money(business.bonuses.wagesPerJob)} per job · each training: {Employees.PACE_PER_TRAINING * 100}% faster on their feet`,
		2
	)
	local crew = Widgets.columns(content, 3)
	for index, employee in business.employees do
		local role = Employees.getRole(employee.role)
		if role then
			local drives = employee.role == Dispatch.ROLE
			local card = bandCard(
				crew,
				index,
				if drives then 1 else 2,
				role.displayName,
				ROLE_COLORS[role.id] or COLORS.action,
				stars(employee.skill)
			)
			local text = pictured(card, role.icon, photo)
			line(text, employee.name, 1, 18, COLORS.ink, true).AutoLocalize = false
			line(text, effectText(role.perSkill, employee.skill), 2, 13, COLORS.inkGold, true)
			line(text, `Wage {Widgets.money(role.wagePerSkill * employee.skill)} per job`, 3)
			local row = buttonRow(card, 10) -- below a driver's jobs
			row.Name = "Buttons"
			if drives then
				-- Two columns: who it is, and what they are doing.
				text.Size = UDim2.new(0.36, -photo - 10, 0, 0)
				local beside = Instance.new("Frame")
				beside.Position = UDim2.fromScale(0.38, 0)
				beside.Size, beside.AutomaticSize = UDim2.fromScale(0.62, 0), Enum.AutomaticSize.Y
				beside.BackgroundTransparency = 1
				beside.Parent = text.Parent
				Widgets.list(beside, 3)
				renderDriver(card, beside, state, employee)
			end
			if employee.skill < Employees.MAX_SKILL then
				buyButton(row, "Train", Employees.TRAIN_COST[employee.skill + 1] or 0, state.money, function()
					send("Train", employee.id)
				end)
			else
				statusButton(row, "Fully trained", COLORS.disabled, nil)
			end
			local confirming = confirmFireId == employee.id and os.clock() < confirmFireUntil
			statusButton(row, if confirming then "Tap to confirm" else "Let go", COLORS.danger, function()
				if confirmFireId == employee.id and os.clock() < confirmFireUntil then
					confirmFireId = nil
					send("Fire", employee.id)
				else
					confirmFireId = employee.id
					confirmFireUntil = os.clock() + CONFIRM_SECONDS
					CompanyController.render()
				end
			end)
		end
	end

	heading(content, "Help wanted", 100)
	local wanted = Widgets.columns(content, 101)
	local full = #business.employees >= business.employeeCapacity
	for index, role in Employees.listRoles() do
		local locked = state.company.level < role.requiredLevel
		local card = bandCard(
			wanted,
			index,
			2,
			role.displayName,
			ROLE_COLORS[role.id] or COLORS.action,
			`{Widgets.money(role.wagePerSkill)} per job`,
			locked
		)
		line(pictured(card, role.icon, photo), role.description, 1, 13, COLORS.ink)
		local row = buttonRow(card, 4)
		if locked then
			statusButton(row, `Level {role.requiredLevel}`, COLORS.disabled, nil)
		elseif full then
			statusButton(
				row,
				if business.employeeCapacity == 0 then "Level 2" else "Crew is full",
				COLORS.disabled,
				nil
			)
		else
			buyButton(row, "Hire", role.hireCost, state.money, function()
				send("Hire", role.id)
			end)
		end
	end
end

local function renderEquipment(content: ScrollingFrame, state: Types.PlayerStateView)
	local owned = toSet(state.business.equipment)
	lede(content, "Buy once, yours for good. Every tool helps on all your jobs.", 2)
	local shelf = Widgets.columns(content, 3)
	for index, item in Equipment.list() do
		local has = owned[item.id] == true
		local locked = not has and state.company.level < item.requiredLevel
		local card = bandCard(shelf, index, 2, item.displayName, COLORS.cyan, nil, locked)
		line(
			pictured(card, item.icon, if Widgets.isCompact() then 54 else 84),
			item.description,
			1,
			14,
			COLORS.ink,
			true
		)
		local row = buttonRow(card, 3)
		if has then
			statusButton(row, "✓ Yours", COLORS.positive, nil)
		elseif locked then
			statusButton(row, `Level {item.requiredLevel}`, COLORS.disabled, nil)
		else
			buyButton(row, "Buy", item.price, state.money, function()
				send("BuyEquipment", item.id)
			end)
		end
	end
end

local function renderDistricts(content: ScrollingFrame, state: Types.PlayerStateView)
	local open = toSet(state.business.districts)
	lede(content, "A permit opens a new part of the city, with new jobs.", 2)
	local permits = Widgets.columns(content, 3)
	for index, district in Districts.list() do
		local isOpen = open[district.id] == true
		local locked = not isOpen and state.company.level < district.requiredLevel
		local card = bandCard(permits, index, 2, district.displayName, district.color, nil, locked)
		line(card, district.description, 1, 14, COLORS.ink, true)
		local jobs: { string } = {}
		for _, template in Contracts.list() do
			if template.district == district.id then
				table.insert(jobs, template.title)
			end
		end
		line(card, `Jobs: {if #jobs > 0 then Language.join(jobs, ", ") else "none yet"}`, 3)
		local row = buttonRow(card, 4)
		if isOpen then
			statusButton(row, "✓ Open", COLORS.positive, nil)
		elseif locked then
			statusButton(row, `Level {district.requiredLevel}`, COLORS.disabled, nil)
		else
			buyButton(row, "Permit", district.permitCost, state.money, function()
				send("UnlockDistrict", district.id)
			end)
		end
	end
end

-- A road to the goal of now, then a list to tick off.
local function renderGoals(content: ScrollingFrame, state: Types.PlayerStateView)
	local objective = state.business.objective
	local compact = Widgets.isCompact()
	local list = Widgets.columns(content, 3)
	local reached = true
	for index, goal in Objectives.LIST do
		local reward = Widgets.money(goal.rewardMoney) .. (if goal.rewardXp > 0 then ` · {goal.rewardXp} XP` else "")
		-- Goals come in a fixed order: everything before the current one is done.
		if objective ~= nil and objective.id == goal.id then
			reached = false
			local card =
				bandCard(content, 1, 1, "Your goal now", COLORS.accent, `{objective.progress} / {objective.goal}`)
			card.Name = goal.id
			local text = pictured(card, "trophy", if compact then 64 else 96)
			line(text, goal.text, 1, if compact then 18 else 23, COLORS.ink, true)
			line(text, `Reward: {reward}`, 2, 17, COLORS.inkMoney, true)
			local lane = Instance.new("Frame")
			lane.LayoutOrder = 2
			lane.Size = UDim2.new(1, 0, 0, if compact then 34 else 48)
			lane.BackgroundTransparency = 1
			lane.Parent = card
			local road, setShare = Widgets.road(lane, if compact then 18 else 26)
			road.Position = UDim2.fromOffset(0, if compact then 12 else 18)
			setShare(objective.progress / math.max(objective.goal, 1))
			continue
		end
		-- What comes next, then what is done.
		local card =
			Widgets.card(list, if reached then 100 + index else index, if reached then nil else COLORS.paperOff)
		card.Name = goal.id
		card.Size = Widgets.share(2)
		local size = if compact then 24 else 32
		local tick = Instance.new("TextLabel")
		tick.Name = "Tick"
		tick.Size = UDim2.fromOffset(size, size)
		tick.BackgroundColor3 = if reached then COLORS.accept else COLORS.paper
		tick.FontFace = Widgets.FONTS.display
		tick.TextSize = size * 0.7
		tick.TextColor3 = COLORS.text
		tick.Text = if reached then "✓" else ""
		Widgets.corner(tick, 6)
		Widgets.stroke(tick, COLORS.outline, 2)
		local both = Instance.new("Frame")
		both.Size, both.AutomaticSize = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y
		both.BackgroundTransparency = 1
		both.Parent = card
		tick.Parent = both
		local text = Instance.new("Frame")
		text.Position = UDim2.fromOffset(size + 10, 0)
		text.Size, text.AutomaticSize = UDim2.new(1, -size - 10, 0, 0), Enum.AutomaticSize.Y
		text.BackgroundTransparency = 1
		text.Parent = both
		Widgets.list(text, 2)
		line(text, goal.text, 1, 15, COLORS.ink, true)
		line(text, if reached then `Paid {reward}` else reward, 2, 13, COLORS.inkMoney, true)
	end
	if objective ~= nil then
		heading(content, "The road ahead", 2)
	end
end

local VOLUMES = { 0, 0.25, 0.5, 0.75, 1 }

local function volumeCard(
	content: ScrollingFrame,
	order: number,
	title: string,
	key: "musicVolume" | "sfxVolume",
	current: number
)
	local card = bandCard(content, order, 1, title, COLORS.action)
	local row = buttonRow(card, 2)
	for index, volume in VOLUMES do
		local button = statusButton(
			row,
			if volume == 0 then "Off" else `{volume * 100}%`,
			if math.abs(current - volume) < 0.125 then COLORS.tabActive else COLORS.tab,
			function()
				ClientNet.firePlayerAction({ action = "SetSetting", key = key, value = volume })
			end
		)
		button.LayoutOrder = index
	end
end

local function renderSettings(content: ScrollingFrame, state: Types.PlayerStateView)
	volumeCard(content, 1, "Music", "musicVolume", state.settings.musicVolume)
	volumeCard(content, 2, "Sounds", "sfxVolume", state.settings.sfxVolume)
end

local RENDERERS: { [PageName]: (ScrollingFrame, Types.PlayerStateView) -> () } = {
	Overview = renderOverview,
	Base = renderBase,
	Fleet = renderFleet,
	Crew = renderCrew,
	Equipment = renderEquipment,
	Districts = renderDistricts,
	Goals = renderGoals,
	Settings = renderSettings,
}

function CompanyController.render()
	local current = menu
	local state = StateController.get()
	if current == nil or not current.window.gui.Enabled then
		return
	end
	for name, tab in current.tabs do
		Widgets.recolor(tab, if name == currentPage then COLORS.tabActive else COLORS.tab)
	end
	local position = current.content.CanvasPosition
	Widgets.clear(current.content)
	running = {}
	if state then
		RENDERERS[currentPage](current.content, state)
		updateRunning()
	end
	current.content.CanvasPosition = position
end

-- Opens the window on a page, or switches to it.
function CompanyController.show(page: PageName)
	local current = menu
	if current == nil then
		return
	end
	currentPage = page
	local own = page == "Goals" or page == "Settings"
	current.window.title.Text = string.upper(if own then page else "Company HQ")
	Window.setIcon(current.window, if page == "Goals" then "trophy" elseif page == "Settings" then "gear" else "office")
	Window.showRail(current.window, not own)
	viewedTruck = nil
	current.content.CanvasPosition = Vector2.zero
	if current.window.gui.Enabled then
		CompanyController.render()
	else
		Window.setOpen(current.window, true)
	end
end

function CompanyController.toggle()
	local current = menu
	if current and current.window.gui.Enabled then
		Window.setOpen(current.window, false)
	else
		CompanyController.show("Overview")
	end
end

-- The sign and the reception desk on a lot work for the lot's owner only. One that streams out and in again comes back switched off.
local watchedSigns: { [Instance]: () -> () } = {}

local function watchSign(prompt: Instance)
	local lot = prompt:FindFirstAncestorOfClass("Folder")
	if not prompt:IsA("ProximityPrompt") or lot == nil then
		return
	end
	local refresh = watchedSigns[prompt]
	if refresh == nil then
		refresh = function()
			prompt.Enabled = lot:GetAttribute("OwnerUserId") == localPlayer.UserId
		end
		watchedSigns[prompt] = refresh
		local changed = lot:GetAttributeChangedSignal("OwnerUserId"):Connect(refresh)
		prompt.Triggered:Connect(function()
			CompanyController.show(if prompt.Name == "DeskPrompt" then "Overview" else "Base")
		end)
		prompt.Destroying:Connect(function()
			watchedSigns[prompt] = nil
			changed:Disconnect()
		end)
	end
	refresh()
end

function CompanyController.start()
	local created = CompanyMenu.create(localPlayer:WaitForChild("PlayerGui"))
	menu = created
	created.window.Toggled:Connect(function(open: boolean)
		if open then
			nameDraft = nil
			CompanyController.render()
		end
	end)
	for name, tab in created.tabs do
		tab.Activated:Connect(function()
			CompanyController.show(name)
		end)
	end
	Widgets.onLayout(function()
		CompanyController.render()
	end)
	Window.bind("Company", Enum.KeyCode.C, Enum.KeyCode.DPadLeft, CompanyController.toggle)

	StateController.Changed:Connect(function()
		-- Drawing the page anew would take the name field away from whoever types in it.
		local typing = UserInputService:GetFocusedTextBox()
		if typing == nil or not typing:IsDescendantOf(created.content) then
			CompanyController.render()
		end
	end)
	CollectionService:GetInstanceAddedSignal(SIGN_TAG):Connect(watchSign)
	for _, prompt in CollectionService:GetTagged(SIGN_TAG) do
		watchSign(prompt)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			updateRunning()
		end
	end)
end

return CompanyController
