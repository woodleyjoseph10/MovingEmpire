--!strict
-- Local ProximityPrompts for the player's own items and for the tailgate and back door of their truck. Prompts are
-- only a convenience: each fires a FurnitureAction request that the server fully re-validates.
-- Other players' items get no prompts. Also plays the carry pose on your own character while you
-- hold something, and flashes items as they are delivered.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)

local localPlayer = Players.LocalPlayer

-- Arms-forward holding pose (the standard R15 "tool none" animation, also used by the NPC crew).
local CARRY_ANIMATION = "rbxassetid://507768375"

local InteractionController = {}

local function isCarrying(): boolean
	return localPlayer:GetAttribute("CarryingItemId") ~= nil
end

local itemPrompts: { [ProximityPrompt]: Model } = {}
local tailgatePrompts: { [ProximityPrompt]: Model } = {}
-- Pixels between the two prompts at the back of the truck: the door's is the upper one.
local DOOR_PROMPT_UP = -84
-- Before the drive "Unload" takes a longer press: it is on the key that loads, and quick presses took boxes out again.
local HOLD_TO_UNLOAD = 0.8

local function ownsEquipment(id: string): boolean
	local state = StateController.get()
	return state ~= nil and table.find(state.business.equipment, id) ~= nil
end

-- "Sofa · Large, rolls on your Dolly" / "Sofa · Large, slow by hand (a Dolly helps)".
local function itemLabel(model: Model): string
	local displayName = model:GetAttribute("DisplayName")
	local name = if type(displayName) == "string" then displayName else "Item"
	local furnitureId = model:GetAttribute("FurnitureId")
	local definition = if type(furnitureId) == "string" then Furniture.get(furnitureId) else nil
	if definition == nil or definition.size == "Small" then
		return name
	end
	local tool = definition.tool
	if tool == nil then
		return `{name} · {definition.size}`
	end
	local toolName = if tool == "HandTruck" then "Hand Truck" else tool
	if ownsEquipment(tool) then
		return `{name} · {definition.size}, rolls on your {toolName}`
	end
	return `{name} · {definition.size}, slow by hand (a {toolName} helps)`
end

local function refreshItemPrompt(prompt: ProximityPrompt, model: Model)
	local state = model:GetAttribute("ItemState")
	prompt.Enabled = not isCarrying() and (state == "AtProperty" or state == "Dropped")
	prompt.ObjectText = itemLabel(model)
end

local function refreshTailgate(prompt: ProximityPrompt, model: Model)
	local count = model:GetAttribute("CargoCount")
	local used = model:GetAttribute("CargoUsed")
	local loaded = if type(count) == "number" then count else 0
	local open = model:GetAttribute("DoorOpen") == true
	local summary =
		`{loaded} item{if loaded == 1 then "" else "s"} · {if type(used) == "number" then used else 0}% full`
	if isCarrying() then
		prompt.Enabled = open
		prompt.ActionText = "Load"
		prompt.HoldDuration = 0
	else
		local state = StateController.get()
		local job = state and state.contracts.active
		prompt.HoldDuration = if job and (job.state == "Accepted" or job.state == "Loading") then HOLD_TO_UNLOAD else 0
		local nextName = model:GetAttribute("CargoNext")
		prompt.Enabled = open and loaded > 0
		prompt.ActionText = if type(nextName) == "string" and nextName ~= "" then `Unload {nextName}` else "Unload"
	end
	prompt.ObjectText = `Truck · {summary}`
end

local function refreshAll()
	for prompt, model in itemPrompts do
		refreshItemPrompt(prompt, model)
	end
	for prompt, model in tailgatePrompts do
		refreshTailgate(prompt, model)
	end
end

local function newPrompt(parent: Instance, actionText: string, objectText: string, distance: number): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = distance
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Parent = parent
	return prompt
end

local function flash(model: Model)
	local highlight = Instance.new("Highlight")
	highlight.FillColor = Color3.fromRGB(120, 230, 140)
	highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
	highlight.FillTransparency = 0.5
	highlight.Parent = model
	task.delay(1.2, function()
		highlight:Destroy()
	end)
end

local function watchItem(model: Instance)
	if not model:IsA("Model") or model:GetAttribute("OwnerUserId") ~= localPlayer.UserId then
		return
	end
	local itemId = model:GetAttribute("ItemId")
	local root = model:FindFirstChild("Root") or model:WaitForChild("Root", 5)
	if type(itemId) ~= "string" or root == nil or not root:IsA("BasePart") then
		return
	end
	-- An item that streamed out and back in still has its prompt.
	if root:FindFirstChildOfClass("ProximityPrompt") then
		return
	end
	-- Long pieces get prompts from further away (their centre is far from where you stand).
	local reach = Furniture.PICKUP_DISTANCE
	local prompt = newPrompt(root, "Pick up", itemLabel(model), reach)
	itemPrompts[prompt] = model
	prompt.Triggered:Connect(function()
		ClientNet.fireFurnitureAction({ action = "PickUp", itemId = itemId })
	end)
	model:GetAttributeChangedSignal("ItemState"):Connect(function()
		refreshItemPrompt(prompt, model)
		if model:GetAttribute("ItemState") == "Delivered" then
			flash(model)
		end
	end)
	prompt.Destroying:Connect(function()
		itemPrompts[prompt] = nil
	end)
	refreshItemPrompt(prompt, model)
end

local function watchTruck(model: Instance)
	if not model:IsA("Model") or model:GetAttribute("OwnerUserId") ~= localPlayer.UserId then
		return
	end
	local truckId = model:GetAttribute("TruckId")
	local chassis = model:FindFirstChild("Chassis") or model:WaitForChild("Chassis", 5)
	local tailgate = chassis and (chassis:FindFirstChild("Tailgate") or chassis:WaitForChild("Tailgate", 5))
	if type(truckId) ~= "string" or tailgate == nil or not tailgate:IsA("Attachment") then
		return
	end
	local prompt = newPrompt(tailgate, "Load", "Truck", Furniture.TAILGATE_DISTANCE)
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	tailgatePrompts[prompt] = model
	prompt.Triggered:Connect(function()
		if isCarrying() then
			ClientNet.fireFurnitureAction({ action = "Load", truckId = truckId })
		else
			ClientNet.fireFurnitureAction({ action = "Unload", truckId = truckId })
		end
	end)
	for _, attribute in { "CargoCount", "CargoUsed", "CargoNext", "DoorOpen" } do
		model:GetAttributeChangedSignal(attribute):Connect(function()
			refreshTailgate(prompt, model)
		end)
	end

	local door = newPrompt(tailgate, "Open door", "Truck", Furniture.TAILGATE_DISTANCE)
	door.KeyboardKeyCode, door.GamepadKeyCode = Enum.KeyCode.R, Enum.KeyCode.DPadDown
	door.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	local function refreshDoor()
		local open = model:GetAttribute("DoorOpen") == true
		door.ActionText = if open then "Close door" else "Open door"
		-- Alone it sits where the other one would be.
		door.UIOffset = Vector2.new(0, if prompt.Enabled then DOOR_PROMPT_UP else 0)
	end
	door.Triggered:Connect(function()
		ClientNet.fireFurnitureAction({
			action = "Door",
			truckId = truckId,
			open = model:GetAttribute("DoorOpen") ~= true,
		})
	end)
	model:GetAttributeChangedSignal("DoorOpen"):Connect(refreshDoor)
	prompt:GetPropertyChangedSignal("Enabled"):Connect(refreshDoor)
	refreshDoor()
	prompt.Destroying:Connect(function()
		tailgatePrompts[prompt] = nil
	end)
	refreshTailgate(prompt, model)
end

local function watchFolder(name: string, onChild: (Instance) -> ())
	task.spawn(function()
		local folder = Workspace:WaitForChild(name)
		folder.ChildAdded:Connect(function(child)
			task.spawn(onChild, child)
		end)
		for _, child in folder:GetChildren() do
			task.spawn(onChild, child)
		end
	end)
end

-- Holds the carry pose while CarryingItemId is set (client-played animations on your own
-- character replicate to everyone).
local carryTrack: AnimationTrack? = nil

local function updateCarryPose()
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if isCarrying() and animator then
		if carryTrack == nil then
			local animation = Instance.new("Animation")
			animation.AnimationId = CARRY_ANIMATION
			local track = animator:LoadAnimation(animation)
			track.Priority = Enum.AnimationPriority.Action
			track.Looped = true
			carryTrack = track
		end
		local track = carryTrack :: AnimationTrack
		if not track.IsPlaying then
			track:Play(0.2)
		end
	else
		local track = carryTrack
		if track then
			track:Stop(0.2)
		end
	end
end

function InteractionController.start()
	localPlayer:GetAttributeChangedSignal("CarryingItemId"):Connect(function()
		refreshAll()
		updateCarryPose()
	end)
	localPlayer.CharacterAdded:Connect(function()
		carryTrack = nil
	end)
	-- Equipment purchases change the item hints, a job's state how long unloading takes.
	StateController.Changed:Connect(function(_state, sections)
		if
			table.find(sections, "business" :: Types.StateSection)
			or table.find(sections, "contracts" :: Types.StateSection)
		then
			refreshAll()
		end
	end)
	watchFolder("Furniture", watchItem)
	watchFolder("Vehicles", watchTruck)
end

return InteractionController
