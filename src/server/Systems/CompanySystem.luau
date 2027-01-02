--!strict
-- Company progression: lifetime XP, the level derived from it, and job statistics; and the company's name.
-- The only writer of the company part of the profile. There is no client remote that awards
-- XP; it is granted by server systems (ContractSystem on a paid, completed contract).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local CompanyName = require(ReplicatedStorage.Shared.Logic.CompanyName)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local Progression = require(ReplicatedStorage.Shared.Logic.Progression)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local MAX_XP_GRANT = 100000
-- Roblox asks for this between two texts of one player.
local RENAME_SECONDS = 60

local CompanySystem = {
	-- Fires once per award that crosses one or more level thresholds: (player, oldLevel, newLevel).
	LevelUp = Signal.new() :: Signal.Signal<Player, number, number>,
	-- The name others may see is another one: (player).
	NameChanged = Signal.new() :: Signal.Signal<Player>,
}

-- Names Roblox has allowed in this session. What it allows changes, so a saved name is checked again on every join.
local allowed: { [Player]: string } = {}
-- By user id, so that leaving and coming back does not shorten the wait.
local renamedAt: { [number]: number } = {}

-- True when Roblox lets everybody read this text by this player, nil when it could not be asked.
local function isAllowed(player: Player, text: string): boolean?
	local ok, answer = pcall(function(): string
		return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		warn(`[CompanySystem] name check failed: {answer}`)
		return nil
	end
	return answer == text
end

-- The company's name as everybody may see it.
function CompanySystem.getName(player: Player): string
	return allowed[player] or CompanyName.default(player.DisplayName)
end

-- Gives the company another name (cleaned by CompanyName), "" for the default one. Returns why it did not. Yields.
function CompanySystem.rename(player: Player, name: string): string?
	if name ~= "" then
		local wait = math.ceil((renamedAt[player.UserId] or -math.huge) + RENAME_SECONDS - os.clock())
		if wait > 0 then
			return `You can try another name in {wait} seconds.`
		end
		renamedAt[player.UserId] = os.clock()
		task.delay(RENAME_SECONDS, function()
			renamedAt[player.UserId] = nil
		end)
		local answer = isAllowed(player, name)
		if answer == nil then
			return "Roblox could not check the name. Try again in a minute."
		elseif not answer then
			return "Roblox does not allow that name. Try another one in a minute."
		end
	end
	local saved = PlayerDataSystem.update(player, "company", function(data)
		data.company.name = name
	end)
	if not saved then
		return "Your company is not ready yet."
	end
	allowed[player] = if name ~= "" then name else nil
	CompanySystem.NameChanged:Fire(player)
	return nil
end

-- Adds company XP and re-derives the level. Returns false (and changes nothing) if the
-- player's data is not ready or the amount is not a whole number in [1, MAX_XP_GRANT].
function CompanySystem.addXp(player: Player, amount: number): boolean
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount % 1 ~= 0 or amount > MAX_XP_GRANT then
		return false
	end
	local oldLevel, newLevel = 1, 1
	local ok = PlayerDataSystem.update(player, "company", function(data)
		local totalXp, before, after = Progression.award(data.company.totalXp, amount)
		data.company.totalXp = totalXp
		data.company.level = after
		oldLevel, newLevel = before, after
	end)
	if ok and newLevel > oldLevel then
		CompanySystem.LevelUp:Fire(player, oldLevel, newLevel)
	end
	return ok
end

-- Records a completed contract in the player's statistics. `rushLeft`: seconds left in a rush order made in time.
function CompanySystem.recordContractCompleted(
	player: Player,
	earnings: number,
	templateId: string,
	special: boolean,
	rushLeft: number?
): boolean
	return PlayerDataSystem.update(player, "stats", function(data)
		data.stats.contractsCompleted += 1
		data.stats.lifetimeEarnings += math.max(0, math.floor(earnings))
		data.stats.specialOrders += if special then 1 else 0
		local byTemplate = data.stats.contractsByTemplate
		byTemplate[templateId] = (byTemplate[templateId] or 0) + 1
		if rushLeft then
			data.stats.bestRush[templateId] = math.max(rushLeft, data.stats.bestRush[templateId] or 0)
		end
	end)
end

-- Money the company earned without the player (its drivers): counts as earnings, not as a job of theirs.
function CompanySystem.recordEarnings(player: Player, earnings: number): boolean
	return PlayerDataSystem.update(player, "stats", function(data)
		data.stats.lifetimeEarnings += earnings
	end)
end

function CompanySystem.init()
	PlayerDataSystem.PlayerReady:Connect(function(player: Player)
		local data = PlayerDataSystem.getData(player)
		local name = if data then data.company.name else ""
		allowed[player] = nil
		if name ~= "" and isAllowed(player, name) and player.Parent == Players then
			-- Unless they chose another one meanwhile.
			local now = PlayerDataSystem.getData(player)
			if now and now.company.name == name then
				allowed[player] = name
				CompanySystem.NameChanged:Fire(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		allowed[player] = nil
	end)
end

return CompanySystem
