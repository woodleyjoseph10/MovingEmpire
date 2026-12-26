--!strict
-- Background music: the tracks of Sounds.Music one after the other, for the local player only, at the music volume
-- of the settings. "Off" pauses it; the same track goes on when it is turned up again.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)

-- Seconds to wait for a track before it is skipped.
local LOAD_TIME = 20

local MusicController = {}

function MusicController.start()
	local audio = Instance.new("AudioPlayer")
	audio.Name = "MovingEmpireMusic"
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = audio
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = output
	wire.Parent = audio
	audio.Parent = SoundService

	local tracks = Sounds.Music
	local index = math.random(#tracks)

	local function apply(state: Types.PlayerStateView?)
		-- Silent until the player's own setting is known.
		local volume = if state then state.settings.musicVolume else 0
		audio.Volume = tracks[index].volume * volume
		if volume > 0 and not audio.IsPlaying then
			audio:Play()
		elseif volume == 0 and audio.IsPlaying then
			audio:Stop()
		end
	end

	StateController.Changed:Connect(function(state, sections)
		if table.find(sections, "settings" :: Types.StateSection) then
			apply(state)
		end
	end)
	local ended = false
	-- Fires at the end of a track, not on Stop.
	audio.Ended:Connect(function()
		ended = true
	end)

	while true do
		ended = false
		audio.Asset = tracks[index].asset
		audio.TimePosition = 0
		apply(StateController.get())
		local waited = 0
		while not ended and (audio.IsReady or waited < LOAD_TIME) do
			waited += task.wait(1)
		end
		audio:Stop()
		index = index % #tracks + 1
	end
end

return MusicController
