--!strict
-- Local (non-positional) sound playback with the Audio API: AudioPlayer -> Wire ->
-- AudioDeviceOutput. Only the local player hears these; they are feedback for their actions.

local SoundService = game:GetService("SoundService")

export type Player = {
	audio: AudioPlayer,
	baseVolume: number,
}

local Sfx = {}

local output: AudioDeviceOutput? = nil
local folder: Folder? = nil
local masterVolume = 0.8

local function getOutput(): (AudioDeviceOutput, Folder)
	local existingOutput, existingFolder = output, folder
	if existingOutput and existingFolder then
		return existingOutput, existingFolder
	end
	local newFolder = Instance.new("Folder")
	newFolder.Name = "MovingEmpireSfx"
	local newOutput = Instance.new("AudioDeviceOutput")
	newOutput.Parent = newFolder
	newFolder.Parent = SoundService
	output = newOutput
	folder = newFolder
	return newOutput, newFolder
end

local players: { Player } = {}

-- Creates a player for one asset. `baseVolume` is scaled by the sfx volume setting.
function Sfx.create(name: string, asset: string, baseVolume: number, looping: boolean?): Player
	local deviceOutput, parent = getOutput()
	local audio = Instance.new("AudioPlayer")
	audio.Name = name
	audio.Asset = asset
	audio.Looping = looping == true
	audio.Volume = baseVolume * masterVolume
	audio.Parent = parent

	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = deviceOutput
	wire.Parent = audio

	local entry: Player = { audio = audio, baseVolume = baseVolume }
	table.insert(players, entry)
	return entry
end

-- Plays from the start (restarting if it is already playing).
function Sfx.play(entry: Player)
	entry.audio.TimePosition = 0
	entry.audio:Play()
end

function Sfx.stop(entry: Player)
	entry.audio:Stop()
end

-- Scales one player's volume (0..1 of its base volume) without losing the volume setting.
function Sfx.setLevel(entry: Player, level: number)
	entry.audio.Volume = entry.baseVolume * math.clamp(level, 0, 1) * masterVolume
end

function Sfx.setMasterVolume(volume: number)
	masterVolume = math.clamp(volume, 0, 1)
	for _, entry in players do
		entry.audio.Volume = entry.baseVolume * masterVolume
	end
end

return Sfx
