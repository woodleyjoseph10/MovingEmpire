--!strict
-- The Looks and Company pages of the shop (UI/LooksPanel): try any look on your own truck, character or gate, buy it,
-- or use one you own.
-- Trying happens on this screen only. ShopController owns the window, the prices and the buying.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Brand = require(ReplicatedStorage.Shared.Util.Brand)
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local CompanyName = require(ReplicatedStorage.Shared.Logic.CompanyName)
local Dress = require(ReplicatedStorage.Shared.Util.Dress)
local FeedbackController = require(script.Parent.FeedbackController)
local Language = require(script.Parent.Parent.UI.Language)
local Looks = require(ReplicatedStorage.Shared.Config.Looks)
local LooksPanel = require(script.Parent.Parent.UI.LooksPanel)
local StateController = require(script.Parent.StateController)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Widgets = require(script.Parent.Parent.UI.Widgets)

-- What the shop knows about a look: is it for sale, its price as text (or the pass or level it comes with),
-- and has it been paid but not arrived yet. `buy` for a look of a pass shows the passes.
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
local group: Looks.Group = "Looks"
local slotId: Looks.Slot = "Paint"
-- What the stage shows: the worn looks plus everything tried since the page opened.
local trying: { [string]: string } = {}
local angle = 0
-- Looking at the head or the gate: the camera swings in front of it instead of going round.
local close = false
local radius, focus = 3, Vector3.zero
-- Half the height to show of something wide; otherwise the radius counts both ways.
local tall: number? = nil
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

function LooksController.truckModel(vehicleId: string): Model?
	local definition = Vehicles.get(vehicleId)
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
	body:SetAttribute("Vehicle", if definition then definition.id else nil)
	body.Parent = model
	return model
end

-- The truck the player drives, in its paint and with the company's logo.
function LooksController.ownTruck(): Model?
	local state = StateController.get()
	local model = LooksController.truckModel(if state then state.business.selectedVehicle else Vehicles.STARTER_ID)
	if model and state then
		Dress.paint(model, state.business.looks.worn.Paint)
		Brand.trucks(model, state.business.looks.worn)
	end
	return model
end

-- The hand truck in the look that is tried.
local function copyTool(): Model?
	local models = ReplicatedStorage:FindFirstChild("LookModels")
	local source = models and models:FindFirstChild("ME_HandTruck")
	if source == nil or not source:IsA("BasePart") then
		return nil
	end
	local model = Instance.new("Model")
	local tool = source:Clone()
	tool.CFrame, tool.Anchored = CFrame.identity, true
	Dress.tool(tool, trying.Tools)
	tool.Parent = model
	return model
end

-- The sign with the company's name (a 3D view shows no text), and below it the logo or the gate.
local function setCompanyStage(current: LooksPanel.LooksPanel)
	local state = StateController.get()
	local name = if state then state.company.name else ""
	LooksPanel.addSign(current, function(holder: Frame)
		Brand.sign(holder, if name ~= "" then name else CompanyName.default(Players.LocalPlayer.DisplayName), trying)
	end)
	if slotId == "Logo" and trying.Logo == nil then
		-- Without a logo trucks keep the moving box that is painted on them.
		local model = LooksController.truckModel(if state then state.business.selectedVehicle else Vehicles.STARTER_ID)
		if model then
			Dress.paint(model, trying.Paint)
			Brand.trucks(model, trying)
			model.Parent = current.world
			focus, radius = Vector3.zero, model:GetExtentsSize().Magnitude * 0.52
		end
		return
	elseif slotId == "Logo" then
		LooksPanel.addLogo(current, function(holder: Frame)
			Brand.panel(holder, trying)
		end)
		return
	end
	Brand.mockGate(trying).Parent = current.world
	close = true
	if slotId == "Figure" and trying.Figure then
		focus, radius = Vector3.new(0, 4.5, 0), 9
	else
		focus, radius, tall = Vector3.new(0, 3, 0), 21, 9
	end
end

-- Puts the truck, the player or the gate on the stage, wearing what is being tried.
local function setStage(current: LooksPanel.LooksPanel, fresh: boolean)
	Widgets.clear(current.plateSpot)
	Widgets.clear(current.logoSpot)
	close, tall = false, nil
	-- The gate is looked at from the front only, so that side gets the light.
	current.viewport.LightDirection = Vector3.new(-0.5, -1, if group == "Company" then 0.8 else -0.8)
	if group == "Company" then
		current.world:ClearAllChildren()
		shownKind = ""
		current.plateSpot.Visible = true
		setCompanyStage(current)
		return
	end
	local kind = if slotId == "Paint" or slotId == "Extra"
		then "Truck"
		elseif slotId == "Tools" then "Tool"
		else "Person"
	local model = current.world:FindFirstChildOfClass("Model")
	if fresh or kind ~= shownKind or model == nil or kind == "Tool" then
		current.world:ClearAllChildren()
		shownKind = kind
		local state = StateController.get()
		model = if kind == "Truck"
			then LooksController.truckModel(if state then state.business.selectedVehicle else Vehicles.STARTER_ID)
			elseif kind == "Tool" then copyTool()
			else copyCharacter()
		if model then
			model.Parent = current.world
		end
	end
	current.plateSpot.Visible = slotId == "Plate" or slotId == "Title"
	if model == nil then
		return
	end
	if kind == "Truck" then
		focus, radius = Vector3.zero, model:GetExtentsSize().Magnitude * 0.52
		Dress.paint(model, trying.Paint)
		Brand.trucks(model, trying)
		return
	elseif kind == "Tool" then
		focus, radius = Vector3.zero, model:GetExtentsSize().Magnitude * 0.5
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
	local across = math.atan(math.tan(half) * size.X / size.Y)
	local away = math.max(radius / math.sin(across), (tall or radius) / math.sin(half))
	local around = if close then math.sin(angle) * 0.7 else angle + 0.6
	local from = CFrame.Angles(0, math.pi + around, 0) * CFrame.Angles(math.rad(if close then -4 else -12), 0, 0)
	camera.CFrame = CFrame.new(focus) * from * CFrame.new(0, 0, away)
end

-- A kind is on the page once there is something to choose in it.
local function hasChoice(slot: Looks.SlotDefinition, owned: { [string]: boolean }, sales: Desk): boolean
	for _, look in Looks.LIST do
		if look.slot == slot.id and (sales.offer(look.id).shown or Looks.owns(owned, look.id)) then
			return true
		end
	end
	return false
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
		if slot.group ~= group or not hasChoice(slot, owned, sales) then
			continue
		end
		LooksPanel.addSlot(current, slot, index, slot.id == slotId).Activated:Connect(function()
			slotId = slot.id
			angle = 0
			current.tiles.CanvasPosition = Vector2.zero
			LooksController.render(false)
		end)
		if slot.id == slotId then
			current.who.Text = `{Language.text(slot.displayName)}: {Language.text(slot.who)}`
		end
	end

	local chosen: string? = trying[slotId]
	local function add(id: string?, name: string, status: string, color: Color3, order: number)
		LooksPanel.addTile(current, name, status, color, order, chosen == id).Activated:Connect(function()
			if id then
				ClientNet.fireShopReport({ step = "Look", id = id })
				trying[slotId] = id
			else
				trying[slotId] = nil
			end
			LooksController.render(false)
		end)
	end
	-- A gate has no figure and no lights of its own.
	local none = if slotId == "Figure" or slotId == "Lights" then "None" else "Standard"
	add(nil, none, if worn[slotId] == nil then "✓ On" else "Free", COLORS.tab, 0)
	for index, look in Looks.LIST do
		local offer = sales.offer(look.id)
		local own = Looks.owns(owned, look.id)
		if look.slot == slotId and (offer.shown or own) then
			local status = if worn[slotId] == look.id
				then "✓ On"
				elseif Looks.isFree(look) then "Free"
				elseif own then "Yours"
				else offer.price
			add(look.id, look.displayName, status, look.color, index)
		end
	end

	local look = Looks.get(chosen)
	current.name.Text = if look then look.displayName else none
	current.play.Visible = slotId == "Effect"
	if chosen == worn[slotId] then
		current.action.Text = "✓ On"
		Widgets.recolor(current.action, COLORS.disabled)
	elseif chosen == nil or Looks.owns(owned, chosen) then
		current.action.Text = "Use"
		Widgets.recolor(current.action, COLORS.action)
	else
		local offer = sales.offer(chosen)
		current.action.Text = if offer.arriving then "…" else offer.price
		Widgets.recolor(current.action, if look and look.level then COLORS.disabled else COLORS.accept)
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
	if chosen == nil or Looks.owns(owned, chosen) then
		ClientNet.fireCompanyAction({ action = "WearLook", id = chosen or slotId })
		return
	end
	local look = Looks.get(chosen)
	-- A look of a level can only be earned.
	if look and look.level == nil and not sales.offer(chosen).arriving then
		sales.buy(chosen)
	end
end

-- Shows the page with the looks of a group, or hides it (nil). It opens with what the player wears.
function LooksController.setGroup(shown: Looks.Group?)
	local current = panel
	if current == nil or (current.root.Visible and shown == group) or (shown == nil and not current.root.Visible) then
		return
	end
	current.root.Visible = shown ~= nil
	if shown then
		if shown ~= group then
			group = shown
			slotId = if shown == "Company" then "Logo" else "Paint"
			current.tiles.CanvasPosition = Vector2.zero
		end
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
