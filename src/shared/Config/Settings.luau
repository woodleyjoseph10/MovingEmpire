--!strict
-- Player-adjustable settings: the single definition the server validates against and the
-- client UI reads. Adding a setting = one entry in SettingKey, Settings, DEFINITIONS.

export type SettingKey = "musicVolume" | "sfxVolume" | "showHints"

export type Settings = {
	musicVolume: number,
	sfxVolume: number,
	showHints: boolean,
}

export type SettingDefinition =
	{
		kind: "number",
		default: number,
		min: number,
		max: number,
	}
	| {
		kind: "boolean",
		default: boolean,
	}

local DEFINITIONS: { [SettingKey]: SettingDefinition } = {
	musicVolume = { kind = "number", default = 0.5, min = 0, max = 1 },
	sfxVolume = { kind = "number", default = 0.8, min = 0, max = 1 },
	showHints = { kind = "boolean", default = true },
}

local SettingsConfig = {
	DEFINITIONS = DEFINITIONS,
}

function SettingsConfig.defaults(): Settings
	return {
		musicVolume = 0.5,
		sfxVolume = 0.8,
		showHints = true,
	}
end

function SettingsConfig.isKey(value: unknown): boolean
	return type(value) == "string" and DEFINITIONS[value :: SettingKey] ~= nil
end

return SettingsConfig
