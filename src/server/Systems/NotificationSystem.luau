--!strict
-- Server -> client toast messages. Other systems call notify(); this system also tells
-- players when saving is failing so they are not surprised by lost progress.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local ServerNet = require(ServerScriptService.Server.Net.ServerNet)
local Types = require(ReplicatedStorage.Shared.Types)

local MAX_TEXT_LENGTH = 200

local NotificationSystem = {}

function NotificationSystem.notify(player: Player, kind: Types.NotifyKind, text: string)
	ServerNet.sendNotify(player, { kind = kind, text = string.sub(text, 1, MAX_TEXT_LENGTH) })
end

function NotificationSystem.notifyAllReady(kind: Types.NotifyKind, text: string)
	for _, player in Players:GetPlayers() do
		if PlayerDataSystem.isReady(player) then
			NotificationSystem.notify(player, kind, text)
		end
	end
end

function NotificationSystem.init()
	PlayerDataSystem.SaveHealthChanged:Connect(function(isCritical: boolean)
		if isCritical then
			NotificationSystem.notifyAllReady(
				"Error",
				"Saving is having trouble. We'll keep retrying, so stay in the game."
			)
		else
			NotificationSystem.notifyAllReady("Success", "Saving is working again.")
		end
	end)
end

return NotificationSystem
