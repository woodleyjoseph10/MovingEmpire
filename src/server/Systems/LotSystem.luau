--!strict
-- Gives each player one company lot on Depot Avenue for as long as they are in the server
-- (docs/COMPANY_BASE.md): their truck, their spawn point and the sign with their company's name.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local District = require(ServerScriptService.Server.World.District)
local HouseReservations = require(ServerScriptService.Server.Logic.HouseReservations)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)

local FREE_TEXT = "FREE LOT"

-- The first free lot, so companies stand next to each other.
local book = HouseReservations.new(function(): number
	return 1
end)
local lots: { [Player]: District.Lot } = {}

local LotSystem = {}

local function write(lot: District.Lot, text: string)
	for _, item in if lot.sign then lot.sign:GetDescendants() else {} do
		if item:IsA("TextLabel") then
			item.Text = text
		end
	end
end

local function release(player: Player)
	local lot = lots[player]
	if lot then
		lots[player] = nil
		if #HouseReservations.release(book, tostring(player.UserId)) > 0 then
			write(lot, FREE_TEXT)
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
		local company = if data then data.company.name else ""
		write(lot, if company ~= "" then company else `{player.DisplayName}'s Moving Co.`)
	end
	return lot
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

function LotSystem.init()
	Players.PlayerRemoving:Connect(release)
end

function LotSystem.start()
	for _, lot in District.getLots() do
		if HouseReservations.isFree(book, lot.name) then
			write(lot, FREE_TEXT)
		end
	end
end

return LotSystem
