--!strict
-- Contract panel, objective line, waypoint and the Drop action. Reads the mirrored state; the
-- only things it sends are Accept/Abandon and Drop requests, which the server validates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local ContractPanel = require(script.Parent.Parent.UI.ContractPanel)
local Objective = require(script.Parent.Parent.UI.Objective)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)
local Waypoint = require(script.Parent.Parent.UI.Waypoint)

local REFRESH_SECONDS = 0.25
local NEAR_PROPERTY_DISTANCE = 70
local ABANDON_CONFIRM_SECONDS = 3

local localPlayer = Players.LocalPlayer

local ContractController = {}

-- The local player's own truck model, if it is streamed in.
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
	local seat = humanoid and humanoid.SeatPart
	return seat ~= nil and seat:IsA("VehicleSeat") and seat:IsDescendantOf(truck)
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

	local function contracts(): Types.ContractsView?
		local state = StateController.get()
		return if state then state.contracts else nil
	end

	local function render()
		local view = contracts()
		local active = view and view.active
		local offers = if view then view.offers else {}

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
			})

			panel.frame.Visible = true
			panel.board.Visible = false
			panel.progress.Visible = true
			panel.reward.Visible = true
			panel.title.Text = active.title
			panel.objective.Text = objective.text
			panel.progress.Text = Objective.progressText(active)
			panel.reward.Text = if active.wages > 0 or active.bonusPay > 0
				then `Reward: ${active.payout} (base ${active.grossPay} + ${active.bonusPay} - ${active.wages} wages) · {active.xp} XP`
				else `Reward: ${active.payout} · {active.xp} XP`
			panel.dropButton.Visible = active.carrying
			if active.state == "Completed" then
				panel.actionButton.Visible = false
			else
				panel.actionButton.Visible = true
				panel.actionButton.BackgroundColor3 = Color3.fromRGB(120, 45, 45)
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
			panel.objective.Text = "Pick a job. Bigger jobs unlock as your company grows."
			panel.progress.Visible = false
			panel.reward.Visible = false
			panel.dropButton.Visible = false
			panel.actionButton.Visible = false
			panel.board.Visible = true
			ContractPanel.renderBoard(panel, offers, function(offerId: string)
				ClientNet.fireContractAction({ action = "Accept", contractId = offerId })
			end)
			Waypoint.hide(waypoint)
		else
			panel.frame.Visible = false
			panel.dropButton.Visible = false
			Waypoint.hide(waypoint)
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
				ClientNet.fireContractAction({ action = "Abandon" })
			else
				abandonArmedUntil = os.clock() + ABANDON_CONFIRM_SECONDS
			end
			render()
			return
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
