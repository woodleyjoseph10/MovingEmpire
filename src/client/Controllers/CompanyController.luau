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

-- A row of buttons at the bottom of a card.
local function buttonRow(card: Frame, order: number): Frame
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 46)
	row.BackgroundTransparency = 1
	row.Parent = card
	Widgets.list(row, 8, true)
	return row
end

local function statusButton(row: Frame, text: string, color: Color3, onClick: (() -> ())?): TextButton
	local b = Widgets.button(row, text, color, 160, 42)
	if onClick then
		b.Activated:Connect(function()
			onClick()
		end)
	end
	return b
end

local function heading(content: Instance, text: string, order: number)
	local l = Widgets.title(content, text, 22, COLORS.gold)
	l.LayoutOrder = order
end

local function line(card: Instance, text: string, order: number, size: number?, color: Color3?, bold: boolean?)
	local fontSize = (size or 13) + (if Widgets.isCompact() then 0 else 2)
	local l = Widgets.label(card, text, fontSize, bold, color or COLORS.muted)
	if bold and (size or 13) >= 16 then
		-- Card titles use the display font.
		l.FontFace = Widgets.FONTS.display
	end
	l.LayoutOrder = order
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
	return if #parts > 0 then table.concat(parts, " · ") else "None yet: buy equipment and hire a crew."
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
	return table.concat(parts, " · ")
end

-- The company's name, for the sign over the gate. The server lets Roblox check it.
local function renderName(content: ScrollingFrame, current: string)
	local card = Widgets.card(content, 1)
	card.Name = "CompanyName"
	line(card, "Company name", 1, 16, COLORS.text, true)
	local row = buttonRow(card, 2)
	local box = Widgets.input(row, nameDraft or current, CompanyName.default(localPlayer.DisplayName))
	box.Size = UDim2.new(1, -118, 0, 42)
	local hint = Widgets.label(
		card,
		`{CompanyName.MIN} to {CompanyName.MAX} letters, on the sign over your gate. Leave it empty for your own name.`,
		if Widgets.isCompact() then 13 else 15,
		false,
		COLORS.muted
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
	renderName(content, company.name)

	local level = Widgets.card(content, 2)
	line(level, `Company level {company.level}`, 1, 18, COLORS.text, true)
	line(
		level,
		if company.isMaxLevel
			then `{company.totalXp} XP (max level)`
			else `{company.xpIntoLevel} / {company.xpForLevel} XP to level {company.level + 1}`,
		2
	)
	local nextUnlock = Business.nextUnlock(company.level)
	if nextUnlock then
		line(
			level,
			`Next unlock at level {nextUnlock.level}: {table.concat(nextUnlock.names, ", ")}`,
			3,
			13,
			COLORS.gold
		)
	end

	local stats = Widgets.card(content, 3)
	line(stats, `Money: {Widgets.money(state.money)}`, 1, 16, COLORS.money, true)
	line(stats, `Jobs completed: {company.contractsCompleted}`, 2)
	line(stats, `Lifetime earnings: {Widgets.money(company.lifetimeEarnings)}`, 3)

	local ops = Widgets.card(content, 5)
	local truck = Vehicles.get(business.selectedVehicle)
	local cargo = Business.truckCargo(business.selectedVehicle, business.bonuses.extraStack)
	line(
		ops,
		`Next job's truck: {if truck then truck.displayName else "?"} ({if cargo then Business.cargoText(cargo) else "?"})`,
		1,
		15,
		COLORS.text,
		true
	)
	line(ops, `Bonuses: {bonusSummary(business.bonuses)}`, 2)
	line(
		ops,
		`Crew: {#business.employees} / {business.employeeCapacity} · wages {Widgets.money(business.bonuses.wagesPerJob)} per job`,
		3
	)
end

local TRACK_NAMES = { Office = "Office", Yard = "Truck yard" }

local function renderBase(content: ScrollingFrame, state: Types.PlayerStateView)
	local base = state.business.base
	line(content, "Build up your lot on Depot Avenue. Everyone in the city sees it.", 2)
	for index, track in Base.TRACKS do
		local current, upgrade = Base.current(base, track), Base.next(base, track)
		local card = Widgets.card(content, 10 + index)
		card.Name = track
		line(card, `{TRACK_NAMES[track]}: {current.displayName}`, 1, 17, COLORS.text, true)
		line(card, current.description, 2)
		if upgrade then
			line(card, `Next: {upgrade.displayName}. {upgrade.description}`, 3, 13, COLORS.gold)
		end
		local row = buttonRow(card, 4)
		if upgrade == nil then
			statusButton(row, "✓ Complete", COLORS.positive, nil)
		elseif state.company.level < upgrade.requiredLevel then
			statusButton(row, `Level {upgrade.requiredLevel}`, COLORS.disabled, nil)
		else
			statusButton(
				row,
				`Build {Widgets.money(upgrade.price)}`,
				if state.money >= upgrade.price then COLORS.accept else COLORS.disabled,
				function()
					send("UpgradeBase", upgrade.id)
				end
			)
		end
	end
end

-- The truck itself, in the paint and logo the player chose.
local function truckPicture(parent: Instance, vehicleId: string, state: Types.PlayerStateView)
	local view = Instance.new("ViewportFrame")
	view.Name = "Picture"
	view.Size = if Widgets.isCompact() then UDim2.fromOffset(190, 128) else UDim2.fromOffset(260, 176)
	view.BackgroundColor3 = COLORS.tab
	view.Ambient, view.LightColor = Color3.fromRGB(176, 180, 196), Color3.fromRGB(255, 246, 228)
	view.LightDirection = Vector3.new(-0.5, -0.8, 1)
	view.Parent = parent
	Widgets.corner(view, 9)
	local truck = LooksController.truckModel(vehicleId)
	if truck == nil then
		return
	end
	Dress.paint(truck, state.business.looks.worn.Paint)
	Brand.trucks(truck, state.business.looks.worn)
	local size = truck:GetExtentsSize()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = CFrame.lookAt(Vector3.new(-0.95, 0.5, -1).Unit * size.Magnitude * 1.75, Vector3.zero)
	camera.Parent = view
	view.CurrentCamera = camera
	truck.Parent = view
end

local function renderFleet(content: ScrollingFrame, state: Types.PlayerStateView)
	local business = state.business
	local owned = toSet(business.ownedVehicles)
	local bays = Base.bays(business.base)
	line(
		content,
		`Pick the truck for your next job. Bigger trucks fit more furniture. Your yard: {#business.ownedVehicles} / {bays} trucks.`,
		2
	)
	for index, vehicle in Vehicles.list() do
		local isOwned = owned[vehicle.id] == true
		local locked = state.company.level < vehicle.requiredLevel
		local card = Widgets.card(content, 10 + index, if locked then COLORS.rowLocked else nil)
		card.Name = vehicle.id
		local both = Instance.new("Frame")
		both.Size, both.AutomaticSize = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y
		both.BackgroundTransparency = 1
		both.Parent = card
		Widgets.list(both, 12, true)
		truckPicture(both, vehicle.id, state)
		local text = Instance.new("Frame")
		text.Size = UDim2.new(1, if Widgets.isCompact() then -202 else -272, 0, 0)
		text.AutomaticSize = Enum.AutomaticSize.Y
		text.BackgroundTransparency = 1
		text.Parent = both
		Widgets.list(text, 4)
		card = text
		line(card, vehicle.displayName, 1, 17, if locked then COLORS.muted else COLORS.text, true)
		line(card, vehicle.description, 2)
		local cargo = Business.truckCargo(vehicle.id, business.bonuses.extraStack)
		line(
			card,
			`Cargo {if cargo then Business.cargoText(cargo) else "?"} · Top speed {vehicle.maxSpeed} · Acceleration {vehicle.acceleration} · Brakes {vehicle.braking} · Turning radius {vehicle.turnRadius}`,
			3,
			13,
			COLORS.gold
		)
		local row = buttonRow(card, 4)
		if isOwned and business.selectedVehicle == vehicle.id then
			statusButton(row, "✓ Selected", COLORS.positive, nil)
		elseif isOwned then
			statusButton(row, "Select", COLORS.action, function()
				send("SelectVehicle", vehicle.id)
			end)
		elseif locked then
			statusButton(row, `Level {vehicle.requiredLevel}`, COLORS.disabled, nil)
		elseif #business.ownedVehicles >= bays then
			statusButton(row, "Yard full: upgrade", COLORS.action, function()
				CompanyController.show("Base")
			end)
		else
			local affordable = state.money >= vehicle.price
			statusButton(
				row,
				`Buy {Widgets.money(vehicle.price)}`,
				if affordable then COLORS.accept else COLORS.disabled,
				function()
					send("BuyVehicle", vehicle.id)
				end
			)
		end
	end
end

local function stars(skill: number): string
	return string.rep("★", skill) .. string.rep("☆", Employees.MAX_SKILL - skill)
end

-- The bars of the drivers that are out, moved on every second.
type Running = { trip: Dispatch.Trip, fill: Frame, label: TextLabel }
local running: { Running } = {}

local function updateRunning()
	local now = Workspace:GetServerTimeNow()
	for _, entry in running do
		local trip = entry.trip
		local left = math.max(0, trip.endsAt - now)
		entry.fill.Size = UDim2.fromScale(math.clamp(1 - left / math.max(1, trip.endsAt - trip.startedAt), 0, 1), 1)
		entry.label.Text = `+{Widgets.money(trip.pay)} in {ContractPanel.clock(left)}`
	end
end

-- A driver's own jobs: the one they are on, or the ones they can be sent on.
local function renderDriver(card: Frame, state: Types.PlayerStateView, employee: Types.EmployeeView)
	local business = state.business
	local trip = Dispatch.tripOf(business.trips, employee.id)
	if trip then
		local template, vehicle = Contracts.get(trip.templateId), Vehicles.get(trip.vehicleId)
		line(
			card,
			`On a {if template then template.title else "job"} with the {if vehicle
				then vehicle.displayName
				else "truck"}`,
			4,
			14,
			COLORS.text,
			true
		)
		local track, fill = Widgets.bar(card, 26, COLORS.accept, 5)
		local label = Widgets.title(track, "", 15)
		label.AutomaticSize = Enum.AutomaticSize.None
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		table.insert(running, { trip = trip, fill = fill, label = label })
		local row = buttonRow(card, 6)
		statusButton(
			row,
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
		line(card, "Can do jobs without you, but needs a free truck.", 4, 13, COLORS.gold)
		statusButton(buttonRow(card, 5), "Get a truck", COLORS.action, function()
			CompanyController.show("Fleet")
		end)
		return
	end
	line(card, "Send out on jobs, again and again until you say stop:", 4, 14, COLORS.text, true)
	local row = buttonRow(card, 5)
	row.Size = UDim2.new(1, 0, 0, 58)
	for index = 1, math.min(#jobs, DRIVER_JOBS) do
		local job = jobs[index]
		local button = statusButton(
			row,
			`{job.template.title}\n+{Widgets.money(job.terms.pay)} · {ContractPanel.clock(job.terms.seconds)}`,
			COLORS.accept,
			function()
				send("Dispatch", `{employee.id}|{job.template.id}`)
			end
		)
		button.Size = UDim2.fromOffset(172, 54)
		button.TextSize = 14
		button.LayoutOrder = index
	end
end

local function renderCrew(content: ScrollingFrame, state: Types.PlayerStateView)
	local business = state.business
	line(
		content,
		`Roster {#business.employees} / {business.employeeCapacity}. Wages ({Widgets.money(business.bonuses.wagesPerJob)} per job) come out of each job's pay. Each training makes them walk {Employees.PACE_PER_TRAINING * 100}% faster at jobs.`,
		2
	)
	for index, employee in business.employees do
		local role = Employees.getRole(employee.role)
		if role then
			local card = Widgets.card(content, 10 + index)
			line(card, `{employee.name} · {role.displayName} {stars(employee.skill)}`, 1, 16, COLORS.text, true)
			line(
				card,
				`{effectText(role.perSkill, employee.skill)} · wage {Widgets.money(role.wagePerSkill * employee.skill)} per job`,
				2,
				13,
				COLORS.gold
			)
			local row = buttonRow(card, 10) -- below a driver's jobs
			if employee.skill < Employees.MAX_SKILL then
				local cost = Employees.TRAIN_COST[employee.skill + 1] or 0
				statusButton(
					row,
					`Train {Widgets.money(cost)}`,
					if state.money >= cost then COLORS.action else COLORS.disabled,
					function()
						send("Train", employee.id)
					end
				)
			else
				statusButton(row, "Fully trained", COLORS.disabled, nil)
			end
			if employee.role == Dispatch.ROLE then
				renderDriver(card, state, employee)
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

	heading(content, "Hire", 100)
	local full = #business.employees >= business.employeeCapacity
	for index, role in Employees.listRoles() do
		local locked = state.company.level < role.requiredLevel
		local card = Widgets.card(content, 100 + index, if locked then COLORS.rowLocked else nil)
		line(card, role.displayName, 1, 16, if locked then COLORS.muted else COLORS.text, true)
		line(card, role.description, 2)
		line(
			card,
			`Hire {Widgets.money(role.hireCost)} · wage {Widgets.money(role.wagePerSkill)} per job per skill`,
			3,
			13,
			COLORS.gold
		)
		local row = buttonRow(card, 4)
		if locked then
			statusButton(row, `Level {role.requiredLevel}`, COLORS.disabled, nil)
		elseif full then
			local capacityText = if business.employeeCapacity == 0 then "Level 2" else "Roster full"
			statusButton(row, capacityText, COLORS.disabled, nil)
		else
			statusButton(
				row,
				`Hire {Widgets.money(role.hireCost)}`,
				if state.money >= role.hireCost then COLORS.accept else COLORS.disabled,
				function()
					send("Hire", role.id)
				end
			)
		end
	end
end

local function renderEquipment(content: ScrollingFrame, state: Types.PlayerStateView)
	local owned = toSet(state.business.equipment)
	line(content, "One-time purchases. Every bonus applies to all your jobs and trucks.", 2)
	for index, item in Equipment.list() do
		local locked = state.company.level < item.requiredLevel
		local card = Widgets.card(content, 10 + index, if locked then COLORS.rowLocked else nil)
		card.Name = item.id
		line(card, item.displayName, 1, 16, if locked then COLORS.muted else COLORS.text, true)
		line(card, item.description, 2, 13, COLORS.gold)
		local row = buttonRow(card, 3)
		if owned[item.id] then
			statusButton(row, "✓ Owned", COLORS.positive, nil)
		elseif locked then
			statusButton(row, `Level {item.requiredLevel}`, COLORS.disabled, nil)
		else
			statusButton(
				row,
				`Buy {Widgets.money(item.price)}`,
				if state.money >= item.price then COLORS.accept else COLORS.disabled,
				function()
					send("BuyEquipment", item.id)
				end
			)
		end
	end
end

local function renderDistricts(content: ScrollingFrame, state: Types.PlayerStateView)
	local open = toSet(state.business.districts)
	line(content, "Buy an operating permit to take jobs in a new part of the city.", 2)
	for index, district in Districts.list() do
		local isOpen = open[district.id] == true
		local locked = state.company.level < district.requiredLevel
		local card = Widgets.card(content, 10 + index, if isOpen then nil else COLORS.rowLocked)
		card.Name = district.id
		line(card, district.displayName, 1, 17, district.color, true)
		line(card, district.description, 2)
		local jobs: { string } = {}
		for _, template in Contracts.list() do
			if template.district == district.id then
				table.insert(jobs, `{template.title} (Lv {template.requiredLevel})`)
			end
		end
		line(card, `Jobs: {if #jobs > 0 then table.concat(jobs, ", ") else "none yet"}`, 3, 13, COLORS.gold)
		local row = buttonRow(card, 4)
		if isOpen then
			statusButton(row, "Unlocked", COLORS.disabled, nil)
		elseif locked then
			statusButton(row, `Level {district.requiredLevel}`, COLORS.disabled, nil)
		else
			statusButton(
				row,
				`Permit {Widgets.money(district.permitCost)}`,
				if state.money >= district.permitCost then COLORS.accept else COLORS.disabled,
				function()
					send("UnlockDistrict", district.id)
				end
			)
		end
	end
end

local function renderGoals(content: ScrollingFrame, state: Types.PlayerStateView)
	local objective = state.business.objective
	line(content, "One goal at a time. Each one pays when you reach it.", 1, 15)
	local reached = true
	for index, goal in Objectives.LIST do
		-- Goals come in a fixed order: everything before the current one is done.
		local isCurrent = objective ~= nil and objective.id == goal.id
		if isCurrent then
			reached = false
		end
		local later = not reached and not isCurrent
		-- The current one on top, then what comes next, then what is done.
		local order = if isCurrent then 2 elseif later then 10 + index else 100 + index
		local card = Widgets.card(content, order, if later then COLORS.rowLocked else nil)
		card.Name = goal.id
		line(
			card,
			`{if reached then "✅  " else ""}{goal.text}`,
			1,
			17,
			if isCurrent then COLORS.gold else COLORS.text,
			true
		)
		local reward = Widgets.money(goal.rewardMoney) .. (if goal.rewardXp > 0 then ` · {goal.rewardXp} XP` else "")
		line(card, if reached then `Paid: {reward}` else `Reward: {reward}`, 2, 14, COLORS.money, true)
		if isCurrent and objective then
			local bar, fill = Widgets.bar(card, 22, COLORS.gold, 3)
			fill.Size = UDim2.fromScale(math.clamp(objective.progress / math.max(objective.goal, 1), 0, 1), 1)
			local count = Widgets.title(bar, `{objective.progress} / {objective.goal}`, 15)
			count.AutomaticSize = Enum.AutomaticSize.None
			count.Size = UDim2.fromScale(1, 1)
			count.TextXAlignment = Enum.TextXAlignment.Center
		end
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
	local card = Widgets.card(content, order)
	line(card, title, 1, 18, COLORS.text, true)
	local row = buttonRow(card, 2)
	for index, volume in VOLUMES do
		local chosen = math.abs(current - volume) < 0.125
		local button = Widgets.button(
			row,
			if volume == 0 then "Off" else `{volume * 100}%`,
			if chosen then COLORS.tabActive else COLORS.tab,
			88,
			42
		)
		button.LayoutOrder = index
		button.Activated:Connect(function()
			ClientNet.firePlayerAction({ action = "SetSetting", key = key, value = volume })
		end)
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
	current.showTabs(not own)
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
