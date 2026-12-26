--!strict
-- Gives each player one company lot on Depot Avenue for as long as they are in the server
-- (docs/COMPANY_BASE.md): their truck, their spawn point, the sign with their company's name and looks
-- (Shared.Util.Brand) and the office and yard they have built (Shared.Config.Base).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Base = require(ReplicatedStorage.Shared.Config.Base)
local Brand = require(ReplicatedStorage.Shared.Util.Brand)
local CompanySystem = require(script.Parent.CompanySystem)
local District = require(ServerScriptService.Server.World.District)
local HouseReservations = require(ServerScriptService.Server.Logic.HouseReservations)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local VehicleSystem = require(script.Parent.VehicleSystem)

local FREE_TEXT = "FREE LOT"
-- Moving a player home is checked and repeated this often; this close to the spawn point they have arrived.
local MOVE_ATTEMPTS, MOVE_CHECK_SECONDS, ARRIVED = 5, 0.5, 12

-- The first free lot, so companies stand next to each other.
local book = HouseReservations.new(function(): number
	return 1
end)
local lots: { [Player]: District.Lot } = {}

local LotSystem = {}

local function write(lot: District.Lot, text: string, worn: { [string]: string })
	local sign, old = lot.sign, lot.folder:FindFirstChild("GateLook")
	if old then
		old:Destroy()
	end
	if sign and sign:IsA("BasePart") then
		Brand.board(sign, text, worn)
		Brand.gate(sign.CFrame, worn).Parent = lot.folder
	end
end

-- The company's name and looks on the lot that is the player's alone.
local function brand(player: Player)
	local lot, data = LotSystem.getOwn(player), PlayerDataSystem.getData(player)
	if lot and data then
		write(lot, CompanySystem.getName(player), data.cosmetics.worn)
	end
end

-- Sends home whoever stands or is parked where something was just built.
function LotSystem.clearOut(built: Instance)
	for _, part in built:GetDescendants() do
		if not part:IsA("BasePart") or not part.CanCollide then
			continue
		end
		local hits = Workspace:GetPartBoundsInBox(part.CFrame, part.Size)
		local function touches(model: Instance?): boolean
			for _, hit in if model then hits else {} do
				if hit:IsDescendantOf(model :: Instance) then
					return true
				end
			end
			return false
		end
		for _, truck in VehicleSystem.listAll() do
			if touches(truck.model) then
				local driver = truck.driver
				VehicleSystem.sendToBay(truck)
				if driver then
					LotSystem.sendHome(driver, true)
				end
			end
		end
		for _, player in Players:GetPlayers() do
			if touches(player.Character) then
				LotSystem.sendHome(player, false)
			end
		end
	end
end

-- Puts the office and the yard of these steps on the lot. A map without designs has nothing to show.
local function build(lot: District.Lot, progress: Base.Progress)
	local designs = ServerStorage:FindFirstChild("CompanyLots")
	local own = designs and designs:FindFirstChild(lot.name)
	for _, track in Base.TRACKS do
		local step = Base.current(progress, track)
		local design = own and own:FindFirstChild(step.id)
		if design and lot.folder:GetAttribute(track) ~= step.index then
			local old = lot.folder:FindFirstChild(`{track}Step`)
			if old then
				old:Destroy()
			end
			local built = design:Clone()
			built.Name = `{track}Step`
			built.Parent = lot.folder
			lot.folder:SetAttribute(track, step.index)
			LotSystem.clearOut(built)
		end
	end
end

local function release(player: Player)
	local lot = lots[player]
	if lot then
		lots[player] = nil
		if #HouseReservations.release(book, tostring(player.UserId)) > 0 then
			write(lot, FREE_TEXT, {})
			lot.folder:SetAttribute("OwnerUserId", nil)
			build(lot, Base.start())
		end
	end
end

-- The player's lot, handed out on the first call. With more players than lots the rest share the first
-- one, as everybody does on a map with a single depot. Nil only on a map without any.
function LotSystem.get(player: Player): District.Lot?
	if lots[player] or player.Parent ~= Players then
		return lots[player]
	end
	local all, names = District.getLots(), {}
	for index, lot in all do
		names[index] = lot.name
	end
	local name = HouseReservations.reserve(book, names, tostring(player.UserId))
	local lot = all[if name then table.find(names, name) :: number else 1]
	lots[player] = lot
	if name then
		local data = PlayerDataSystem.getData(player)
		lot.folder:SetAttribute("OwnerUserId", player.UserId)
		brand(player)
		build(lot, if data then data.base else Base.start())
	end
	return lot
end

-- The lot a player was given, when it is theirs alone. Hands out none, so it is safe while they leave.
function LotSystem.getOwn(player: Player): District.Lot?
	local lot = lots[player]
	return if lot and lot.folder:GetAttribute("OwnerUserId") == player.UserId then lot else nil
end

-- True when `position` is on the player's lot (or the map has none).
function LotSystem.isAt(player: Player, position: Vector3): boolean
	local lot = LotSystem.get(player)
	if lot == nil then
		return true
	end
	local at, half = lot.yard.CFrame:PointToObjectSpace(position), lot.yard.Size / 2
	return math.abs(at.X) <= half.X and math.abs(at.Z) <= half.Z
end

-- Takes a player to the spawn point of their lot. A driver's own device still holds them in the seat for a moment
-- and undoes an early move, so that one waits.
function LotSystem.sendHome(player: Player, driving: boolean)
	local lot = LotSystem.get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if lot == nil or character == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	local home = lot.returnPoint.CFrame * CFrame.new(0, 3, 0)
	task.spawn(function()
		for attempt = 1, MOVE_ATTEMPTS do
			if driving or attempt > 1 then
				task.wait(MOVE_CHECK_SECONDS)
			end
			if character.Parent == nil or (attempt > 1 and (root.Position - home.Position).Magnitude < ARRIVED) then
				return
			end
			character:PivotTo(home)
		end
	end)
end

function LotSystem.init()
	Players.PlayerRemoving:Connect(release)
	CompanySystem.NameChanged:Connect(brand)
	PlayerDataSystem.DataChanged:Connect(function(player: Player, section: string)
		local lot, data = lots[player], PlayerDataSystem.getData(player)
		if section == "base" and lot and data and lot.folder:GetAttribute("OwnerUserId") == player.UserId then
			build(lot, data.base)
		elseif section == "cosmetics" then
			brand(player)
		end
	end)
end

function LotSystem.start()
	for _, lot in District.getLots() do
		if HouseReservations.isFree(book, lot.name) then
			write(lot, FREE_TEXT, {})
			build(lot, Base.start())
		end
	end
end

return LotSystem
