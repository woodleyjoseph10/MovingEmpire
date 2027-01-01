--!strict
-- Argument parsers for client -> server remotes. Each parser takes the raw value the client
-- sent (unknown: anything an exploiter can serialize) and returns a typed Result. The server
-- runs these before any handler sees the data. They live in shared so the client can
-- pre-check its own requests, but only the server's result counts.

local CompanyName = require(script.Parent.Parent.Logic.CompanyName)
local LoadTime = require(script.Parent.Parent.Logic.LoadTime)
local Looks = require(script.Parent.Parent.Config.Looks)
local SettingsConfig = require(script.Parent.Parent.Config.Settings)
local Shop = require(script.Parent.Parent.Config.Shop)
local Types = require(script.Parent.Parent.Types)

type Result<T> = Types.Result<T>
type RawTable = { [unknown]: unknown }

local MAX_KEYS = 16

local Schemas = {}

-- True for real, finite numbers (rejects NaN and +/-inf, which survive remote serialization).
function Schemas.isFiniteNumber(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Returns the value as a table whose keys are all in `allowed`, or nil with a reason.
-- Rejects extra keys, non-string keys and oversized tables.
function Schemas.exactTable(value: unknown, allowed: { [string]: true }): (RawTable?, string?)
	if type(value) ~= "table" then
		return nil, "expected table"
	end
	local t = value :: RawTable
	local count = 0
	for key in t do
		count += 1
		if count > MAX_KEYS then
			return nil, "too many keys"
		end
		if type(key) ~= "string" then
			return nil, "non-string key"
		end
		if not allowed[key :: string] then
			return nil, `unexpected key '{key}'`
		end
	end
	return t, nil
end

-- Server-generated ids are GUIDs (36 characters); anything much longer is not ours.
local MAX_ID_LENGTH = 64

function Schemas.isId(value: unknown): boolean
	return type(value) == "string" and #(value :: string) > 0 and #(value :: string) <= MAX_ID_LENGTH
end

local PLAYER_ACTION_KEYS: { [string]: true } = { action = true, key = true, value = true }

function Schemas.PlayerAction(value: unknown): Result<Types.PlayerActionArgs>
	local t, err = Schemas.exactTable(value, PLAYER_ACTION_KEYS)
	if t == nil then
		return { ok = false, err = err or "invalid" }
	end

	if t.action ~= "SetSetting" then
		return { ok = false, err = "unknown action" }
	end

	local key = t.key
	if not SettingsConfig.isKey(key) then
		return { ok = false, err = "unknown setting key" }
	end
	local settingKey = key :: Types.SettingKey
	local definition = SettingsConfig.DEFINITIONS[settingKey]

	local raw = t.value
	local parsedValue: number | boolean
	if definition.kind == "number" then
		if not Schemas.isFiniteNumber(raw) then
			return { ok = false, err = "setting value must be a finite number" }
		end
		local number = raw :: number
		if number < definition.min or number > definition.max then
			return { ok = false, err = "setting value out of range" }
		end
		parsedValue = number
	else
		if type(raw) ~= "boolean" then
			return { ok = false, err = "setting value must be a boolean" }
		end
		parsedValue = raw :: boolean
	end

	local args: Types.PlayerActionArgs = { action = "SetSetting", key = settingKey, value = parsedValue }
	return { ok = true, value = args }
end

local CONTRACT_ACTION_KEYS: { [string]: true } = { action = true, contractId = true }

function Schemas.ContractAction(value: unknown): Result<Types.ContractActionArgs>
	local t, err = Schemas.exactTable(value, CONTRACT_ACTION_KEYS)
	if t == nil then
		return { ok = false, err = err or "invalid" }
	end
	if t.action == "Accept" then
		if not Schemas.isId(t.contractId) then
			return { ok = false, err = "invalid contract id" }
		end
		local args: Types.ContractActionArgs = { action = "Accept", contractId = t.contractId :: string }
		return { ok = true, value = args }
	elseif t.action == "Abandon" or t.action == "ReturnToBase" or t.action == "Tow" then
		if t.contractId ~= nil then
			return { ok = false, err = "unexpected contract id" }
		end
		local args: Types.ContractActionArgs = if t.action == "Abandon"
			then { action = "Abandon" }
			elseif t.action == "Tow" then { action = "Tow" }
			else { action = "ReturnToBase" }
		return { ok = true, value = args }
	end
	return { ok = false, err = "unknown action" }
end

local COMPANY_ACTION_KEYS: { [string]: true } = { action = true, id = true }
local COMPANY_ACTIONS: { [string]: Types.CompanyActionKind } = {
	BuyVehicle = "BuyVehicle",
	SelectVehicle = "SelectVehicle",
	BuyEquipment = "BuyEquipment",
	Hire = "Hire",
	Train = "Train",
	Fire = "Fire",
	UnlockDistrict = "UnlockDistrict",
	UpgradeBase = "UpgradeBase",
	WearLook = "WearLook",
	Rename = "Rename",
	Dispatch = "Dispatch",
	OpenGift = "OpenGift",
}

-- Only the shape is checked here; BusinessSystem decides whether the id names something the
-- player may buy, select or manage.
function Schemas.CompanyAction(value: unknown): Result<Types.CompanyActionArgs>
	local t, err = Schemas.exactTable(value, COMPANY_ACTION_KEYS)
	if t == nil then
		return { ok = false, err = err or "invalid" }
	end
	local action = if type(t.action) == "string" then COMPANY_ACTIONS[t.action :: string] else nil
	if action == nil then
		return { ok = false, err = "unknown action" }
	end
	if action == "Rename" then
		local name = if type(t.id) == "string" then CompanyName.clean(t.id :: string) else nil
		if name == nil then
			return { ok = false, err = "invalid name" }
		end
		return { ok = true, value = { action = action, id = name } }
	end
	if not Schemas.isId(t.id) then
		return { ok = false, err = "invalid id" }
	end
	local args: Types.CompanyActionArgs = { action = action, id = t.id :: string }
	return { ok = true, value = args }
end

local FURNITURE_ACTION_KEYS: { [string]: true } = { action = true, itemId = true, truckId = true, open = true }

function Schemas.FurnitureAction(value: unknown): Result<Types.FurnitureActionArgs>
	local t, err = Schemas.exactTable(value, FURNITURE_ACTION_KEYS)
	if t == nil then
		return { ok = false, err = err or "invalid" }
	end
	local action = t.action
	if action == "Door" then
		if t.itemId ~= nil or not Schemas.isId(t.truckId) or type(t.open) ~= "boolean" then
			return { ok = false, err = "Door needs only a truck id and open" }
		end
		local args: Types.FurnitureActionArgs =
			{ action = "Door", truckId = t.truckId :: string, open = t.open :: boolean }
		return { ok = true, value = args }
	elseif t.open ~= nil then
		return { ok = false, err = "open is for Door only" }
	elseif action == "PickUp" then
		if not Schemas.isId(t.itemId) or t.truckId ~= nil then
			return { ok = false, err = "PickUp needs only an item id" }
		end
		local args: Types.FurnitureActionArgs = { action = "PickUp", itemId = t.itemId :: string }
		return { ok = true, value = args }
	elseif action == "Drop" then
		if t.itemId ~= nil or t.truckId ~= nil then
			return { ok = false, err = "Drop takes no arguments" }
		end
		local args: Types.FurnitureActionArgs = { action = "Drop" }
		return { ok = true, value = args }
	elseif action == "Load" or action == "Unload" then
		if t.itemId ~= nil or not Schemas.isId(t.truckId) then
			return { ok = false, err = "Load/Unload need only a truck id" }
		end
		local truckId = t.truckId :: string
		local args: Types.FurnitureActionArgs = if action == "Load"
			then { action = "Load", truckId = truckId }
			else { action = "Unload", truckId = truckId }
		return { ok = true, value = args }
	end
	return { ok = false, err = "unknown action" }
end

function Schemas.isShopTab(id: string): boolean
	for _, category in Shop.CATEGORIES do
		if category.id == id then
			return true
		end
	end
	return false
end

local SHOP_REPORT_KEYS: { [string]: true } = { step = true, id = true }

function Schemas.ShopReport(value: unknown): Result<Types.ShopReportArgs>
	local t, err = Schemas.exactTable(value, SHOP_REPORT_KEYS)
	if t == nil then
		return { ok = false, err = err or "invalid" }
	end
	if not Schemas.isId(t.id) then
		return { ok = false, err = "invalid id" }
	end
	local id = t.id :: string
	local isTab = Schemas.isShopTab(id)
	-- Only ids of the catalog: what a client sends ends up as a name in the statistics.
	if t.step == "Open" and isTab then
		return { ok = true, value = { step = "Open", id = id } }
	elseif t.step == "Look" and (isTab or Looks.get(id) ~= nil) then
		return { ok = true, value = { step = "Look", id = id } }
	elseif t.step == "Press" and Shop.get(id) ~= nil then
		return { ok = true, value = { step = "Press", id = id } }
	end
	return { ok = false, err = "unknown step or id" }
end

local LOAD_REPORT_KEYS: { [string]: true } = { device = true }

function Schemas.LoadReport(value: unknown): Result<Types.LoadReportArgs>
	local t, err = Schemas.exactTable(value, LOAD_REPORT_KEYS)
	if t == nil then
		return { ok = false, err = err or "invalid" }
	end
	if type(t.device) ~= "string" or not LoadTime.DEVICES[t.device :: string] then
		return { ok = false, err = "unknown device" }
	end
	return { ok = true, value = { device = t.device :: string } }
end

return Schemas
