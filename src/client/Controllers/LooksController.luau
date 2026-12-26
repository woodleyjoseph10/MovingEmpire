--!strict
-- The Looks page of the shop (UI/LooksPanel): try any look on your own truck or character, buy it, or wear one you own.
-- Trying happens on this screen only. ShopController owns the window, the prices and the buying.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local Dress = require(ReplicatedStorage.Shared.Util.Dress)
local FeedbackController = require(script.Parent.FeedbackController)
local Looks = require(ReplicatedStorage.Shared.Config.Looks)
local LooksPanel = require(script.Parent.Parent.UI.LooksPanel)
local StateController = require(script.Parent.StateController)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Widgets = require(script.Parent.Parent.UI.Widgets)

-- What the shop knows about a look: is it for sale, its price as text, and has it been paid but not arrived yet.
export type Offer = { shown: boolean, price: string, arriving: boolean }
export type Desk = {
	offer: (id: string) -> Offer,
	buy: (id: string) -> (),
	close: () -> (),
}

local COLORS = Widgets.COLORS
local SPIN = 0.5 -- radians per second

local LooksController = {}

local panel: LooksPanel.LooksPanel? = nil
local desk: Desk? = nil
local slotId: Looks.Slot = "Paint"
-- What the stage shows: the worn looks plus everything tried since the page opened.
local trying: { [string]: string } = {}
local angle = 0
-- Looking at the head only: the camera swings in front of it instead of going round.
local close = false
local radius, focus = 3, Vector3.zero
local shownKind = ""

local function ownedSet(): ({ [string]: boolean }, { [string]: string })
	local state = StateController.get()
	local owned: { [string]: boolean } = {}
	for _, id in if state then state.business.looks.owned else {} do
		owned[id] = true
	end
	return owned, if state then state.business.looks.worn else {}
end

-- A still copy of the player's own character. Nil while they have none.
local function copyCharacter(): Model?
	local character = Players.LocalPlayer.Character
	if character == nil then
		return nil
	end
	local before = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = before
	for _, item in copy:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("BillboardGui") or item:IsA("Sound") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
			item.LocalTransparencyModifier = 0
		end
	end
	copy:PivotTo(CFrame.new())
	return copy
end

local function copyTruck(): Model?
	local state = StateController.get()
	local definition = Vehicles.get(if state then state.business.selectedVehicle else Vehicles.STARTER_ID)
	local models = ReplicatedStorage:FindFirstChild("LookModels")
	local source = if definition and definition.body and models then models:FindFirstChild(definition.body) else nil
	if source == nil or not source:IsA("BasePart") then
		return nil
	end
	local model = Instance.new("Model")
	local body = source:Clone()
	body.Name = "Body"
	body.CFrame = CFrame.Angles(0, math.pi, 0) -- meshes come in turned round
	body.Anchored = true
	body.Parent = model
	return model
end

-- Puts the truck or the player on the stage, wearing what is being tried.
local function setStage(current: LooksPanel.LooksPanel, fresh: boolean)
	local kind = if slotId == "Paint" then "Truck" else "Person"
	local model = current.world:FindFirstChildOfClass("Model")
	if fresh or kind ~= shownKind or model == nil then
		current.world:ClearAllChildren()
		shownKind = kind
		model = if kind == "Truck" then copyTruck() else copyCharacter()
		if model then
			model.Parent = current.world
		end
	end
	Widgets.clear(current.plateSpot)
	current.plateSpot.Visible = slotId == "Plate" or slotId == "Title"
	close = false
	if model == nil then
		return
	end
	if kind == "Truck" then
		Dress.paint(model, trying.Paint)
		focus, radius = Vector3.zero, model:GetExtentsSize().Magnitude * 0.44
		return
	end
	Dress.wear(model, trying)
	Dress.plate(current.plateSpot, Players.LocalPlayer.DisplayName, trying)
	local head = model:FindFirstChild("Head")
	if slotId ~= "Uniform" and slotId ~= "Effect" and head and head:IsA("BasePart") then
		-- Room above it for a hat.
		close, focus, radius = true, head.Position + Vector3.new(0, 0.3, 0), 1.6
	else
		focus, radius = Vector3.new(0, 0.2, 0), 3.4
	end
end

local function turn(current: LooksPanel.LooksPanel)
	local camera, size = current.viewport.CurrentCamera, current.viewport.AbsoluteSize
	if camera == nil or size.Y < 1 then
		return
	end
	local half = math.rad(camera.FieldOfView / 2)
	local narrow = math.min(half, math.atan(math.tan(half) * size.X / size.Y))
	local around = if close then math.sin(angle) * 0.7 else angle + 0.6
	local from = CFrame.Angles(0, math.pi + around, 0) * CFrame.Angles(math.rad(if close then -4 else -12), 0, 0)
	camera.CFrame = CFrame.new(focus) * from * CFrame.new(0, 0, radius / math.sin(narrow))
end

function LooksController.render(fresh: boolean)
	local current, sales = panel, desk
	if current == nil or sales == nil or not current.root.Visible then
		return
	end
	local owned, worn = ownedSet()
	Widgets.clear(current.slotBar)
	Widgets.clear(current.tiles)
	for index, slot in Looks.SLOTS do
		LooksPanel.addSlot(current, slot, index, slot.id == slotId).Activated:Connect(function()
			slotId = slot.id
			angle = 0
			current.tiles.CanvasPosition = Vector2.zero
			LooksController.render(false)
		end)
		if slot.id == slotId then
			current.who.Text = `{slot.displayName}: {string.lower(slot.who)}`
		end
	end

	local chosen: string? = trying[slotId]
	local function add(id: string?, name: string, status: string, color: Color3, order: number)
		LooksPanel.addTile(current, name, status, color, order, chosen == id).Activated:Connect(function()
			if id then
				trying[slotId] = id
			else
				trying[slotId] = nil
			end
			LooksController.render(false)
		end)
	end
	add(nil, "Standard", if worn[slotId] == nil then "✓ On" else "Free", COLORS.tab, 0)
	for index, look in Looks.LIST do
		local offer = sales.offer(look.id)
		if look.slot == slotId and (offer.shown or owned[look.id]) then
			local status = if worn[slotId] == look.id then "✓ On" elseif owned[look.id] then "Yours" else offer.price
			add(look.id, look.displayName, status, look.color, index)
		end
	end

	local look = Looks.get(chosen)
	current.name.Text = if look then look.displayName else "Standard"
	current.play.Visible = slotId == "Effect"
	if chosen == worn[slotId] then
		current.action.Text = "✓ On"
		Widgets.recolor(current.action, COLORS.disabled)
	elseif chosen == nil or owned[chosen] then
		current.action.Text = "Use"
		Widgets.recolor(current.action, COLORS.action)
	else
		local offer = sales.offer(chosen)
		current.action.Text = if offer.arriving then "…" else offer.price
		Widgets.recolor(current.action, COLORS.accept)
	end
	setStage(current, fresh)
end

local function act()
	local sales = desk
	local owned, worn = ownedSet()
	local chosen: string? = trying[slotId]
	if sales == nil or chosen == worn[slotId] then
		return
	end
	if chosen == nil or owned[chosen] then
		ClientNet.fireCompanyAction({ action = "WearLook", id = chosen or slotId })
	elseif not sales.offer(chosen).arriving then
		sales.buy(chosen)
	end
end

-- Shows or hides the page; it opens with what the player wears.
function LooksController.setVisible(visible: boolean)
	local current = panel
	if current == nil or current.root.Visible == visible then
		return
	end
	current.root.Visible = visible
	if visible then
		local _, worn = ownedSet()
		trying = table.clone(worn)
		angle = 0
		LooksController.render(true)
	else
		current.world:ClearAllChildren()
	end
end

function LooksController.mount(parent: Instance, sales: Desk): Frame
	local created = LooksPanel.create(parent)
	panel, desk = created, sales
	created.action.Activated:Connect(act)
	created.play.Activated:Connect(function()
		sales.close()
		FeedbackController.celebrate(Players.LocalPlayer.Character, trying.Effect)
	end)
	RunService.RenderStepped:Connect(function(delta: number)
		if created.root.Visible then
			angle += delta * SPIN
			turn(created)
		end
	end)
	return created.root
end

return LooksController
