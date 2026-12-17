--!strict
-- Argument parsers for client -> server remotes. Each parser takes the raw value the client
-- sent (unknown: anything an exploiter can serialize) and returns a typed Result. The server
-- runs these before any handler sees the data. They live in shared so the client can
-- pre-check its own requests, but only the server's result counts.

local SettingsConfig = require(script.Parent.Parent.Config.Settings)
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

return Schemas
