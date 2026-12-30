--!strict
-- Runs the trips of hired drivers (rules: Shared.Logic.Dispatch): sends them, pays them out when they are back and
-- sends them again. A trip is saved in the profile, so one that ends while the player is away is paid when they
-- return; only the trip that was running then, so nobody gets rich by staying away.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BusinessSystem = require(script.Parent.BusinessSystem)
local CompanySystem = require(script.Parent.CompanySystem)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Dispatch = require(ReplicatedStorage.Shared.Logic.Dispatch)
local EconomySystem = require(script.Parent.EconomySystem)
local NotificationSystem = require(script.Parent.NotificationSystem)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local Progression = require(ReplicatedStorage.Shared.Logic.Progression)
local Schema = require(ServerScriptService.Server.Data.Schema)

local DispatchSystem = {}

local function factsOf(player: Player, data: Schema.ProfileData): Dispatch.Facts
	return {
		level = Progression.levelFor(data.company.totalXp),
		districts = BusinessSystem.getOpenDistricts(player),
		employees = data.employees,
		owned = data.fleet.owned,
		selected = data.fleet.selected,
		extraStack = BusinessSystem.getBonuses(player).extraStack,
		trips = data.dispatches,
	}
end

local function send(player: Player, employeeId: string, templateId: string): string?
	local data = PlayerDataSystem.getData(player)
	if data == nil then
		return "Your company is not ready yet."
	end
	local plan = Dispatch.plan(factsOf(player, data), employeeId, templateId, os.time())
	if not plan.ok then
		return plan.err
	end
	PlayerDataSystem.update(player, "dispatches", function(profile)
		table.insert(profile.dispatches, plan.value)
	end)
	return nil
end

-- `id` is "<employee>|<job template>", or the employee alone to change whether they go again.
local function onRequest(player: Player, id: string): string?
	local employeeId, templateId = string.match(id, "^([^|]+)|([^|]+)$")
	if employeeId and templateId then
		return send(player, employeeId, templateId)
	end
	local data = PlayerDataSystem.getData(player)
	local trip = data and Dispatch.tripOf(data.dispatches, id)
	if trip == nil then
		return "That driver is not out on a job."
	end
	PlayerDataSystem.update(player, "dispatches", function()
		trip.again = not trip.again
	end)
	return nil
end

-- Pays the trips that are over; drivers set to go again leave at once.
local function finish(player: Player)
	local data = PlayerDataSystem.getData(player)
	if data == nil then
		return
	end
	local now = os.time()
	for _, trip in table.clone(data.dispatches) do
		if trip.endsAt > now then
			continue
		end
		-- Off the list before any money moves: no trip pays twice.
		PlayerDataSystem.update(player, "dispatches", function(profile)
			table.remove(profile.dispatches, table.find(profile.dispatches, trip))
		end)
		local paid = EconomySystem.grant(player, trip.pay, `driver:{trip.templateId}`)
		if not paid.ok then
			warn(`[DispatchSystem] payout failed for {player.UserId}: {paid.err}`)
			continue
		end
		CompanySystem.recordEarnings(player, trip.pay)
		CompanySystem.addXp(player, trip.xp)
		local name = "Your driver"
		for _, employee in data.employees do
			if employee.id == trip.employeeId then
				name = employee.name
			end
		end
		local template = Contracts.get(trip.templateId)
		NotificationSystem.notify(
			player,
			"Success",
			`{name} finished a {if template then template.title else "job"}: +${trip.pay} and +{trip.xp} XP.`
		)
		if trip.again then
			send(player, trip.employeeId, trip.templateId)
		end
	end
end

function DispatchSystem.init()
	BusinessSystem.setDispatcher(onRequest)
end

function DispatchSystem.start()
	while true do
		task.wait(1)
		for _, player in Players:GetPlayers() do
			finish(player)
		end
	end
end

return DispatchSystem
