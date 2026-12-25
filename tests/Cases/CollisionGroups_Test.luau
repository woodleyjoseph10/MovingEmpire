--!strict
-- Trucks drive through the raised kerbs and the crew; players stand on the kerbs.
local PhysicsService = game:GetService("PhysicsService")
local ServerScriptService = game:GetService("ServerScriptService")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local Groups = require(ServerScriptService.Server.World.CollisionGroups)

	t.test("a truck passes kerbs and crew but not the world, and a player stands on a kerb", function()
		expect.falsy(PhysicsService:CollisionGroupsAreCollidable(Groups.TRUCK, Groups.SIDEWALK))
		expect.falsy(PhysicsService:CollisionGroupsAreCollidable(Groups.TRUCK, Groups.NPC))
		expect.truthy(PhysicsService:CollisionGroupsAreCollidable(Groups.TRUCK, "Default"))
		expect.truthy(PhysicsService:CollisionGroupsAreCollidable("Default", Groups.SIDEWALK))
	end)
end
