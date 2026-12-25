--!strict
-- Who passes through whom. Registered here only, so a new group is never forgotten in the rules below.

local PhysicsService = game:GetService("PhysicsService")

local CollisionGroups = {
	-- Crew, customers and pedestrians: a Humanoid turns CanCollide back on for its body parts.
	NPC = "JobNpcs",
	TRUCK = "Trucks",
	-- Raised sidewalks (tools/city/BuildSidewalks.luau).
	SIDEWALK = "Sidewalks",
}

for _, name in { CollisionGroups.NPC, CollisionGroups.TRUCK, CollisionGroups.SIDEWALK } do
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end
for _, group in PhysicsService:GetRegisteredCollisionGroups() do
	PhysicsService:CollisionGroupSetCollidable(CollisionGroups.NPC, group.name, false)
end
-- A truck slides on a flat base that stops dead at any step, so it drives through the kerb.
PhysicsService:CollisionGroupSetCollidable(CollisionGroups.TRUCK, CollisionGroups.SIDEWALK, false)

return CollisionGroups
