--!strict
-- Handles the PlayerAction remote's SetSetting action. Arguments arrive already validated by
-- Shared.Net.Schemas (key whitelisted, value type and range checked).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Net)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local Schemas = require(ReplicatedStorage.Shared.Net.Schemas)
local ServerNet = require(ServerScriptService.Server.Net.ServerNet)
local Types = require(ReplicatedStorage.Shared.Types)

local SettingsSystem = {}

local function onPlayerAction(player: Player, args: Types.PlayerActionArgs)
	if args.action == "SetSetting" then
		PlayerDataSystem.update(player, "settings", function(data)
			local settings = data.settings :: { [string]: number | boolean }
			settings[args.key] = args.value
		end)
	end
end

function SettingsSystem.init()
	ServerNet.onEvent(Net.Names.PlayerAction, Schemas.PlayerAction, onPlayerAction)
end

return SettingsSystem
