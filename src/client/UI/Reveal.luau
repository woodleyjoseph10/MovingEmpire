--!strict
-- The big moments, all out of the back of a moving truck: it backs in, something knocks, its roof lights climb the
-- ranks and the door flies up to show what the company won (a level, a truck, a district). And the pay slip of a
-- finished job, on its clipboard. A scene is drawn from the time since it began and nothing else, so it can be skipped,
-- and looked at frame by frame. RevealController plays them, with their sounds.

local TweenService = game:GetService("TweenService")

local Icons = require(game:GetService("ReplicatedStorage").Shared.Config.Icons)
local Ranks = require(game:GetService("ReplicatedStorage").Shared.Config.Ranks)
local Widgets = require(script.Parent.Widgets)

export type Cue = { at: number, sound: string, pitch: number }
export type Scene = {
	gui: ScreenGui,
	-- Fills the screen behind everything: a press skips or closes.
	catch: TextButton,
	draw: (t: number) -> (),
	-- A press before this jumps to it; after `ready` it closes. `ends` closes by itself.
	peak: number,
	ready: number,
	ends: number,
	cues: { Cue },
}
export type Card = { kind: string, name: string, icon: string }
export type Win = {
	-- "LEVEL UP!", then "LEVEL 3" and a line on a strip below it.
	tag: string,
	title: string,
	sub: string,
	color: Color3,
	-- How far up the ranks the lights climb before the door opens (1 to 6).
	power: number,
	-- The number that climbs meanwhile, with what stands before and after it.
	from: number,
	to: number,
	before: string,
	after: string,
	icon: string,
	-- The level that was reached: shows the badge of its rank in place of the icon.
	level: number?,
	-- A truck to turn in place of the icon.
	truck: Model?,
	cards: { Card },
}
export type Pay = {
	title: string,
	stars: number,
	total: number,
	xp: number,
	-- "Pay $300 · Bonus +$30 · Crew -$15"
	details: string,
	-- Share of the level bar before and after, and the level it belongs to.
	level: number,
	from: number,
	to: number,
	levelUp: boolean,
	button: string,
}

local COLORS = Widgets.COLORS
local MAX_CARDS = 6
local BITS = 40
-- The truck in its picture (assets/blender/ui/brand.py), as shares of it: the opening, the lamps on its roof, the plate.
local OPENING = { at = Vector2.new(0.5, 0.47), size = Vector2.new(0.709, 0.64) }
local LAMPS = { x = 0.1103, y = 0.105 }
local PLATE = { at = Vector2.new(0.5, 0.851), size = Vector2.new(0.236, 0.056) }
-- The plaque on a badge: those with wings are drawn smaller.
local PLAQUES = { { y = 0.683, size = 0.13 }, { y = 0.671, size = 0.1 } }
-- What the light in the truck goes down to, so the letters before it stand out.
local BAY_DIM = Color3.fromRGB(150, 118, 128)
local PAPER_INK = Color3.fromRGB(74, 62, 52)

local Reveal = {}

-- 0 before `a`, 1 after `b`.
local function span(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end

local function pop(x: number): number
	return if x <= 0 then 0 else TweenService:GetValue(x, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

local function smooth(x: number): number
	return TweenService:GetValue(x, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
end

-- Sizes are made for a screen 620 high; phones get at least 0.6 of them, so no text is smaller than 12.
local function unitOf(): number
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1100, 620)
	return math.clamp(math.min(view.X / 1100, view.Y / 620), 0.6, 1.6)
end

local function scaleOn(target: Instance): UIScale
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = target
	return scale
end

local function screen(name: string): (ScreenGui, TextButton)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 20 -- over windows, toasts and the guide
	local catch = Instance.new("TextButton")
	catch.Name = "Dim"
	catch.Size = UDim2.fromScale(1, 1)
	catch.BackgroundColor3 = Color3.fromRGB(10, 12, 34)
	catch.BackgroundTransparency = 1
	catch.AutoButtonColor = false
	catch.Text = ""
	catch.Modal = true
	catch.Parent = gui
	return gui, catch
end

local function centred(parent: Instance, name: string, text: string, size: number, color: Color3?): TextLabel
	local label = Widgets.inline(parent, text, size, color)
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

local function picture(parent: Instance, name: string, zIndex: number?): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Image = Icons.PICTURES[name]
	label.ZIndex = zIndex or 1
	label.Parent = parent
	return label
end

-- Boxes, banknotes, coins, stars and keys that fly out of `at` (screen share) from the moment `start`.
local function burst(parent: Instance, unit: number, start: number, at: UDim2): (t: number) -> ()
	local random = Random.new(7)
	local bits: { { label: ImageLabel, across: number, up: number, spin: number } } = {}
	for index = 1, BITS do
		local label = picture(parent, "bits", 5)
		label.Name = "Bit"
		label.ImageRectSize = Vector2.new(128, 128)
		label.ImageRectOffset = Vector2.new(index % 4, index // 4 % 2) * 128
		local size = random:NextInteger(26, 62) * unit
		label.Size = UDim2.fromOffset(size, size)
		label.Visible = false
		bits[index] = {
			label = label,
			across = random:NextNumber(-680, 680),
			up = random:NextNumber(200, 900),
			spin = random:NextNumber(-420, 420),
		}
	end
	return function(t: number)
		local age = t - start
		for _, bit in bits do
			bit.label.Visible = age > 0 and age < 2.4
			if bit.label.Visible then
				-- Fast at first, then falling.
				local out = 1 - math.exp(-2.6 * age)
				bit.label.Position = at
					+ UDim2.fromOffset(bit.across * out * unit, (-bit.up * out + 330 * age * age) * unit * 0.8)
				bit.label.Rotation = bit.spin * age
				bit.label.ImageTransparency = span(age, 1.7, 2.4)
			end
		end
	end
end

-- The badge of a level's rank with the number on its plaque.
local function badge(parent: Instance, level: number, size: number): ImageLabel
	local _, index = Ranks.get(level)
	local made = picture(parent, `rank{index}`)
	made.Size = UDim2.fromOffset(size, size)
	local plaque = PLAQUES[if index >= 4 then 2 else 1]
	local number = centred(made, "Number", tostring(level), size * plaque.size, COLORS.text)
	number.Position = UDim2.fromScale(0.5, plaque.y)
	return made
end

-- A shipping tag on a string. Returns the frame to swing it by.
local function tagOf(parent: Instance, card: Card, unit: number, order: number): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.LayoutOrder = order
	holder.Size = UDim2.fromOffset(150 * unit, 192 * unit)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local swing = Instance.new("Frame")
	swing.Name = "Swing"
	-- Twice as high as the tag, around the end of the string: a turn swings it.
	swing.AnchorPoint = Vector2.new(0.5, 0.5)
	swing.Position = UDim2.fromScale(0.5, 0)
	swing.Size = UDim2.fromScale(1, 2)
	swing.BackgroundTransparency = 1
	swing.Parent = holder
	local face = picture(swing, "tag")
	face.AnchorPoint = Vector2.new(0.5, 0)
	face.Size = UDim2.fromScale(1, 0.5)
	local kind = Widgets.label(face, card.kind, math.max(12, 14 * unit), true, COLORS.danger)
	kind.FontFace = Widgets.FONTS.heavy
	kind.AnchorPoint = Vector2.new(0.5, 0)
	kind.Position = UDim2.fromScale(0.5, 0.34)
	kind.TextXAlignment = Enum.TextXAlignment.Center
	if Icons.LIST[card.icon] then
		local icon = Widgets.icon(face, card.icon, 60 * unit)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.58)
	end
	local name = Widgets.label(face, card.name, math.max(12, 16 * unit), true, PAPER_INK)
	name.FontFace = Widgets.FONTS.heavy
	name.AutomaticSize = Enum.AutomaticSize.None
	name.AnchorPoint = Vector2.new(0.5, 0.5)
	name.Position = UDim2.fromScale(0.5, 0.835)
	name.Size = UDim2.fromScale(0.84, 0.19)
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.LineHeight = 0.9
	return swing
end

function Reveal.win(parent: Instance, win: Win): Scene
	local unit = unitOf()
	local gui, catch = screen("Reveal")
	local power = math.clamp(win.power, 1, #Ranks.LIST)
	-- The truck stops, then one knock per rank, each sooner and harder than the last.
	local beats: { number } = {}
	local at = 0.95
	for index = 1, power + 2 do
		beats[index] = at
		at += math.max(0.24, 0.52 - 0.07 * index)
	end
	local peak = at + 0.1
	local big = 640 * unit

	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.Size = UDim2.fromScale(1, 1)
	stage.BackgroundTransparency = 1
	stage.Parent = gui

	local rays = picture(stage, "rays")
	rays.Size = UDim2.fromOffset(1900 * unit, 1900 * unit)
	local glow = picture(stage, "glow")
	glow.Size = UDim2.fromOffset(1300 * unit, 1300 * unit)

	-- The truck from behind: what is in it, the door in front of that, and the body around both.
	local back = Instance.new("Frame")
	back.Name = "Truck"
	back.AnchorPoint = Vector2.new(0.5, 0.5)
	back.Size = UDim2.fromOffset(big, big)
	back.BackgroundTransparency = 1
	back.ZIndex = 2
	back.Parent = stage
	local zoom = scaleOn(back)
	local opening = Instance.new("Frame")
	opening.Name = "Opening"
	opening.AnchorPoint = Vector2.new(0.5, 0.5)
	opening.Position = UDim2.fromScale(OPENING.at.X, OPENING.at.Y)
	opening.Size = UDim2.fromScale(OPENING.size.X, OPENING.size.Y)
	opening.BackgroundColor3 = COLORS.outline
	opening.BorderSizePixel = 0
	opening.ClipsDescendants = true
	opening.Parent = back
	local bay = picture(opening, "bay")
	bay.Size = UDim2.fromScale(1, 1)
	local shine = picture(opening, "rays", 2)
	shine.Size = UDim2.fromScale(2.2, 2.4)
	local door = picture(opening, "door", 3)
	door.Size = UDim2.fromScale(1, 1)
	door.BackgroundTransparency = 0
	door.BackgroundColor3 = COLORS.action
	local tag = centred(door, "Tag", win.tag, 88 * unit, COLORS.text)
	tag.TextWrapped = true
	tag.AutomaticSize = Enum.AutomaticSize.None
	tag.Size = UDim2.fromScale(0.94, 0.6)
	tag.Position = UDim2.fromScale(0.5, 0.45)
	-- Light that comes out under the door when it is knocked up.
	local gap = Instance.new("Frame")
	gap.Name = "Gap"
	gap.Position = UDim2.fromScale(0, 1)
	gap.Size = UDim2.new(1, 0, 0, 10 * unit)
	gap.BorderSizePixel = 0
	gap.Parent = door
	local rear = picture(back, "rear", 4)
	rear.Size = UDim2.fromScale(1, 1)
	local lamps: { ImageLabel } = {}
	for index in Ranks.LIST do
		local bulb = picture(back, "glow", 5)
		bulb.Name = "Lamp"
		bulb.Position = UDim2.fromScale(0.5 + (index - (#Ranks.LIST + 1) / 2) * LAMPS.x, LAMPS.y)
		lamps[index] = bulb
	end
	-- The number that climbs is on the plate.
	local counter = centred(back, "Counter", "", 30 * unit, COLORS.outline)
	counter.Position = UDim2.fromScale(PLATE.at.X, PLATE.at.Y)
	counter.ZIndex = 5
	local line = counter:FindFirstChild("TextOutline")
	if line then
		line:Destroy()
	end

	local truck = win.truck
	local view = Instance.new("ViewportFrame")
	view.Name = "View"
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(176, 180, 196)
	view.LightColor = Color3.fromRGB(255, 246, 228)
	view.LightDirection = Vector3.new(-0.5, -0.8, -1)
	view.Visible = truck ~= nil
	view.ZIndex = 4
	view.Parent = stage
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = CFrame.new(0, 0, 44)
	camera.Parent = view
	view.CurrentCamera = camera
	if truck then
		-- With tags below it there is less room.
		local long = if #win.cards > 0 then 14.5 else 21
		truck:ScaleTo(truck:GetScale() * long / truck:GetExtentsSize().Magnitude)
		truck.WorldPivot = truck:GetBoundingBox()
		truck.Parent = view
	end

	-- After it opened.
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.46)
	ring.ZIndex = 4
	ring.BackgroundTransparency = 1
	ring.Parent = stage
	Widgets.corner(ring, 0).CornerRadius = UDim.new(0.5, 0)
	local ringLine = Widgets.stroke(ring, Color3.new(1, 1, 1), 10 * unit)

	-- What was won: the badge of the new level, or the icon of the thing. A truck takes the middle, the badge its side.
	local hero: GuiObject? = nil
	local size = 250 * unit
	if win.level then
		hero = badge(stage, win.level, if truck then size * 0.72 else size)
	elseif truck == nil then
		hero = Widgets.icon(stage, win.icon, 210 * unit)
	end
	local heroScale: UIScale? = nil
	if hero then
		hero.AnchorPoint = Vector2.new(0.5, 0.5)
		hero.Position = if truck then UDim2.new(0.5, -390 * unit, 0.46, 0) else UDim2.fromScale(0.5, 0.45)
		hero.ZIndex = 5
		heroScale = scaleOn(hero)
	end
	local fan = picture(stage, "cheer", 5)
	fan.Size = UDim2.fromOffset(230 * unit, 230 * unit)
	local fanScale = scaleOn(fan)
	local title = centred(stage, "Title", win.title, 88 * unit, COLORS.gold)
	title.Position = UDim2.fromScale(0.5, 0.13)
	title.ZIndex = 6
	local edge = title:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Thickness = 7 * unit
	end
	local titleScale = scaleOn(title)
	local strip = Instance.new("TextLabel")
	strip.Name = "Strip"
	strip.AnchorPoint = Vector2.new(0.5, 0.5)
	strip.Position = UDim2.new(0.5, 0, 0.13, 72 * unit) -- below the tail of a "y"
	strip.Size = UDim2.fromOffset(0, 38 * unit)
	strip.AutomaticSize = Enum.AutomaticSize.X
	strip.BackgroundColor3 = win.color
	strip.FontFace = Widgets.FONTS.display
	strip.TextSize = 25 * unit
	strip.TextColor3 = Color3.new(1, 1, 1)
	strip.Text = win.sub
	strip.ZIndex = 6
	strip.Parent = stage
	Widgets.padding(strip, 0, 20 * unit)
	Widgets.corner(strip, 8)
	Widgets.stroke(strip, COLORS.outline, 3)
	Widgets.outlined(strip)
	local stripScale = scaleOn(strip)

	local row = Instance.new("Frame")
	row.Name = "Cards"
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -46 * unit)
	row.Size = UDim2.new(1, 0, 0, 192 * unit)
	row.BackgroundTransparency = 1
	row.ZIndex = 6
	row.Parent = stage
	Widgets.list(row, 14 * unit, true).HorizontalAlignment = Enum.HorizontalAlignment.Center
	local cards: { Frame } = {}
	for index = 1, math.min(#win.cards, MAX_CARDS) do
		local card = win.cards[index]
		if index == MAX_CARDS and #win.cards > MAX_CARDS then
			card = { kind = "AND", name = `{#win.cards - MAX_CARDS + 1} more unlocks`, icon = "trophy" }
		end
		cards[index] = tagOf(row, card, unit, index)
	end
	local tap = centred(stage, "Tap", "Tap to continue", 24 * unit, COLORS.text)
	tap.Position = UDim2.new(0.5, 0, 1, -24 * unit)
	tap.ZIndex = 6

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BorderSizePixel = 0
	flash.ZIndex = 8
	flash.Parent = gui
	local paper = burst(stage, unit, peak, UDim2.fromScale(0.5, 0.46))
	gui.Parent = parent

	local ready = peak + 0.55 + 0.16 * #cards
	local cues: { Cue } = {
		{ at = 0.02, sound = "Reverse", pitch = 1 },
		{ at = 0.4, sound = "Reverse", pitch = 1 },
		{ at = 0.72, sound = "Brake", pitch = 1 },
		{ at = beats[1], sound = "Roll", pitch = 1 },
	}
	for index, beat in beats do
		table.insert(cues, { at = beat, sound = "Thud", pitch = 0.7 + 0.05 * index })
		table.insert(cues, { at = beat, sound = "Rise", pitch = 0.75 + 0.16 * index })
	end
	table.insert(cues, { at = peak, sound = "Burst", pitch = 1 })
	table.insert(cues, { at = peak, sound = "Door", pitch = 1.8 })
	table.insert(cues, { at = peak + 0.05, sound = "Win", pitch = 1 })
	for index in cards do
		table.insert(cues, { at = peak + 0.5 + 0.16 * index, sound = "Card", pitch = 0.9 + 0.1 * index })
	end

	local function draw(t: number)
		local open = t >= peak
		local since = t - peak
		catch.BackgroundTransparency = 1 - 0.88 * span(t, 0, 0.25)
		-- How many knocks began, and how fresh the last one is.
		local beat, fresh = 0, 0
		for index, start in beats do
			if t >= start then
				beat, fresh = index, 1 - span(t, start, start + 0.3)
			end
		end
		local reached = math.clamp(beat - 2, 0, power)
		local color = if open then win.color else Ranks.LIST[math.max(1, reached)].color
		local strength = beat / #beats
		local kick = if open then 30 * unit * (1 - span(since, 0, 0.35)) else fresh * strength * strength * 16 * unit
		stage.Position = UDim2.fromOffset(math.sin(t * 71) * kick, math.cos(t * 57) * kick)

		local seen = if open then 0.35 else 1 - 0.45 * strength - 0.25 * fresh * strength
		rays.Rotation = t * (if open then 16 else 8 + 40 * strength)
		rays.ImageColor3, rays.ImageTransparency = color, if t < beats[1] then 1 else seen
		glow.ImageColor3, glow.ImageTransparency = color, if t < beats[1] then 1 else 1 - 0.6 * strength

		-- Backs in from far away, rocks when it stops, swells with every knock, and lets us in when it opens.
		local jolt = fresh * strength
		local near = smooth(span(t, 0, 0.75))
		local rock = math.sin(span(t, 0.75, 1.15) * math.pi * 3) * (1 - span(t, 0.75, 1.15)) * 0.03
		zoom.Scale = 0.16 + 0.74 * near + rock + 0.05 * strength + 0.04 * jolt + 0.95 * smooth(span(since, 0, 0.5))
		back.Position = UDim2.fromScale(0.5, 0.42 + 0.105 * near)
		local lift = 0.05 * strength + 0.09 * jolt
		door.Position = UDim2.fromScale(0.5, 0.5 - lift - 1.15 * smooth(span(since, 0, 0.22)))
		gap.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.55)
		bay.ImageColor3 = Color3.new(1, 1, 1):Lerp(BAY_DIM, span(since, 0.15, 0.6))
		shine.ImageColor3, shine.ImageTransparency = color:Lerp(Color3.new(1, 1, 1), 0.5), if open then 0.35 else 1
		shine.Rotation = t * 24
		for index, bulb in lamps do
			local lit = index <= reached
			local width = (if lit and index == reached then 0.22 + 0.14 * fresh else 0.22)
			bulb.Size = UDim2.fromScale(width, width)
			bulb.ImageColor3 = Ranks.LIST[index].color:Lerp(Color3.new(1, 1, 1), 0.2)
			bulb.ImageTransparency = if lit then 0 else 1
		end
		local climbed = span(t, beats[1], peak)
		counter.Text = win.before .. Widgets.count(win.from + (win.to - win.from) * climbed * climbed) .. win.after

		flash.BackgroundTransparency = if open then smooth(span(since, 0, 0.45)) else 1
		ring.Visible = open and since < 0.7
		local width = smooth(span(since, 0, 0.7)) * 1300 * unit
		ring.Size = UDim2.fromOffset(width, width)
		ringLine.Transparency = span(since, 0.2, 0.7)
		view.Visible = open and truck ~= nil
		if truck and open then
			truck:PivotTo(
				CFrame.new(0, if #win.cards > 0 then 0.9 else -1, 4)
					* CFrame.Angles(0.24, 0, 0)
					* CFrame.Angles(0, since * 0.9 + 0.7 + 5 * (1 - smooth(span(since, 0, 0.7))), 0)
			)
		end
		if hero and heroScale then
			hero.Visible = open
			heroScale.Scale = pop(span(since, 0.05, 0.45)) * (1 + 0.035 * math.sin(since * 4))
			hero.Rotation = math.sin(since * 2.4) * 4
		end
		-- The crowned box jumps up beside it.
		fan.Visible = open
		fanScale.Scale = pop(span(since, 0.35, 0.65))
		local hop = math.abs(math.sin(since * 5.5))
		fan.Position = UDim2.new(0.5, 390 * unit, 0.52, -34 * unit * hop)
		fan.Rotation = math.sin(since * 5.5) * 7
		title.Visible, strip.Visible, row.Visible = open, open, open
		-- Slams down onto the screen.
		titleScale.Scale = 1 + 2.2 * (1 - smooth(span(since, 0.08, 0.3))) + 0.02 * math.sin(since * 5)
		title.TextTransparency = 1 - span(since, 0.08, 0.2)
		stripScale.Scale = pop(span(since, 0.32, 0.6))
		for index, card in cards do
			-- Dropped on its string, then it swings out.
			local age = since - 0.4 - 0.16 * index
			card.Visible = age > 0
			card.Rotation = 26
				* math.exp(-2.4 * math.max(age, 0))
				* math.cos(age * 8)
				* (if index % 2 == 0 then -1 else 1)
			card.Position = UDim2.new(0.5, 0, 0, -260 * unit * (1 - pop(span(age, 0, 0.3))))
		end
		tap.Visible = t >= ready
		tap.TextTransparency = 0.25 + 0.25 * math.sin(t * 5)
		paper(t)
	end
	draw(0)
	return { gui = gui, catch = catch, draw = draw, peak = peak, ready = ready, ends = ready + 7, cues = cues }
end

-- The pay slip. `button` closes it like a press beside it; `Scene.catch` is the space around it.
function Reveal.pay(parent: Instance, pay: Pay): (Scene, TextButton)
	local unit = math.min(unitOf(), 1.15)
	local gui, catch = screen("PaySlip")
	local holder = Instance.new("Frame")
	holder.Name = "Slip"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(640 * unit, 531 * unit)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local holderScale = scaleOn(holder)
	-- The crowned box looks out from behind the clipboard.
	local fan = picture(holder, "thumbs", 0)
	fan.Size = UDim2.fromOffset(250 * unit, 250 * unit)
	local card = picture(holder, "slip")
	card.Size = UDim2.fromScale(1, 1)

	local function place(label: GuiObject, y: number)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, y)
	end
	local head = centred(card, "Head", "JOB DONE!", 58 * unit, COLORS.text)
	place(head, 0.25)
	local job = Widgets.label(card, pay.title, math.max(12, 22 * unit), true, PAPER_INK)
	job.FontFace = Widgets.FONTS.heavy
	job.TextXAlignment = Enum.TextXAlignment.Center
	place(job, 0.375)
	local stars: { UIScale } = {}
	for index = 1, 5 do
		local star =
			centred(card, "Star", "★", 62 * unit, if index <= pay.stars then COLORS.gold else COLORS.disabled)
		star.Position = UDim2.new(0.5, (index - 3) * 70 * unit, 0.465, math.abs(index - 3) * 5 * unit)
		star.Rotation = (index - 3) * 7
		stars[index] = scaleOn(star)
	end
	local total = centred(card, "Total", "", 76 * unit, COLORS.money)
	place(total, 0.6)
	local totalScale = scaleOn(total)
	local details = Widgets.label(card, pay.details, math.max(12, 18 * unit), true, PAPER_INK)
	details.Name = "Details"
	details.AutomaticSize = Enum.AutomaticSize.None
	details.Size = UDim2.new(0.84, 0, 0, 24 * unit)
	details.TextXAlignment = Enum.TextXAlignment.Center
	place(details, 0.7)
	local stamp = picture(card, "stamp", 3)
	stamp.Size = UDim2.fromOffset(180 * unit, 56 * unit)
	stamp.Position = UDim2.fromScale(0.8, 0.6)
	stamp.Rotation = -14
	stamp.ImageColor3 = COLORS.danger
	local stampScale = scaleOn(stamp)

	-- The way to the next level is a road, and the truck drives it.
	local road = Instance.new("Frame")
	road.Name = "Road"
	road.Size = UDim2.new(0.74, 0, 0, 26 * unit)
	road.BackgroundColor3 = Color3.fromRGB(62, 66, 84)
	road.Parent = card
	place(road, 0.815)
	road.Position -= UDim2.fromScale(0.035, 0)
	Widgets.corner(road, 6)
	Widgets.stroke(road, COLORS.outline, 3)
	for index = 1, 11 do
		local dash = Instance.new("Frame")
		dash.Name = "Dash"
		dash.AnchorPoint = Vector2.new(0.5, 0.5)
		dash.Position = UDim2.fromScale((index - 0.5) / 11, 0.5)
		dash.Size = UDim2.new(0.045, 0, 0, 3 * unit)
		dash.BackgroundColor3 = COLORS.gold
		dash.BorderSizePixel = 0
		dash.Parent = road
	end
	local driver = picture(road, "mini", 3)
	driver.AnchorPoint = Vector2.new(0.5, 0.84)
	driver.Size = UDim2.fromOffset(86 * unit, 54 * unit)
	local goal = badge(card, pay.level + 1, 84 * unit)
	goal.ZIndex = 3
	goal.Position = UDim2.fromScale(0.875, 0.795)
	local goalScale = scaleOn(goal)
	local xp = Widgets.label(card, "", math.max(12, 17 * unit), true, PAPER_INK)
	xp.FontFace = Widgets.FONTS.heavy
	xp.TextXAlignment = Enum.TextXAlignment.Center
	place(xp, 0.885)
	local button = Widgets.button(holder, pay.button, COLORS.accept, 270 * unit, math.max(42, 62 * unit))
	button.Name = "Go"
	button.TextSize = 28 * unit
	place(button, 1.0)
	local paper = burst(gui, unit, 0.12, UDim2.fromScale(0.5, 0.4))
	gui.Parent = parent

	local counted = 1.35 + 0.18 * 5
	local ready = counted + 0.9
	local cues: { Cue } = { { at = 0.02, sound = "Win", pitch = 1 } }
	for index = 1, pay.stars do
		table.insert(cues, { at = 0.3 + 0.18 * index, sound = "Rise", pitch = 0.9 + 0.12 * index })
	end
	table.insert(cues, { at = counted - 0.1, sound = "Money", pitch = 1 })
	table.insert(cues, { at = counted + 0.12, sound = "Thud", pitch = 1 })
	table.insert(cues, { at = counted + 0.7, sound = if pay.levelUp then "Burst" else "Card", pitch = 1.2 })

	local function draw(t: number)
		catch.BackgroundTransparency = 1 - 0.5 * span(t, 0, 0.25)
		holderScale.Scale = pop(span(t, 0, 0.3))
		head.Rotation = -2 + math.sin(t * 3) * 1.5
		for index, star in stars do
			local x = span(t, 0.3 + 0.18 * index, 0.55 + 0.18 * index)
			star.Scale = if x <= 0 then 0 else 1 + 1.6 * (1 - pop(x))
		end
		local paid = smooth(span(t, 1.3, counted))
		total.Text = `+{Widgets.money(pay.total * paid)}`
		totalScale.Scale = pop(span(t, 1.15, 1.35)) * (1 + 0.16 * (1 - span(t, counted, counted + 0.25)) * paid)
		details.TextTransparency = 1 - span(t, counted, counted + 0.2)
		local filled = smooth(span(t, counted, ready - 0.1))
		local full = pay.levelUp and filled >= 1
		driver.Position = UDim2.fromScale(0.06 + 0.86 * (pay.from + (pay.to - pay.from) * filled), 0.5)
			+ UDim2.fromOffset(0, if filled > 0 and filled < 1 then math.sin(t * 40) * 1.2 * unit else 0)
		goalScale.Scale = 1 + (if full then 0.3 + 0.06 * math.sin(t * 6) else 0)
		xp.Text = if full then "LEVEL UP!" else `Level {pay.level}  ·  +{Widgets.count(pay.xp * filled)} XP`
		local slam = span(t, counted, counted + 0.14)
		stamp.Visible = slam > 0
		stampScale.Scale = 1 + 1.8 * (1 - slam)
		stamp.ImageTransparency = 1 - slam * 0.9
		holder.Position = UDim2.new(0.5, 0, 0.47, 7 * unit * math.max(0, 1 - math.abs(t - counted - 0.18) / 0.08))
		local peep = pop(span(t, 0.35, 0.65))
		fan.Position = UDim2.new(1, (-90 + 96 * peep) * unit, 0.24, 0)
		fan.Rotation = 12 + math.sin(t * 3) * 3
		paper(t)
	end
	draw(0)
	return { gui = gui, catch = catch, draw = draw, peak = ready, ready = ready, ends = ready + 9, cues = cues }, button
end

return Reveal
