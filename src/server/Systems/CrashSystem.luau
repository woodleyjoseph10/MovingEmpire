--!strict
-- Counts the hard crashes of a truck on a fragile order (Shared.Logic.SpecialOrder), with something in the truck. The
-- driver's own device moves the truck, so a cheater could hide one: that wins a tip and nothing else.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CargoSystem = require(script.Parent.CargoSystem)
local ContractSystem = require(script.Parent.ContractSystem)
local SpecialOrder = require(ReplicatedStorage.Shared.Logic.SpecialOrder)
local SpecialOrders = require(ReplicatedStorage.Shared.Config.SpecialOrders)

type Watch = { track: SpecialOrder.Track, quietUntil: number }

-- By contract id.
local watches: { [string]: Watch } = {}

local CrashSystem = {}

local function check(contract: ContractSystem.Contract, now: number)
	local truck = contract.truck
	local watch = watches[contract.id]
	if watch == nil then
		watch = { track = {}, quietUntil = 0 }
		watches[contract.id] = watch
	end
	-- Without a driver, or held after a tow or a reset, it stands because somebody put it there.
	if
		truck.driver == nil
		or now < truck.heldUntil
		or now < watch.quietUntil
		or CargoSystem.countLoaded(truck) == 0
	then
		table.clear(watch.track)
		return
	end
	local velocity = truck.chassis.AssemblyLinearVelocity
	if SpecialOrder.isCrash(watch.track, now, Vector2.new(velocity.X, velocity.Z).Magnitude) then
		watch.quietUntil = now + SpecialOrders.CRASH_PAUSE
		ContractSystem.addHit(contract)
	end
end

function CrashSystem.init()
	ContractSystem.Ended:Connect(function(contract: ContractSystem.Contract)
		watches[contract.id] = nil
	end)
end

function CrashSystem.start()
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, contract in ContractSystem.listActive() do
			local special = contract.special
			if special and special.kind == "Fragile" and not special.missed and not contract.paid then
				check(contract, now)
			end
		end
	end)
end

return CrashSystem
