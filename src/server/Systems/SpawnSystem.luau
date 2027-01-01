--!strict
-- Characters only spawn once the player's profile is loaded (Players.CharacterAutoLoads is
-- false in default.project.json), so a player whose data failed to load never enters play.
-- This system spawns ready players on their own lot and respawns them there after death. Until the first job is done
-- that is beside the back of their truck, so that the boxes of that job stand in plain view.

local Players = game:GetService("Players")

local LotSystem = require(script.Parent.LotSystem)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)

-- From the first bay, where a new company's truck stands: PropertySystem.atBase puts the boxes behind it, to the left
-- of this view.
local BESIDE_BOXES = CFrame.new(13, 0, 10) * CFrame.Angles(0, math.pi / 2, 0)

local SpawnSystem = {}

-- A spawn point for one use, or nil for a company that has done a job or shares its lot.
local function firstStart(player: Player, home: SpawnLocation): SpawnLocation?
	local lot, data = LotSystem.getOwn(player), PlayerDataSystem.getData(player)
	if lot == nil or data == nil or data.stats.contractsCompleted > 0 then
		return nil
	end
	local start = home:Clone()
	start.Name = "FirstStart"
	start.CFrame = lot.bays[1].CFrame * BESIDE_BOXES
	start.Parent = lot.folder
	return start
end

local function spawnCharacter(player: Player)
	if player.Parent ~= Players or not PlayerDataSystem.isReady(player) then
		return
	end
	local lot = LotSystem.get(player)
	local home = lot and lot.returnPoint
	local start: SpawnLocation? = nil
	if home and home:IsA("SpawnLocation") then
		start = firstStart(player, home)
		player.RespawnLocation = start or home
	end
	local ok, err = pcall(function()
		player:LoadCharacterAsync()
	end)
	if not ok then
		warn(`[SpawnSystem] could not spawn {player.UserId}: {err}`)
	end
	if start then
		start:Destroy()
	end
end

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid == nil or not humanoid:IsA("Humanoid") then
		return
	end
	humanoid.Died:Once(function()
		task.delay(Players.RespawnTime, function()
			-- Only respawn if this is still the player's current character.
			if player.Character == character then
				spawnCharacter(player)
			end
		end)
	end)
end

function SpawnSystem.init()
	if Players.CharacterAutoLoads then
		warn("[SpawnSystem] Players.CharacterAutoLoads should be false (set in default.project.json)")
		Players.CharacterAutoLoads = false
	end
	-- PlayerReady can fire more than once per player (Studio debugReload), so hook
	-- CharacterAdded only once. Player connections die with the Player instance.
	local hooked: { [Player]: true } = {}
	PlayerDataSystem.PlayerReady:Connect(function(player: Player)
		if not hooked[player] then
			hooked[player] = true
			player.CharacterAdded:Connect(function(character)
				onCharacterAdded(player, character)
			end)
		end
		if player.Character == nil then
			spawnCharacter(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		hooked[player] = nil
	end)
end

return SpawnSystem
