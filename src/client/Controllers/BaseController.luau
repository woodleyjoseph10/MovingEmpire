--!strict
-- What makes the upgrades of a company base worth watching: everybody sees a new building unpack itself on its lot
-- (UI/Unpack; the owner's own scene is in RevealController), and a parcel hangs over the owner's UPGRADES sign as long as
-- there is a step they can build. All on this device: the server only says what stands on which lot.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Base = require(ReplicatedStorage.Shared.Config.Base)
local Business = require(ReplicatedStorage.Shared.Logic.Business)
local Language = require(script.Parent.Parent.UI.Language)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)
local Unpack = require(script.Parent.Parent.UI.Unpack)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local COLORS = Widgets.COLORS
-- Farther away nobody sees it.
local SIGHT = 450
local WAIT = 4
local FLOAT = TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

local localPlayer = Players.LocalPlayer
local BaseController = {}

local parcel: Model? = nil
local shownStep: string? = nil

local function lots(): { Instance }
	local district = Workspace:FindFirstChild("District")
	local folder = district and district:FindFirstChild("Lots")
	return if folder then folder:GetChildren() else {}
end

function BaseController.ownLot(): Instance?
	for _, lot in lots() do
		if lot:GetAttribute("OwnerUserId") == localPlayer.UserId then
			return lot
		end
	end
	return nil
end

-- Which way the street is, seen from the lot.
function BaseController.street(lot: Instance): Vector3
	local yard, sign = lot:FindFirstChild("Yard"), lot:FindFirstChild("Sign")
	if yard and sign and yard:IsA("BasePart") and sign:IsA("BasePart") then
		local way = (sign.Position - yard.Position) * Vector3.new(0, 0, 1)
		if way.Magnitude > 0 then
			return way.Unit
		end
	end
	return -Vector3.zAxis
end

-- The scene of a step that was built. Waits for the step to arrive; nil if it does not.
function BaseController.unpack(lot: Instance, track: string, index: number): Unpack.Unpack?
	local late = os.clock() + WAIT
	local built = lot:FindFirstChild(`{track}Step`)
	while lot:GetAttribute(track) ~= index or built == nil or built:FindFirstChildWhichIsA("BasePart", true) == nil do
		if os.clock() > late then
			return nil
		end
		task.wait(0.1)
		built = lot:FindFirstChild(`{track}Step`)
	end
	if built == nil or not built:IsA("Model") then
		return nil
	end
	local spot: Vector3? = nil
	if track == "Yard" then
		-- On the tarmac in front of the newest bay: the bays have trucks in them.
		local spawns = lot:FindFirstChild("TruckSpawns")
		local bays = if spawns then spawns:GetChildren() else {}
		table.sort(bays, function(a: Instance, b: Instance): boolean
			return a.Name < b.Name
		end)
		local bay: Instance? = bays[math.min(Base.STEPS.Yard[index].bays, #bays)]
		if bay and bay:IsA("BasePart") then
			spot = (bay.CFrame * CFrame.new(0, 0, -bay.Size.Z / 2 - 9)).Position
		end
	end
	return Unpack.new(built, spot)
end

-- Somebody else's new building.
local function watch(lot: Instance)
	lot:GetAttributeChangedSignal("Built"):Connect(function()
		local track, index = string.match(tostring(lot:GetAttribute("Built")), "^(%a+):(%d+)$")
		local yard = lot:FindFirstChild("Yard")
		if track == nil or index == nil or lot:GetAttribute("OwnerUserId") == localPlayer.UserId then
			return
		end
		if
			not (yard and yard:IsA("BasePart"))
			or (yard.Position - Workspace.CurrentCamera.CFrame.Position).Magnitude > SIGHT
		then
			return
		end
		local scene = BaseController.unpack(lot, track, tonumber(index) :: number)
		if scene == nil then
			return
		end
		local t = 0
		local frames: RBXScriptConnection
		frames = RunService.PreRender:Connect(function(dt: number)
			t += dt
			local ok, err = pcall(scene.draw, t)
			if not ok or t > Unpack.DONE then
				frames:Disconnect()
				scene.finish()
				if not ok then
					warn(`[BaseController] {err}`)
				end
			end
		end)
	end)
end

local function part(parent: Instance, size: Vector3, at: CFrame, color: Color3): Part
	local made = Instance.new("Part")
	made.Size, made.CFrame, made.Color = size, at, color
	made.Material = Enum.Material.SmoothPlastic
	made.Anchored = true
	made.CanCollide, made.CanQuery, made.CanTouch = false, false, false
	made.Parent = parent
	return made
end

-- A moving box that floats and turns over the sign, with the name of what is in it.
local function hang(sign: BasePart, step: Base.Step)
	local model = Instance.new("Model")
	model.Name = "ReadyToBuild"
	local at = CFrame.new(sign.Position + Vector3.new(0, 5, 0))
	local box = part(model, Vector3.new(3.4, 2.8, 3.4), at, COLORS.kraft)
	part(model, Vector3.new(0.7, 2.86, 3.46), at, COLORS.tape)
	part(model, Vector3.new(3.46, 0.9, 1.6), at, COLORS.action)
	model.PrimaryPart = box

	local board = Instance.new("BillboardGui")
	board.Name = "Label"
	board.Size = UDim2.fromScale(11, 3.4)
	board.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	board.MaxDistance = 140
	board.LightInfluence = 0
	board.Adornee = box
	board.Parent = model
	local top = Widgets.title(board, "READY TO BUILD", 40, COLORS.gold)
	local name = Widgets.title(board, `{Language.text(step.displayName)}  {Widgets.money(step.price)}`, 40)
	for index, label in { top, name } do
		label.AutomaticSize = Enum.AutomaticSize.None
		label.Position, label.Size = UDim2.fromScale(0, (index - 1) * 0.5), UDim2.fromScale(1, 0.5)
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Center
	end
	model.Parent = Workspace
	for _, piece in model:GetChildren() do
		if piece:IsA("BasePart") then
			-- Half a turn and up, then back: no code runs for it.
			TweenService
				:Create(piece, FLOAT, { CFrame = piece.CFrame * CFrame.new(0, 0.9, 0) * CFrame.Angles(0, 1.2, 0) })
				:Play()
		end
	end
	parcel = model
end

local function render(state: Types.PlayerStateView)
	local ready: Base.Step? = nil
	for _, track in Base.TRACKS do
		local step = Base.next(state.business.base, track)
		if
			step
			and Business.checkBaseUpgrade(state.company.level, state.money, state.business.base, step.id).ok
			and (ready == nil or step.price < ready.price)
		then
			ready = step
		end
	end
	local lot = BaseController.ownLot()
	local sign = lot and lot:FindFirstChild("UpgradeSign")
	local id = if ready and sign then ready.id else nil
	if id == shownStep and (id == nil or (parcel and parcel.Parent)) then
		return
	end
	if parcel then
		parcel:Destroy()
		parcel = nil
	end
	shownStep = id
	if ready and sign and sign:IsA("BasePart") then
		hang(sign, ready)
	end
end

function BaseController.start()
	local district = Workspace:WaitForChild("District")
	local folder = district:WaitForChild("Lots", 10)
	if folder == nil then
		return -- a map without lots
	end
	for _, lot in folder:GetChildren() do
		watch(lot)
	end
	folder.ChildAdded:Connect(watch)
	StateController.Changed:Connect(render)
	local state = StateController.get()
	if state then
		render(state)
	end
end

return BaseController
