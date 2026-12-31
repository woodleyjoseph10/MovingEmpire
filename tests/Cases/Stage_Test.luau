--!strict
-- The stage of the big moments (client UI/Stage, UI/Reveal): it holds the light and the screens only while it is on, and
-- a truck keeps everything that rides on it.

local Lighting = game:GetService("Lighting")
local StarterPlayer = game:GetService("StarterPlayer")

local Reveal = require(StarterPlayer.StarterPlayerScripts.Client.UI.Reveal)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Stage = require(StarterPlayer.StarterPlayerScripts.Client.UI.Stage)

local LOGO = Vector3.new(0, 2, -3)

local function win(prize: boolean): Reveal.Win
	local truck = Instance.new("Model")
	local body = Instance.new("Part")
	body.Name, body.Size, body.Anchored = "Body", Vector3.new(8.6, 9.5, 18), true
	body.CFrame = CFrame.new(5, 6, 7) * CFrame.Angles(0, math.pi, 0)
	body:SetAttribute("Vehicle", "StarterTruck")
	local logo = Instance.new("Part")
	logo.Name, logo.Anchored, logo.CFrame = "LogoPanel", true, body.CFrame * CFrame.new(LOGO)
	logo.Parent = body
	body.Parent = truck
	return {
		tag = "LEVEL UP!",
		title = "LEVEL 3!",
		sub = "Local Movers",
		color = Color3.new(0, 1, 0),
		power = 2,
		from = 0,
		to = 100,
		before = "",
		after = " XP",
		icon = "trophy",
		level = if prize then nil else 3,
		truck = truck,
		prize = prize,
		cards = { { kind = "NEW JOB", name = "Piano Rescue", icon = "clipboard" } },
	}
end

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	for _, prize in { false, true } do
		t.test(if prize then "a truck that turns" else "a door that opens", function()
			local screens = Instance.new("Folder")
			local hud = Instance.new("ScreenGui")
			hud.Parent = screens
			local bright = Lighting.Brightness
			local scene = Reveal.win(screens, win(prize))
			expect.truthy(hud.Enabled) -- nothing changes before the screen is dark
			for _, at in { 0.5, 1.2, scene.peak - 0.01, scene.peak, scene.peak + 0.3, scene.ready, scene.ends } do
				scene.draw(at)
			end
			local folder = workspace:FindFirstChild("RevealStage")
			local logo = folder and folder:FindFirstChild("LogoPanel", true)
			local body = logo and logo.Parent
			expect.falsy(hud.Enabled)
			expect.truthy(Lighting:GetAttribute("Stage"))
			assert(body and body:IsA("BasePart") and logo and logo:IsA("BasePart"), "no truck")
			local off = body.CFrame:PointToObjectSpace(logo.Position) - LOGO
			expect.truthy(off.Magnitude < 0.01) -- rides on the truck
			Stage.close()
			expect.falsy(workspace:FindFirstChild("RevealStage"))
			expect.truthy(hud.Enabled)
			expect.falsy(Lighting:GetAttribute("Stage"))
			expect.equal(Lighting.Brightness, bright)
			screens:Destroy()
		end)
	end
end
