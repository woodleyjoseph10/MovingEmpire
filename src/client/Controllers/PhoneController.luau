--!strict
-- Phones and tablets: leaves out what costs the most and shows the least, so Roblox's automatic quality has room to
-- draw the game sharp. Full-screen effects (glow, sun rays) and moving clouds go (the sky is painted), little things
-- cast no shadow, and a device that still struggles gives up shadows for good. Nothing here changes how the game plays.

local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LifeController = require(script.Parent.LifeController)

-- Longest side, in studs, of what casts no shadow.
local LITTLE = 5
-- The first seconds of a visit are slow on any phone.
local SETTLE = 30

local PhoneController = {}

function PhoneController.isLittle(size: Vector3): boolean
	return math.max(size.X, size.Y, size.Z) < LITTLE
end

local function plain(thing: Instance)
	if thing:IsA("BloomEffect") or thing:IsA("SunRaysEffect") or thing:IsA("Clouds") then
		thing.Enabled = false
	elseif thing:IsA("BasePart") and thing.CastShadow and PhoneController.isLittle(thing.Size) then
		thing.CastShadow = false
	end
end

function PhoneController.start()
	if not UserInputService.TouchEnabled then
		return
	end
	for _, root in { Lighting :: Instance, Workspace.Terrain, Workspace:WaitForChild("City", 60) } do
		root.DescendantAdded:Connect(plain)
		for index, thing in root:GetDescendants() do
			plain(thing)
			if index % 2000 == 0 then
				task.wait()
			end
		end
	end
	task.wait(SETTLE)
	while not LifeController.isStruggling() do
		task.wait(5)
	end
	Lighting.GlobalShadows = false
end

return PhoneController
