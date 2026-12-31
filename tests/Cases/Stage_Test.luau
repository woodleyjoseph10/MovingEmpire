--!strict
-- The stage of the big moments (client UI/Stage, UI/Reveal): it holds the light and the screens only while it is on, and
-- a truck keeps everything that rides on it.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local DailyGift = require(ReplicatedStorage.Shared.Logic.DailyGift)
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
	t.test("dice wait for a press and the server, then lie with their number on top", function()
		for number = 1, 6 do
			local screens = Instance.new("Folder")
			local answer: DailyGift.Roll? = nil
			local asked = 0
			local news = win(false)
			news.dice = {
				roll = function()
					asked += 1
				end,
				result = function()
					return answer
				end,
				dot = 40,
				note = "",
			}
			local scene = Reveal.win(screens, news)
			scene.draw(0.5)
			assert(scene.begin, "waits for a press")
			scene.begin() -- still dark: not a throw
			expect.equal(asked, 0)
			scene.draw(3)
			scene.begin()
			scene.begin()
			expect.equal(asked, 1)
			scene.draw(3.1)
			expect.truthy(scene.begin ~= nil and scene.peak > 1000) -- no answer yet
			answer = { dice = { number, 7 - number }, dots = 7, money = 280 }
			scene.draw(3.2)
			expect.truthy(scene.begin ~= nil) -- they still shake
			scene.draw(3.5)
			expect.equal(scene.begin, nil)
			expect.truthy(scene.peak < 10)
			for at = 3.6, scene.ready, 0.1 do
				scene.draw(at)
			end
			local tops: { number } = {}
			local heights: { number } = {}
			for _, item in (workspace:FindFirstChild("RevealStage") :: Instance):GetChildren() do
				if item.Name ~= "Die" or not item:IsA("BasePart") then
					continue
				end
				for _, gui in item:GetChildren() do
					local side = gui :: SurfaceGui
					if item.CFrame:VectorToWorldSpace(Vector3.FromNormalId(side.Face)).Y > 0.99 then
						table.insert(tops, #side:GetChildren())
						table.insert(heights, item.Position.Y)
					end
				end
			end
			table.sort(tops)
			expect.equal(#tops, 2)
			expect.equal(tops[1], math.min(number, 7 - number))
			expect.equal(tops[2], math.max(number, 7 - number))
			expect.truthy(math.abs(heights[1] - heights[2]) < 0.01) -- both on the floor
			Stage.close()
			screens:Destroy()
		end
	end)

	t.test("dice without an answer close by themselves", function()
		local screens = Instance.new("Folder")
		local news = win(false)
		news.dice = {
			roll = function() end,
			result = function()
				return nil
			end,
			dot = 40,
			note = "",
		}
		local scene = Reveal.win(screens, news)
		for at = 0.5, 25, 0.5 do
			scene.draw(at)
		end
		expect.truthy(scene.ends < 25)
		Stage.close()
		screens:Destroy()
	end)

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
