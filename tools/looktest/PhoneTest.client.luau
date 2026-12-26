--!strict
-- Frame-rate test for a real phone: a fixed camera tour (64 s in the look-test corner, about 3.5 minutes in the M8 city), then
-- the numbers on screen. In the city PhoneLots.server.luau fills the company lots first. Goes in StarterPlayer.StarterPlayerScripts of the private phone-test place only.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")

local CITY = Workspace:FindFirstChild("LookTest") == nil and Workspace:WaitForChild("District", 30) ~= nil
-- Per stop; frames in the settle time do not count. The city streams, so each stop has to load first.
local SECONDS, SETTLE = if CITY then 12 else 8, if CITY then 6 else 1.5
local STUTTER = 0.05 -- a frame this long (seconds) is listed on its own
local TARGET = 30 -- low-end phone target in docs/VISUAL_ROADMAP.md

type Stop = { name: string, from: Vector3, to: Vector3, look: Vector3 }
-- The two sky views draw almost nothing: a stutter there is not the street. The last one also removes the people.
local SKY_FROM, SKY_LOOK = Vector3.new(-28, 60, -28), Vector3.new(100, 900, -28)
local NO_PEOPLE = "No people"
local STOPS: { Stop } = {
	{
		name = "Widest view",
		from = Vector3.new(-150, 70, 10),
		to = Vector3.new(-120, 60, 10),
		look = Vector3.new(80, 0, -10),
	},
	{ name = "Corner", from = Vector3.new(-20, 20, 14), to = Vector3.new(8, 14, 12), look = Vector3.new(90, 15, -34) },
	{ name = "Shops", from = Vector3.new(6, 24, -18), to = Vector3.new(40, 14, -10), look = Vector3.new(95, 12, 38) },
	{
		name = "Side street",
		from = Vector3.new(-14, 20, -128),
		to = Vector3.new(-10, 12, -100),
		look = Vector3.new(40, 14, -96),
	},
	{ name = "Houses", from = Vector3.new(-90, 26, 10), to = Vector3.new(-70, 16, 4), look = Vector3.new(-88, 8, -60) },
	{
		name = "Inside",
		from = Vector3.new(-111, 8, -72),
		to = Vector3.new(-112, 7, -68),
		look = Vector3.new(-131, 4.5, -58),
	},
	{ name = "Sky", from = SKY_FROM, to = SKY_FROM, look = SKY_LOOK },
	{ name = NO_PEOPLE, from = SKY_FROM, to = SKY_FROM, look = SKY_LOOK },
}

if CITY then
	-- Same spots and directions as the Studio measurements in docs/M8_CITY_PLAN.md.
	local function stop(name: string, x: number, z: number, dx: number, dz: number): Stop
		local from, along = Vector3.new(x, 12, z), Vector3.new(dx, 0, dz).Unit
		return { name = name, from = from, to = from + along * 15, look = from + along * 300 }
	end
	STOPS = {
		stop("Depot", 0, -40, 0.3, 1),
		stop("Downtown", 250, 500, 0.5, -0.87),
		stop("Broadway", 250, 500, 0, 1),
		stop("Grand Ave", 222, 110, 0.2, -1),
		stop("City Square", 290, 180, -0.1, 1),
		stop("Market Row", 320, -250, 1, 0.7),
		stop("Harbor", 675, 200, -1, -0.6),
		stop("Industrial", -140, 135, -1, 0.6),
		stop("Homes", -20, -270, 0.2, -1),
		stop("Estates", -280, -300, -1, 0.1),
		stop("West edge", -760, 60, 1, 0.1),
		-- The company lots, all six fully built.
		stop("Lots street", -475, -22, 1, 0.12),
		stop("Lots back", 215, 112, -1, -0.18),
		{
			name = "Own yard",
			from = Vector3.new(-372, 9, 16),
			to = Vector3.new(-380, 7, 24),
			look = Vector3.new(-396, 4, 56),
		},
		{
			name = "In office",
			from = Vector3.new(-414, 6, 24),
			to = Vector3.new(-416, 6, 25),
			look = Vector3.new(-430, 4, 42),
		},
	}
end

-- The city loads around the character, so it goes along.
local function bringCharacter(position: Vector3)
	local player = Players.LocalPlayer
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	root.Anchored = true
	character:PivotTo(CFrame.new(position.X, 3.3, position.Z))
end

local gui = Instance.new("ScreenGui")
gui.Name = "PhoneTest"
gui.ResetOnSpawn = false
gui.DisplayOrder = 100 -- over the game's own panels
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(0.5, 0)
label.Position = UDim2.new(0.5, 0, 0, 8)
label.AutomaticSize = Enum.AutomaticSize.XY
label.BackgroundColor3 = Color3.fromRGB(18, 28, 52)
label.TextColor3 = Color3.new(1, 1, 1)
label.Font = Enum.Font.RobotoMono
label.TextSize = 14
label.TextXAlignment = Enum.TextXAlignment.Left
label.Text = "Loading..."
label.Parent = gui

-- Average fps, and the fps of the slowest 1% of frames (what a stutter feels like).
local function summary(frames: { number }): (number, number)
	local total = 0
	for _, dt in frames do
		total += dt
	end
	table.sort(frames, function(a: number, b: number): boolean
		return a > b
	end)
	local worst, count = 0, math.max(1, math.floor(#frames / 100))
	for i = 1, count do
		worst += frames[i]
	end
	return #frames / total, count / worst
end

local function tour(): string
	local camera = Workspace.CurrentCamera
	local size = camera.ViewportSize
	local lines = {
		`{math.round(size.X)}x{math.round(size.Y)}`,
		"view          avg  low  triangles  draws  stutters (ms@second)",
	}
	local slowest = math.huge
	for i, stop in STOPS do
		label.Text = `Testing {i}/{#STOPS}: {stop.name}`
		if stop.name == NO_PEOPLE then
			Workspace:WaitForChild("LookTest"):WaitForChild("People"):Destroy()
		end
		if CITY then
			bringCharacter(stop.from)
		end
		local frames: { number } = {}
		local stutters: { string } = {}
		local elapsed, triangles, draws = 0, 0, 0
		while elapsed < SECONDS do
			camera.CameraType = Enum.CameraType.Scriptable -- every frame: spawning resets it
			camera.CFrame = CFrame.lookAt(stop.from:Lerp(stop.to, elapsed / SECONDS), stop.look)
			local dt = RunService.PreRender:Wait()
			elapsed += dt
			if elapsed > SETTLE then
				table.insert(frames, dt)
				if dt > STUTTER then
					table.insert(stutters, string.format("%.0f@%.1f", dt * 1000, elapsed))
				end
				triangles = math.max(triangles, Stats.SceneTriangleCount)
				draws = math.max(draws, Stats.SceneDrawcallCount)
			end
		end
		local average, low = summary(frames)
		slowest = math.min(slowest, average)
		local dusk = if game:GetService("Lighting"):GetAttribute("LampsOn") then " dusk" else ""
		-- A shower costs frames. Its times are SHOWER_EVERY and SHOWER in Config/CityLife.
		local rain = if CITY and Workspace:GetServerTimeNow() % 1100 > 950 then " rain" else ""
		table.insert(
			lines,
			string.format(
				"%-12s %4.0f %4.0f %9dk %6d  %s",
				stop.name,
				average,
				low,
				triangles // 1000,
				draws,
				table.concat(stutters, " ", 1, math.min(5, #stutters))
					.. (if #stutters > 5 then ` +{#stutters - 5}` else "")
					.. rain
					.. dusk
			)
		)
	end
	table.insert(lines, string.format("Memory %.0f MB", Stats:GetTotalMemoryUsageMb()))
	table.insert(lines, if slowest >= TARGET then `PASS: every view is {TARGET} fps or more` else `BELOW {TARGET} fps`)
	camera.CameraType = Enum.CameraType.Custom
	if CITY then
		table.insert(
			lines,
			`Saved company came back: {if Workspace:GetAttribute("SavedCompany") then "yes" else "no (first visit)"}`
		)
		bringCharacter(STOPS[1].from)
		local root = (Players.LocalPlayer.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
		root.Anchored = false
	end
	return table.concat(lines, "\n")
end

if not game:IsLoaded() then
	game.Loaded:Wait()
end
task.wait(5) -- textures and meshes finish arriving
if CITY then
	label.Text = "Building the company lots..."
	local deadline = os.clock() + 90
	while not Workspace:GetAttribute("PhoneLots") and os.clock() < deadline do
		task.wait(0.5)
	end
end
label.Text = tour() .. "\nPlease take a screenshot. You can walk around now."
