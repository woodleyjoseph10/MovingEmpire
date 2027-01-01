--!strict
-- Job card, Job Board window, waypoint, arrows on the road and the Drop action. Only reads the mirrored state; it sends
-- nothing but Accept/Abandon/ReturnToBase/Tow and Drop requests, which the server validates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local ContractPanel = require(script.Parent.Parent.UI.ContractPanel)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Language = require(script.Parent.Parent.UI.Language)
local Objective = require(script.Parent.Parent.UI.Objective)
local Objectives = require(ReplicatedStorage.Shared.Config.Objectives)
local RouteTrail = require(script.Parent.Parent.UI.RouteTrail)
local Seating = require(ReplicatedStorage.Shared.Logic.Seating)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local ShopController = require(script.Parent.ShopController)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)
local Waypoint = require(script.Parent.Parent.UI.Waypoint)
local Widgets = require(script.Parent.Parent.UI.Widgets)
local Window = require(script.Parent.Parent.UI.Window)

local REFRESH_SECONDS = 0.25
local NEAR_PROPERTY_DISTANCE, NEAR_DESTINATION_DISTANCE = 70, 60
-- On foot, a truck further away than this is the next place to go to.
local TRUCK_IS_FAR = 90
local ABANDON_CONFIRM_SECONDS = 3

local localPlayer = Players.LocalPlayer

local ContractController = {}

local shownPanel: ContractPanel.ContractPanel? = nil

-- Opens the Job Board window: the offers, or the running job.
function ContractController.openBoard()
	if shownPanel then
		Window.setOpen(shownPanel.window, true)
	end
end

-- Starts the next job without the board: the first one that can be taken. Opens the board if there is none.
function ContractController.takeNext()
	-- A finished job stays for a few seconds, and there are no offers until it is gone.
	local patience = os.clock() + Contracts.COMPLETION_CLEANUP_SECONDS + 2
	local state = StateController.get()
	while state and state.contracts.active and state.contracts.active.state == "Completed" and os.clock() < patience do
		task.wait(0.2)
		state = StateController.get()
	end
	if state == nil or state.contracts.active then
		return
	end
	local offer = ContractPanel.firstOpen(state.contracts.offers)
	if offer then
		ClientNet.fireContractAction({ action = "Accept", contractId = offer.id })
	else
		ContractController.openBoard()
	end
end

local function toggleBoard()
	if shownPanel then
		Window.setOpen(shownPanel.window, not shownPanel.window.gui.Enabled)
	end
end

-- The Base button: free between jobs. During one the board window offers a tow, which takes the load along.
function ContractController.goToBase()
	local state = StateController.get()
	if state and state.contracts.active then
		ContractController.openBoard()
	else
		ClientNet.fireContractAction({ action = "ReturnToBase" })
	end
end

-- The local player's own truck model (always streamed in for its owner, once it has arrived).
function ContractController.findTruck(truckId: string): Model?
	local vehicles = Workspace:FindFirstChild("Vehicles")
	if vehicles == nil then
		return nil
	end
	for _, model in vehicles:GetChildren() do
		if model:IsA("Model") and model:GetAttribute("TruckId") == truckId then
			return model
		end
	end
	return nil
end

local function isDrivingTruck(truck: Model?): boolean
	if truck == nil then
		return false
	end
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return false
	end
	local seat = humanoid.SeatPart
	return seat ~= nil and seat:IsA("VehicleSeat") and seat:IsDescendantOf(truck) and Seating.isSeated(humanoid)
end

-- The local player's closest item still waiting at the job site.
local function nearestItem(near: Vector3): Model?
	local folder = Workspace:FindFirstChild("Furniture")
	if folder == nil then
		return nil
	end
	local best: Model? = nil
	local bestDistance = math.huge
	for _, model in folder:GetChildren() do
		local state = model:GetAttribute("ItemState")
		if
			model:IsA("Model")
			and model:GetAttribute("OwnerUserId") == localPlayer.UserId
			and (state == "AtProperty" or state == "Dropped")
		then
			local distance = (model:GetPivot().Position - near).Magnitude
			if distance < bestDistance then
				best, bestDistance = model, distance
			end
		end
	end
	return best
end

local function rootPosition(): Vector3?
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

-- Drop: Input Action System action (G / gamepad B / the on-screen button).
local function createDropAction(button: TextButton): InputAction
	local context = Instance.new("InputContext")
	context.Name = "MovingEmpireCarry"
	context.Priority = 2000

	local action = Instance.new("InputAction")
	action.Name = "DropItem"
	action.Type = Enum.InputActionType.Bool
	action.Parent = context

	local keyboard = Instance.new("InputBinding")
	keyboard.Name = "KeyboardBinding"
	keyboard.KeyCode = Enum.KeyCode.G
	keyboard.Parent = action

	local gamepad = Instance.new("InputBinding")
	gamepad.Name = "GamepadBinding"
	gamepad.KeyCode = Enum.KeyCode.ButtonB
	gamepad.Parent = action

	local touch = Instance.new("InputBinding")
	touch.Name = "TouchBinding"
	touch.UIButton = button
	touch.Parent = action

	context.Parent = localPlayer:WaitForChild("PlayerScripts")
	return action
end

function ContractController.start()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local panel = ContractPanel.create(playerGui)
	shownPanel = panel
	local waypoint = Waypoint.create()
	local trail = RouteTrail.create()
	local abandonArmedUntil = 0
	local function contracts(): Types.ContractsView?
		local state = StateController.get()
		return if state then state.contracts else nil
	end

	-- One outline on the next thing to use (an item to pick up, or the truck).
	local highlight = Instance.new("Highlight")
	highlight.Name = "MovingEmpireTarget"
	highlight.FillColor = Color3.fromRGB(255, 210, 80)
	highlight.FillTransparency = 0.7
	highlight.OutlineColor = Color3.fromRGB(255, 225, 120)
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = playerGui

	local function setHighlight(target: Instance?)
		if highlight.Adornee ~= target then
			highlight.Adornee = target
		end
		highlight.Enabled = target ~= nil
	end

	local function render()
		local view = contracts()
		local active = view and view.active
		local offers = if view then view.offers else {}
		local state = StateController.get()
		local firstJob = state ~= nil and state.company.contractsCompleted == 0
		-- The first job is also the first company goal: show its reward here, with the job's own.
		local goal = state and state.business.objective
		local firstBonus = if goal and goal.id == Objectives.FIRST_JOB
			then `First-job bonus: +{Widgets.money(goal.rewardMoney)} · {goal.rewardXp} XP`
			else nil
		local input = UserInputService.PreferredInput
		panel.dropButton.Text = if input == Enum.PreferredInput.KeyboardAndMouse
			then "Put down  [G]"
			elseif input == Enum.PreferredInput.Gamepad then "Put down  [B]"
			else "Put down"

		if active then
			local truck = ContractController.findTruck(active.truckId)
			local truckPosition = if truck then truck:GetPivot().Position else nil
			local driving = isDrivingTruck(truck)
			local nearProperty = truckPosition ~= nil
				and (truckPosition - active.propertyPosition).Magnitude <= NEAR_PROPERTY_DISTANCE
			local objective = Objective.describe(active, {
				carrying = active.carrying,
				driving = driving,
				truckNearProperty = nearProperty,
				truckNearDestination = truckPosition ~= nil
					and (truckPosition - active.destinationPosition).Magnitude <= NEAR_DESTINATION_DISTANCE,
				doorOpen = truck ~= nil and truck:GetAttribute("DoorOpen") == true,
				input = input,
			})

			panel.card.Visible = true
			panel.objective.Text = objective.text
			-- Step count and how-to line only while learning (the first two jobs).
			local guiding = state ~= nil and state.company.contractsCompleted < 2 and active.state ~= "Completed"
			-- The first job starts beside its boxes: load, drive, get paid, like the welcome card says.
			local skipped = if state ~= nil and state.company.contractsCompleted == 0 then 2 else 0
			panel.tag.Text = if guiding
				then `STEP {math.max(objective.step - skipped, 1)} OF {Objective.STEPS - skipped}`
				else "JOB"
			panel.hint.Visible = guiding
			panel.hint.Text = objective.hint
			local special = active.special
			panel.special.Visible = special ~= nil and active.state ~= "Completed"
			if special then
				local text, open = ContractPanel.specialText(special, Workspace:GetServerTimeNow())
				panel.special.Text = text
				panel.special.TextColor3 = if open then Widgets.COLORS.inkGold else Widgets.COLORS.inkSoft
			end
			panel.progress.Text = Language.text(Objective.progressText(active))
				.. (if Widgets.isCompact() then "" else `\n{ContractPanel.checklistText(active)}`)
				-- The rating is news only once it dropped.
				.. (if active.stars < 5 then `\n{Language.text("Rating")} {ContractPanel.stars(active.stars)}` else "")
			panel.setProgress(Objective.progressFraction(active))
			panel.dropButton.Visible = active.carrying

			if objective.target == "truck" and not driving then
				setHighlight(truck)
			elseif objective.target == "property" and not driving and nearProperty and not active.carrying then
				setHighlight(nearestItem(active.propertyPosition))
			elseif objective.target == "fallen" and active.fallen then
				setHighlight(nearestItem(active.fallen))
			else
				setHighlight(nil)
			end

			local target = objective.target
			local targetPosition: Vector3? = nil
			local targetText = ""
			if target == "property" then
				targetPosition, targetText = active.propertyPosition, active.propertyName
			elseif target == "destination" then
				targetPosition, targetText = active.destinationPosition, active.destinationName
			elseif target == "truck" and truckPosition then
				targetPosition, targetText = truckPosition, "Your truck"
			elseif target == "fallen" and active.fallen then
				targetPosition, targetText = active.fallen, "It fell off here"
			end
			if targetPosition and not (target == "truck" and driving) then
				Waypoint.show(waypoint, Workspace, targetPosition, targetText, rootPosition())
			else
				Waypoint.hide(waypoint)
			end
			Waypoint.setPad(waypoint, if active.state == "Unloading" then active.destinationPosition else nil)

			-- The road to the job's next place, shown from the moment the job is taken.
			local from = rootPosition()
			local place = if target == "fallen" and active.fallen
				then active.fallen
				elseif
					active.state == "InTransit"
					or active.state == "Unloading"
					or active.loaded >= active.total
				then active.destinationPosition
				else active.propertyPosition
			if
				from
				and truckPosition
				and not driving
				and target ~= "fallen"
				and (truckPosition - from).Magnitude > TRUCK_IS_FAR
			then
				place = truckPosition
			end
			if from and active.state ~= "Completed" and (place - from).Magnitude > NEAR_PROPERTY_DISTANCE then
				RouteTrail.show(trail, place, from, if driving and truck then truck:GetPivot().LookVector else nil)
			else
				RouteTrail.hide(trail)
			end
		else
			panel.card.Visible = false
			panel.dropButton.Visible = false
			Waypoint.hide(waypoint)
			Waypoint.setPad(waypoint, nil)
			RouteTrail.hide(trail)
			setHighlight(nil)
		end

		if not panel.window.gui.Enabled then
			return
		end
		panel.board.Visible = active == nil
		panel.detail.Visible = active ~= nil
		panel.window.title.Text = if active then "YOUR JOB" else "JOB BOARD"
		if active and view then
			panel.jobTitle.Text = active.title
			panel.checklist.Text = ContractPanel.checklistText(active)
			panel.reward.Text = ContractPanel.rewardText(active)
				.. (if firstBonus then `\n{Language.text(firstBonus)}` else "")
			local wait = view.freeTowAt - Workspace:GetServerTimeNow()
			local canTow = wait <= 0 or view.tows > 0
			panel.towText.Text =
				`A tow brings your truck, its load and you back to your base. Free every {(Shop.FREE_TOW_SECONDS - (if state
					then state.business.bonuses.towSeconds
					else 0)) // 60} minutes.`
			panel.towButton.Text = if wait <= 0
				then "Free tow to base"
				elseif view.tows > 0 then `Use a tow ({view.tows} left)`
				else `Free tow in {ContractPanel.clock(wait)}`
			Widgets.recolor(panel.towButton, if canTow then Widgets.COLORS.action else Widgets.COLORS.disabled)
			panel.getTowButton.Visible = not canTow and ShopController.sells("Tow")
			panel.getTowButton.Text = `Get a tow  {ShopController.price("Tow")}`
			panel.abandonButton.Visible = active.state ~= "Completed"
			panel.abandonButton.Text = if os.clock() < abandonArmedUntil then "Tap again to abandon" else "Abandon job"
		else
			ContractPanel.renderBoard(
				panel,
				offers,
				function(offerId: string)
					Window.setOpen(panel.window, false)
					ClientNet.fireContractAction({ action = "Accept", contractId = offerId })
				end,
				if firstJob then Contracts.STARTER.id else nil,
				firstBonus,
				if view
					then ContractPanel.comingText(view.newJobs, view.nextJobAt - Workspace:GetServerTimeNow())
					else ""
			)
		end
	end

	panel.window.Toggled:Connect(render)
	Widgets.onLayout(render)
	Window.bind("Jobs", Enum.KeyCode.J, Enum.KeyCode.DPadRight, toggleBoard)

	panel.abandonButton.Activated:Connect(function()
		if os.clock() < abandonArmedUntil then
			abandonArmedUntil = 0
			Window.setOpen(panel.window, false)
			ClientNet.fireContractAction({ action = "Abandon" })
		else
			abandonArmedUntil = os.clock() + ABANDON_CONFIRM_SECONDS
			render()
		end
	end)
	panel.towButton.Activated:Connect(function()
		local view = contracts()
		if view and (view.tows > 0 or Workspace:GetServerTimeNow() >= view.freeTowAt) then
			Window.setOpen(panel.window, false)
			ClientNet.fireContractAction({ action = "Tow" })
		end
	end)
	panel.getTowButton.Activated:Connect(function()
		ShopController.show("Help")
	end)

	local function drop()
		local view = contracts()
		if view and view.active and view.active.carrying then
			ClientNet.fireFurnitureAction({ action = "Drop" })
		end
	end
	local ok, actionOrErr = pcall(createDropAction, panel.dropButton)
	if ok then
		actionOrErr.Pressed:Connect(drop)
	else
		warn(`[ContractController] Input Action System unavailable, using the button only: {actionOrErr}`)
		panel.dropButton.Activated:Connect(drop)
	end

	StateController.Changed:Connect(function(_state, sections)
		if table.find(sections, "contracts" :: Types.StateSection) then
			render()
		end
	end)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed >= REFRESH_SECONDS then
			elapsed = 0
			render()
		end
	end)
	render()
end

return ContractController
