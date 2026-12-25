--!strict
-- Contract panel, objective line, waypoint and the Drop action. Reads the mirrored state; the
-- only things it sends are Accept/Abandon/ReturnToBase and Drop requests, which the server validates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local ContractPanel = require(script.Parent.Parent.UI.ContractPanel)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Objective = require(script.Parent.Parent.UI.Objective)
local Objectives = require(ReplicatedStorage.Shared.Config.Objectives)
local Seating = require(ReplicatedStorage.Shared.Logic.Seating)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)
local Waypoint = require(script.Parent.Parent.UI.Waypoint)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local REFRESH_SECONDS = 0.25
local NEAR_PROPERTY_DISTANCE = 70
local ABANDON_CONFIRM_SECONDS = 3

local localPlayer = Players.LocalPlayer

local ContractController = {}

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
	local waypoint = Waypoint.create()
	local abandonArmedUntil = 0
	-- New players see "Return to base" only once they have been out on a job.
	local hasLeftJob = false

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
				input = input,
			})

			panel.frame.Visible = true
			panel.board.Visible = false
			panel.progress.Visible = true
			panel.reward.Visible = true
			panel.title.Text = active.title
			panel.objective.Text = objective.text
			-- Step count and how-to line only while learning (the first job).
			local guiding = firstJob and active.state ~= "Completed"
			panel.step.Visible = guiding
			panel.step.Text = `FIRST JOB · STEP {objective.step} OF {Objective.STEPS}`
			panel.hint.Visible = guiding
			panel.hint.Text = objective.hint

			if objective.target == "truck" and not driving then
				setHighlight(truck)
			elseif objective.target == "property" and not driving and nearProperty and not active.carrying then
				setHighlight(nearestItem(active.propertyPosition))
			else
				setHighlight(nil)
			end
			panel.progress.Text = `{Objective.progressText(active)}\n{ContractPanel.checklistText(active)}`
			panel.progressBar.Visible = true
			panel.progressFill.Size = UDim2.fromScale(Objective.progressFraction(active), 1)
			panel.reward.Text = ContractPanel.rewardText(active) .. (if firstBonus then `\n{firstBonus}` else "")
			panel.dropButton.Visible = active.carrying
			if active.state == "Completed" then
				panel.actionButton.Visible = false
			else
				panel.actionButton.Visible = true
				Widgets.recolor(panel.actionButton, Widgets.COLORS.danger)
				panel.actionButton.Text = if os.clock() < abandonArmedUntil
					then "Tap again to abandon"
					else "Abandon job"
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
			end
			if targetPosition and not (target == "truck" and driving) then
				Waypoint.show(waypoint, Workspace, targetPosition, targetText, rootPosition())
			else
				Waypoint.hide(waypoint)
			end
		elseif #offers > 0 then
			panel.frame.Visible = true
			panel.title.Text = "Job Board"
			panel.objective.Text = if firstJob then "Accept the Starter Move." else "Pick a job."
			panel.step.Visible = false
			panel.hint.Visible = firstJob
			panel.hint.Text = "Your truck waits at the depot. We'll guide you."
			panel.progress.Visible = false
			panel.progressBar.Visible = false
			panel.reward.Visible = firstBonus ~= nil
			panel.reward.Text = firstBonus or ""
			panel.dropButton.Visible = false
			panel.actionButton.Visible = not firstJob or hasLeftJob
			Widgets.recolor(panel.actionButton, Widgets.COLORS.action)
			panel.actionButton.Text = "Return to base"
			panel.board.Visible = true
			ContractPanel.renderBoard(panel, offers, function(offerId: string)
				ClientNet.fireContractAction({ action = "Accept", contractId = offerId })
			end, if firstJob then Contracts.STARTER.id else nil)
			Waypoint.hide(waypoint)
			setHighlight(nil)
		else
			panel.frame.Visible = false
			panel.dropButton.Visible = false
			Waypoint.hide(waypoint)
			setHighlight(nil)
		end
	end

	panel.actionButton.Activated:Connect(function()
		local view = contracts()
		if view == nil then
			return
		end
		local active = view.active
		if active then
			if active.state == "Completed" then
				return
			end
			if os.clock() < abandonArmedUntil then
				abandonArmedUntil = 0
				hasLeftJob = true
				ClientNet.fireContractAction({ action = "Abandon" })
			else
				abandonArmedUntil = os.clock() + ABANDON_CONFIRM_SECONDS
			end
			render()
		else
			ClientNet.fireContractAction({ action = "ReturnToBase" })
		end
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
