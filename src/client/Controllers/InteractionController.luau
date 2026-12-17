--!strict
-- Local ProximityPrompts for the player's own boxes and truck cargo slots. Prompts are only
-- a convenience: each fires a FurnitureAction request that the server fully re-validates.
-- Other players' items get no prompts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)

local localPlayer = Players.LocalPlayer

local InteractionController = {}

local function isCarrying(): boolean
	return localPlayer:GetAttribute("CarryingItemId") ~= nil
end

local itemPrompts: { [ProximityPrompt]: Model } = {}
local slotPrompts: { [ProximityPrompt]: Attachment } = {}

local function refreshItemPrompt(prompt: ProximityPrompt, model: Model)
	local state = model:GetAttribute("ItemState")
	prompt.Enabled = not isCarrying() and (state == "AtProperty" or state == "Dropped")
end

local function refreshSlotPrompt(prompt: ProximityPrompt, slot: Attachment)
	local filled = slot:GetAttribute("ItemId") ~= ""
	local index = slot:GetAttribute("SlotIndex")
	if isCarrying() then
		prompt.Enabled = not filled
		prompt.ActionText = "Load"
	else
		prompt.Enabled = filled
		prompt.ActionText = "Unload"
	end
	prompt.ObjectText = `Cargo slot {index}`
end

local function refreshAll()
	for prompt, model in itemPrompts do
		refreshItemPrompt(prompt, model)
	end
	for prompt, slot in slotPrompts do
		refreshSlotPrompt(prompt, slot)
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

local function watchItem(model: Instance)
	if not model:IsA("Model") or model:GetAttribute("OwnerUserId") ~= localPlayer.UserId then
		return
	end
	local itemId = model:GetAttribute("ItemId")
	local root = model:FindFirstChild("Root") or model:WaitForChild("Root", 5)
	if type(itemId) ~= "string" or root == nil or not root:IsA("BasePart") then
		return
	end
	local displayName = model:GetAttribute("DisplayName")
	local prompt = newPrompt(
		root,
		"Pick up",
		if type(displayName) == "string" then displayName else "Item",
		Furniture.PICKUP_DISTANCE
	)
	itemPrompts[prompt] = model
	prompt.Triggered:Connect(function()
		ClientNet.fireFurnitureAction({ action = "PickUp", itemId = itemId })
	end)
	model:GetAttributeChangedSignal("ItemState"):Connect(function()
		refreshItemPrompt(prompt, model)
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
	if type(truckId) ~= "string" or chassis == nil then
		return
	end
	for _, slot in chassis:GetChildren() do
		local index = slot:GetAttribute("SlotIndex")
		if slot:IsA("Attachment") and type(index) == "number" then
			local prompt = newPrompt(slot, "Load", `Cargo slot {index}`, Furniture.SLOT_DISTANCE)
			prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
			slotPrompts[prompt] = slot
			prompt.Triggered:Connect(function()
				local action = if isCarrying() then "Load" else "Unload"
				if action == "Load" then
					ClientNet.fireFurnitureAction({ action = "Load", truckId = truckId, slot = index })
				else
					ClientNet.fireFurnitureAction({ action = "Unload", truckId = truckId, slot = index })
				end
			end)
			slot:GetAttributeChangedSignal("ItemId"):Connect(function()
				refreshSlotPrompt(prompt, slot)
			end)
			prompt.Destroying:Connect(function()
				slotPrompts[prompt] = nil
			end)
			refreshSlotPrompt(prompt, slot)
		end
	end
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

function InteractionController.start()
	localPlayer:GetAttributeChangedSignal("CarryingItemId"):Connect(refreshAll)
	watchFolder("Furniture", watchItem)
	watchFolder("Vehicles", watchTruck)
end

return InteractionController
