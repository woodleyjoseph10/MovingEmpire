--!strict
-- The company management window, opened with the HUD's Company button (every device), the upgrade sign or the
-- reception desk on the player's own lot, C or the gamepad's D-pad left (which also selects a tab, so the D-pad and A work the window).
-- Shows the mirrored state against the shared catalogs and sends CompanyAction
-- requests; the server re-checks every one (prices, levels, roster size, ownership).

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Base = require(ReplicatedStorage.Shared.Config.Base)
local Bonuses = require(ReplicatedStorage.Shared.Logic.Bonuses)
local Business = require(ReplicatedStorage.Shared.Logic.Business)
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local CompanyMenu = require(script.Parent.Parent.UI.CompanyMenu)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Districts = require(ReplicatedStorage.Shared.Config.Districts)
local Employees = require(ReplicatedStorage.Shared.Config.Employees)
local Equipment = require(ReplicatedStorage.Shared.Config.Equipment)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Widgets = require(script.Parent.Parent.UI.Widgets)

type TabName = CompanyMenu.TabName

local CONFIRM_SECONDS = 3
local SIGN_TAG = "UpgradePrompt"

local localPlayer = Players.LocalPlayer
local COLORS = Widgets.COLORS

local CompanyController = {}

local menu: CompanyMenu.CompanyMenu? = nil
local currentTab: TabName = "Overview"
local confirmFireId: string? = nil
local confirmFireUntil = 0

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
	row.Size = UDim2.new(1, 0, 0, 32)
	row.BackgroundTransparency = 1
	row.Parent = card
	Widgets.list(row, 8, true)
	return row
end

local function statusButton(row: Frame, text: string, color: Color3, onClick: (() -> ())?): TextButton
	local b = Widgets.button(row, text, color, 150, 30)
	b.AutoButtonColor = onClick ~= nil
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
	local l = Widgets.label(card, text, size or 13, bold, color or COLORS.muted)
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
	return table.concat(parts, " · ")
end

local function renderOverview(content: ScrollingFrame, state: Types.PlayerStateView)
	local company = state.company
	local business = state.business
	heading(content, "Overview", 1)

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

	local goal = Widgets.card(content, 4)
	line(goal, `Goals completed: {business.objectivesDone} / {business.objectivesTotal}`, 1, 13)
	local objective = business.objective
	if objective then
		line(goal, `Current goal: {objective.text} ({objective.progress}/{objective.goal})`, 2, 15, COLORS.text, true)
		line(
			goal,
			`Reward: {Widgets.money(objective.rewardMoney)}`
				.. (if objective.rewardXp > 0 then ` + {objective.rewardXp} XP` else ""),
			3,
			13,
			COLORS.money
		)
	else
		line(goal, "All goals complete!", 2, 15, COLORS.text, true)
	end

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
	heading(content, "Company base", 1)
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
			statusButton(row, "✔ Complete", COLORS.positive, nil)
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

local function renderFleet(content: ScrollingFrame, state: Types.PlayerStateView)
	local business = state.business
	local owned = toSet(business.ownedVehicles)
	heading(content, "Fleet", 1)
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
			statusButton(row, "✔ Selected", COLORS.positive, nil)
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

local function renderCrew(content: ScrollingFrame, state: Types.PlayerStateView)
	local business = state.business
	heading(content, "Crew", 1)
	line(
		content,
		`Roster {#business.employees} / {business.employeeCapacity}. Wages ({Widgets.money(business.bonuses.wagesPerJob)} per job) come out of each job's pay.`,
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
			local row = buttonRow(card, 3)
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
	heading(content, "Equipment", 1)
	line(content, "One-time purchases. Every bonus applies to all your jobs and trucks.", 2)
	for index, item in Equipment.list() do
		local locked = state.company.level < item.requiredLevel
		local card = Widgets.card(content, 10 + index, if locked then COLORS.rowLocked else nil)
		card.Name = item.id
		line(card, item.displayName, 1, 16, if locked then COLORS.muted else COLORS.text, true)
		line(card, item.description, 2, 13, COLORS.gold)
		local row = buttonRow(card, 3)
		if owned[item.id] then
			statusButton(row, "✔ Owned", COLORS.positive, nil)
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
	heading(content, "Districts", 1)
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

local RENDERERS: { [TabName]: (ScrollingFrame, Types.PlayerStateView) -> () } = {
	Overview = renderOverview,
	Base = renderBase,
	Fleet = renderFleet,
	Crew = renderCrew,
	Equipment = renderEquipment,
	Districts = renderDistricts,
}

function CompanyController.render()
	local current = menu
	local state = StateController.get()
	if current == nil or not current.gui.Enabled then
		return
	end
	for name, tab in current.tabs do
		Widgets.recolor(tab, if name == currentTab then COLORS.tabActive else COLORS.tab)
	end
	local position = current.content.CanvasPosition
	Widgets.clear(current.content)
	if state then
		RENDERERS[currentTab](current.content, state)
	end
	current.content.CanvasPosition = position
end

function CompanyController.setOpen(open: boolean)
	local current = menu
	if current == nil then
		return
	end
	current.gui.Enabled = open
	if open then
		Widgets.popIn(current.window)
		CompanyController.render()
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = current.tabs[currentTab]
		end
	elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(current.gui) then
		GuiService.SelectedObject = nil
	end
end

-- Opens the window on a tab, or switches to it.
function CompanyController.show(tab: TabName)
	currentTab = tab
	if menu then
		menu.content.CanvasPosition = Vector2.zero
		if menu.gui.Enabled then
			CompanyController.render()
		else
			CompanyController.setOpen(true)
		end
	end
end

function CompanyController.toggle()
	local current = menu
	if current then
		CompanyController.setOpen(not current.gui.Enabled)
	end
end

local function createToggleAction()
	local context = Instance.new("InputContext")
	context.Name = "MovingEmpireMenus"
	context.Priority = 1500
	local action = Instance.new("InputAction")
	action.Name = "ToggleCompany"
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	local keyboard = Instance.new("InputBinding")
	keyboard.Name = "KeyboardBinding"
	keyboard.KeyCode = Enum.KeyCode.C
	keyboard.Parent = action
	local gamepad = Instance.new("InputBinding")
	gamepad.Name = "GamepadBinding"
	gamepad.KeyCode = Enum.KeyCode.DPadLeft
	gamepad.Parent = action
	context.Parent = localPlayer:WaitForChild("PlayerScripts")
	action.Pressed:Connect(CompanyController.toggle)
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
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local created = CompanyMenu.create(playerGui)
	menu = created
	created.closeButton.Activated:Connect(function()
		CompanyController.setOpen(false)
	end)
	for name, tab in created.tabs do
		tab.Activated:Connect(function()
			CompanyController.show(name)
		end)
	end

	task.spawn(function()
		local hud = playerGui:WaitForChild("Hud", 30)
		local button = hud and hud:WaitForChild("CompanyButton", 30)
		if button and button:IsA("TextButton") then
			button.Activated:Connect(CompanyController.toggle)
		end
	end)
	local ok, err = pcall(createToggleAction)
	if not ok then
		warn(`[CompanyController] Input Action System unavailable, using the HUD button only: {err}`)
	end

	StateController.Changed:Connect(function()
		CompanyController.render()
	end)
	CollectionService:GetInstanceAddedSignal(SIGN_TAG):Connect(watchSign)
	for _, prompt in CollectionService:GetTagged(SIGN_TAG) do
		watchSign(prompt)
	end
end

return CompanyController
