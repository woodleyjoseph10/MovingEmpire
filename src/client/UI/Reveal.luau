--!strict
-- The big moments, all out of the back of a moving truck (UI/Stage): it backs in, something knocks, its lamps climb the
-- ranks and the door flies up to show what the company won (a level, a tool, a district). And the pay slip of a
-- finished job, on its clipboard. A scene is drawn from the time since it began and nothing else, so it can be skipped,
-- and looked at frame by frame; only the dice wait for the player and the server first (`begin`). RevealController plays
-- them, with their sounds.

local TweenService = game:GetService("TweenService")

local DailyGift = require(game:GetService("ReplicatedStorage").Shared.Logic.DailyGift)
local Icons = require(game:GetService("ReplicatedStorage").Shared.Config.Icons)
local Language = require(script.Parent.Language)
local Ranks = require(game:GetService("ReplicatedStorage").Shared.Config.Ranks)
local Stage = require(script.Parent.Stage)
local Unpack = require(script.Parent.Unpack)
local Widgets = require(script.Parent.Widgets)

export type Cue = { at: number, sound: string, pitch: number }
export type Scene = {
	gui: ScreenGui,
	-- Fills the screen behind everything: a press skips or closes.
	catch: TextButton,
	draw: (t: number) -> (),
	-- While this is there, the scene waits for a press and does this with it.
	begin: (() -> ())?,
	-- A press before this jumps to it; after `ready` it closes. `ends` closes by itself.
	peak: number,
	ready: number,
	ends: number,
	cues: { Cue },
	-- Back to the game: returns when it is in view again.
	leave: (() -> ())?,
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
	-- The truck that backs in, and whether it is what was won: then it turns in the light in place of the icon.
	truck: Model?,
	prize: boolean,
	cards: { Card },
	-- Two dice in place of the icon. `title` and `sub` are then made from what they show.
	dice: Dice?,
}
export type Dice = {
	-- Asks for the throw when the player taps; `result` is nil until it is there.
	roll: () -> (),
	result: () -> DailyGift.Roll?,
	-- Money per dot, and the line at the bottom: "Day 3 in a row · Tomorrow: $50 a dot"
	dot: number,
	note: string,
}
export type Pay = {
	title: string,
	stars: number,
	total: number,
	xp: number,
	-- "Pay $300 · Bonus +$30 · Crew -$15"
	details: string,
	-- Rush order made in time: "0:48 left. New record!"
	record: string?,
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
-- The plaque on a badge: those with wings are drawn smaller.
local PLAQUES = { { y = 0.683, size = 0.13 }, { y = 0.671, size = 0.1 } }
-- Dice: they roll by themselves for a player who is away, and the scene goes if the server never answers.
local ALONE, NO_ANSWER = 14, 6
-- They shake at least this long after a tap.
local SHAKE = 0.35
-- Later than anything.
local LATER = 1e6
-- Seconds of dark between the game and the stage.
local FADE = 0.16
local NIGHT = Color3.fromRGB(10, 10, 28)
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

-- The room for a title across the screen.
local function wide(): number
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize.X * 0.94 else 1000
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

-- Big letters that drop in one after the other. Each stands on a darker copy, so it looks as thick as a sign.
-- `room`: how wide it may get. Longer words in another language make it smaller.
local function headline(
	parent: Instance,
	text: string,
	fullSize: number,
	y: number,
	gold: boolean,
	room: number
): (t: number) -> ()
	local shown = Language.text(string.upper(text))
	local size = math.min(fullSize, room / Language.width(shown))
	local row = Instance.new("Frame")
	row.Name = "Title"
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position = UDim2.fromScale(0.5, y)
	row.Size = UDim2.new(1, 0, 0, size)
	row.BackgroundTransparency = 1
	row.ZIndex = 6
	row.Parent = parent
	Widgets.list(row, size * 0.02, true).HorizontalAlignment = Enum.HorizontalAlignment.Center
	-- They stand over the row, not in it: a letter that grows must not push the others.
	local above = row:Clone()
	above:ClearAllChildren()
	above.Name = "Letters"
	above.Parent = parent
	local letters: { { space: TextLabel, spot: TextLabel, scale: UIScale } } = {}
	for index, letter in Language.letters(shown) do
		-- Keeps the letter's place in the row.
		local space = Instance.new("TextLabel")
		space.Name = "Letter"
		space.LayoutOrder = index
		space.AutomaticSize = Enum.AutomaticSize.X
		space.Size = UDim2.fromOffset(0, size)
		space.BackgroundTransparency, space.TextTransparency = 1, 1
		space.FontFace, space.TextSize = Widgets.FONTS.loud, size
		space.Text = letter
		space.AutoLocalize = false
		space.Parent = row
		local spot = space:Clone()
		spot.AutomaticSize = Enum.AutomaticSize.None
		spot.AnchorPoint, spot.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(size * 1.5, size)
		spot.Parent = above
		for _, layer in { "Depth", "Face" } do
			local label = spot:Clone()
			label:ClearAllChildren()
			label.Name = layer
			label.TextTransparency = 0
			label.Size = UDim2.fromScale(1, 1)
			label.Position = UDim2.new(0.5, 0, 0.5, if layer == "Depth" then size * 0.13 else 0)
			label.TextColor3 = if layer == "Face"
				then Color3.new(1, 1, 1)
				elseif gold then Color3.fromRGB(206, 88, 14)
				else Color3.fromRGB(150, 166, 206)
			label.Parent = spot
			local edge = Widgets.stroke(label, COLORS.outline, size * 0.075)
			edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			if layer == "Face" and gold then
				local shade = Instance.new("UIGradient")
				shade.Rotation = 90
				shade.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 250, 190)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 214, 52)),
					ColorSequenceKeypoint.new(0.52, Color3.fromRGB(255, 186, 22)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 150, 20)),
				})
				shade.Parent = label
			end
		end
		table.insert(letters, { space = space, spot = spot, scale = scaleOn(spot) })
	end
	return function(t: number)
		for index, letter in letters do
			local x = span(t, 0.03 * index, 0.03 * index + 0.34)
			letter.scale.Scale = if x <= 0 then 0 else 1 + 1.5 * (1 - pop(x))
			-- A wave runs through the word now and then.
			local wave = math.max(0, math.sin(t * 2.2 - index * 0.32) - 0.86) * 7
			local middle = letter.space.AbsolutePosition.X + letter.space.AbsoluteSize.X / 2 - row.AbsolutePosition.X
			letter.spot.Position = UDim2.new(0, middle, 0.5, (Widgets.LOUD_DROP - wave * 0.12) * size)
			letter.spot.Rotation = (1 - x) * (if index % 2 == 0 then 24 else -24)
		end
	end
end

function Reveal.win(parent: Instance, win: Win): Scene
	local unit = unitOf()
	local gui, catch = screen("Reveal")
	local power = math.clamp(win.power, 1, #Ranks.LIST)
	local dice = win.dice
	-- The truck stops, then one knock per rank (`schedule`).
	local beats: { number } = table.create(power + 2, LATER)
	beats[1] = 0.95
	local show: Stage.Show
	show = {
		tag = win.tag,
		count = function(t: number): string
			if dice then
				return `{Widgets.money(dice.dot)} A DOT`
			end
			local climbed = span(t, beats[1], show.peak)
			return win.before .. Widgets.count(win.from + (win.to - win.from) * climbed * climbed) .. win.after
		end,
		color = win.color,
		power = power,
		prize = win.prize,
		dice = if dice then { 1, 1 } else nil,
		shake = false,
		beats = beats,
		peak = LATER,
	}
	local studio = Stage.new(parent, win.truck, show)

	local front = Instance.new("Frame")
	front.Name = "Front"
	front.Size = UDim2.fromScale(1, 1)
	front.BackgroundTransparency = 1
	front.Parent = gui

	-- What was won: the badge of the new level, or the icon of the thing. It comes out of the light in the truck.
	local hero: GuiObject? = nil
	local heroScale: UIScale? = nil
	local heroRays: ImageLabel? = nil
	if not win.prize and not dice then
		local shown = if win.level
			then badge(front, win.level, 270 * unit)
			else Widgets.icon(front, win.icon, 210 * unit)
		shown.AnchorPoint = Vector2.new(0.5, 0.5)
		shown.ZIndex = 5
		hero, heroScale = shown, scaleOn(shown)
		local behind = picture(front, "rays", 4)
		behind.ImageColor3 = win.color:Lerp(Color3.new(1, 1, 1), 0.35)
		heroRays = behind
	end
	local title: ((t: number) -> ())? = if dice then nil else headline(front, win.title, 92 * unit, 0.13, true, wide())
	local strip = Instance.new("TextLabel")
	strip.Name = "Strip"
	strip.AnchorPoint = Vector2.new(0.5, 0.5)
	strip.Position = UDim2.new(0.5, 0, 0.13, 78 * unit) -- below the tail of a "y"
	strip.Size = UDim2.fromOffset(0, 38 * unit)
	strip.AutomaticSize = Enum.AutomaticSize.X
	strip.BackgroundColor3 = win.color
	strip.FontFace = Widgets.FONTS.display
	strip.TextSize = 25 * unit
	strip.TextColor3 = Color3.new(1, 1, 1)
	strip.Text = win.sub
	strip.ZIndex = 6
	strip.Parent = front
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
	row.Parent = front
	Widgets.list(row, 14 * unit, true).HorizontalAlignment = Enum.HorizontalAlignment.Center
	local cards: { Frame } = {}
	for index = 1, math.min(#win.cards, MAX_CARDS) do
		local card = win.cards[index]
		if index == MAX_CARDS and #win.cards > MAX_CARDS then
			card = { kind = "AND", name = `{#win.cards - MAX_CARDS + 1} more unlocks`, icon = "trophy" }
		end
		cards[index] = tagOf(row, card, unit, index)
	end
	local tap = centred(front, "Tap", "Tap to continue", 24 * unit, COLORS.text)
	tap.Position = UDim2.new(0.5, 0, 1, -24 * unit)
	tap.ZIndex = 6

	-- The dice wait for a press anywhere on the screen: this says so.
	local wait = Instance.new("Frame")
	wait.Name = "Wait"
	wait.Size = UDim2.fromScale(1, 1)
	wait.BackgroundTransparency = 1
	wait.Visible = false
	wait.Parent = gui
	local waitScale: UIScale? = nil
	if dice then
		local call = centred(wait, "Call", "TAP TO ROLL!", 62 * unit, COLORS.gold)
		call.Position = UDim2.new(0.5, 0, 1, -92 * unit)
		Widgets.loud(call)
		waitScale = scaleOn(call)
		local rule = centred(wait, "Rule", "Every dot pays. Doubles count twice!", 24 * unit, COLORS.text)
		rule.Position = UDim2.new(0.5, 0, 1, -34 * unit)
		local note = centred(front, "Note", dice.note, 24 * unit, COLORS.text)
		note.Position = UDim2.new(0.5, 0, 1, -58 * unit)
		note.ZIndex = 6
	end

	-- Goes dark between the game and the stage, and white for a moment when it opens.
	local cover = Instance.new("Frame")
	cover.Name = "Cover"
	cover.Size = UDim2.fromScale(1, 1)
	cover.BorderSizePixel = 0
	cover.ZIndex = 8
	cover.Parent = gui
	gui.Parent = parent

	local cues: { Cue } = {}
	local scene: Scene
	local function cue(at: number, sound: string, pitch: number)
		table.insert(cues, { at = at, sound = sound, pitch = pitch })
	end
	cue(0.12, "Reverse", 1)
	cue(0.46, "Reverse", 1)
	cue(0.76, "Brake", 1)
	cue(beats[1], "Thud", 0.75)
	cue(beats[1], "Rise", 0.91)
	local now, asked = 0, LATER
	-- The other knocks from `at` on, each sooner and harder than the last, and all that follows. Dice are thrown at `at`.
	local function schedule(at: number)
		if dice then
			cue(at, "Door", 2)
			for index, hit in Stage.HITS do
				cue(at + hit, "Thud", 1.7 + 0.15 * index)
				cue(at + hit + 0.24, "Thud", 1.8 + 0.15 * index)
			end
			show.peak = at + Stage.ROLL
			cue(show.peak, "Money", 1)
		else
			cue(at - 0.45, "Roll", 1)
			for index = 2, power + 2 do
				beats[index] = at
				cue(at, "Thud", 0.7 + 0.05 * index)
				cue(at, "Rise", 0.75 + 0.16 * index)
				at += math.max(0.24, 0.52 - 0.07 * index)
			end
			show.peak = at + 0.1
			cue(show.peak, "Door", 1.8)
		end
		cue(show.peak, "Burst", 1)
		cue(show.peak + 0.05, "Win", 1)
		for index in cards do
			cue(show.peak + 0.5 + 0.16 * index, "Card", 0.9 + 0.1 * index)
		end
		scene.peak, scene.ready = show.peak, show.peak + 0.55 + 0.16 * #cards
		scene.ends = scene.ready + 7
	end

	local function begin(): ()
		if dice and asked == LATER and now > beats[1] + 0.3 then
			asked = now
			show.shake = true
			dice.roll()
		end
	end
	local function drawWait(t: number)
		if dice == nil or scene.begin == nil then
			wait.Visible = false
			return
		end
		now = t
		wait.Visible = t > beats[1] + 0.3 and asked == LATER
		if waitScale then
			waitScale.Scale = pop(span(t, beats[1] + 0.3, beats[1] + 0.6)) * (1 + 0.05 * math.sin(t * 6))
		end
		if t > ALONE then
			begin()
		end
		local roll = if asked < LATER then dice.result() else nil
		if roll and t > asked + SHAKE then
			show.dice = roll.dice
			title = headline(front, `+{Widgets.money(roll.money)}`, 92 * unit, 0.13, true, wide())
			local double = roll.dice[1] == roll.dice[2]
			strip.Text = if double
				then `Doubles! {roll.dots} dots  ×  {Widgets.money(dice.dot)}`
				else `{roll.dots} dots  ×  {Widgets.money(dice.dot)}`
			scene.begin = nil
			schedule(t)
		elseif t > asked + NO_ANSWER then
			scene.ends = asked + NO_ANSWER
		end
	end

	local function draw(t: number)
		drawWait(t)
		local open = t >= show.peak
		local since = t - show.peak
		if t >= FADE then
			studio.draw(t - FADE * (1 - span(t, FADE, beats[1])))
		end
		if open then
			cover.BackgroundColor3 = Color3.new(1, 1, 1)
			cover.BackgroundTransparency = 0.45 + 0.55 * smooth(span(since, 0, 0.3))
		else
			cover.BackgroundColor3 = NIGHT
			cover.BackgroundTransparency = if t < FADE then 1 - t / FADE else span(t, FADE, FADE + 0.25)
		end
		front.Visible = open
		if not open then
			return
		end
		if hero and heroScale and heroRays then
			local out = span(since, 0.04, 0.5)
			heroScale.Scale = 0.12 + 0.88 * pop(out) + 0.03 * math.sin(since * 3.2)
			hero.Position = UDim2.new(0.5, 0, 0.51, (1 - pop(out)) * 40 * unit + math.sin(since * 1.9) * 5 * unit)
			hero.Rotation = math.sin(since * 1.6) * 3
			heroRays.Position = hero.Position
			local width = (430 + 40 * math.sin(since * 2.3)) * unit * pop(out)
			heroRays.Size = UDim2.fromOffset(width, width)
			heroRays.Rotation = since * 34
			heroRays.ImageTransparency = 0.25
		end
		if title then
			title(since - 0.08)
		end
		stripScale.Scale = pop(span(since, 0.42, 0.7))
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
		tap.Visible = t >= scene.ready
		tap.TextTransparency = 0.25 + 0.25 * math.sin(t * 5)
	end
	local function leave(): ()
		local function fade(to: number)
			local move = TweenService:Create(cover, TweenInfo.new(FADE), { BackgroundTransparency = to })
			move:Play()
			move.Completed:Wait()
		end
		cover.BackgroundColor3, cover.BackgroundTransparency = NIGHT, 1
		fade(0)
		front.Visible, wait.Visible = false, false
		Stage.close()
		fade(1)
	end
	scene = {
		gui = gui,
		catch = catch,
		draw = draw,
		begin = if dice then begin else nil,
		peak = LATER,
		ready = LATER,
		ends = LATER,
		cues = cues,
		leave = leave,
	} :: Scene
	if dice == nil then
		schedule(beats[1] + 0.45)
	end
	draw(0)
	return scene
end

-- The pay slip. `button` closes it like a press beside it; `Scene.catch` is the space around it.
-- A new building on the company's lot: the camera flies round it while it unpacks (UI/Unpack), then says what it is.
-- `street` points from the lot to the street, `yard` is the middle of the lot.
function Reveal.build(
	parent: Instance,
	tag: string,
	name: string,
	sub: string,
	unpack: Unpack.Unpack,
	street: Vector3,
	yard: Vector3
): Scene
	local unit = unitOf()
	local camera = Stage.outside(parent)
	local gui, catch = screen("Build")
	local front = Instance.new("Frame")
	front.Name = "Front"
	front.Size = UDim2.fromScale(1, 1)
	front.BackgroundTransparency = 1
	front.Active = false
	front.Parent = gui
	-- Black bars, like a film: the title stands out on them against a bright sky.
	local bars: { Frame } = {}
	for index = 1, 2 do
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.AnchorPoint = Vector2.new(0, index - 1)
		bar.Position = UDim2.fromScale(0, index - 1)
		bar.BackgroundColor3 = NIGHT
		bar.BorderSizePixel = 0
		bar.Parent = front
		bars[index] = bar
	end
	local tape = Widgets.tape(front, tag, 22 * unit)
	tape.AnchorPoint = Vector2.new(0.5, 0.5)
	tape.Position = UDim2.fromScale(0.5, 0.07)
	tape.ZIndex = 7
	local tapeScale = scaleOn(tape)
	local title = headline(front, name, 74 * unit, 0.2, true, wide())
	local strip = centred(front, "Strip", sub, 26 * unit, COLORS.text)
	strip.Position = UDim2.fromScale(0.5, 0.93)
	strip.ZIndex = 7
	local stripScale = scaleOn(strip)

	gui.Parent = parent

	local side = if (yard - unpack.center):Cross(street).Y > 0 then 1 else -1
	local peak, ends = Unpack.DONE, Unpack.DONE + 4.5
	local cues: { Cue } = {
		{ at = Unpack.LANDS, sound = "Thud", pitch = 0.6 },
		{ at = Unpack.LANDS + 0.05, sound = "Roll", pitch = 1 },
		{ at = Unpack.BURSTS, sound = "Burst", pitch = 1 },
		{ at = peak, sound = "Win", pitch = 1 },
	}
	for index = 1, 9 do
		table.insert(cues, { at = Unpack.BURSTS + 0.3 * index, sound = "Card", pitch = 0.8 + index * 0.07 })
	end
	table.sort(cues, function(a: Cue, b: Cue): boolean
		return a.at < b.at
	end)
	return {
		gui = gui,
		catch = catch,
		peak = peak,
		ready = peak,
		ends = ends,
		cues = cues,
		draw = function(t: number)
			unpack.draw(t)
			if t >= Unpack.DONE + 0.1 then
				unpack.finish()
			end
			-- From the street away from the yard, which then lies behind the building; closer all the time. A kick when
			-- the box lands and when it opens.
			local x = smooth(math.clamp(t / ends, 0, 1))
			local turn = CFrame.Angles(0, side * math.rad(-12 + 62 * x), 0)
			local far = unpack.reach * (1.45 - 0.25 * x) + 16
			local eye = unpack.center
				+ turn:VectorToWorldSpace(street) * far
				+ Vector3.new(0, far * ((if unpack.flat then 0.75 else 0.42) - 0.12 * x), 0)
			local kick = 0
			for _, at in { Unpack.LANDS, Unpack.BURSTS } do
				if t > at then
					kick += math.exp(-(t - at) * 7)
				end
			end
			camera.FieldOfView = 55
			camera.CFrame = CFrame.lookAt(eye, unpack.center)
				* CFrame.Angles(math.sin(t * 71) * kick * 0.012, math.sin(t * 57) * kick * 0.012, 0)
			for _, bar in bars do
				bar.Size = UDim2.fromScale(1, 0.13 * span(t, 0, 0.3))
			end
			tapeScale.Scale = pop(span(t, peak - 0.3, peak))
			title(t - peak)
			stripScale.Scale = pop(span(t, peak + 0.5, peak + 0.8))
		end,
		leave = unpack.finish,
	}
end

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
	local head = headline(card, "JOB DONE!", 60 * unit, 0.245, false, 500 * unit)
	local job = Widgets.label(card, pay.title, math.max(12, 22 * unit), true, PAPER_INK)
	job.FontFace = Widgets.FONTS.heavy
	job.TextXAlignment = Enum.TextXAlignment.Center
	place(job, 0.375)
	local stars: { UIScale } = {}
	for index = 1, 5 do
		local star = picture(card, "bits", 2)
		star.Name = "Star"
		star.ImageRectOffset, star.ImageRectSize = Vector2.new(384, 0), Vector2.new(128, 128)
		if index > pay.stars then
			star.ImageColor3, star.ImageTransparency = Color3.fromRGB(120, 130, 255), 0.6
		end
		star.Size = UDim2.fromOffset(74 * unit, 74 * unit)
		star.Position = UDim2.new(0.5, (index - 3) * 70 * unit, 0.465, math.abs(index - 3) * 5 * unit)
		star.Rotation = (index - 3) * 7
		stars[index] = scaleOn(star)
	end
	local total = centred(card, "Total", "", 66 * unit, COLORS.money)
	Widgets.loud(total)
	place(total, 0.605)
	Widgets.shade(total, 0.28)
	local totalScale = scaleOn(total)
	local details = Widgets.label(card, pay.details, math.max(12, 18 * unit), true, PAPER_INK)
	details.Name = "Details"
	details.AutomaticSize = Enum.AutomaticSize.None
	details.Size = UDim2.new(0.84, 0, 0, 24 * unit)
	details.TextXAlignment = Enum.TextXAlignment.Center
	place(details, if pay.record then 0.691 else 0.7)
	local record = Widgets.label(card, pay.record or "", math.max(12, 18 * unit), true, COLORS.inkGold)
	record.Name = "Record"
	record.FontFace = Widgets.FONTS.heavy
	record.TextWrapped = false
	record.AutomaticSize, record.Size = Enum.AutomaticSize.XY, UDim2.new()
	record.TextXAlignment = Enum.TextXAlignment.Center
	record.Visible = pay.record ~= nil
	Widgets.fit(record, card, 150 * unit)
	place(record, 0.73)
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
	place(road, if pay.record then 0.828 else 0.815)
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
		head(t - 0.28)
		for index, star in stars do
			local x = span(t, 0.3 + 0.18 * index, 0.55 + 0.18 * index)
			star.Scale = if x <= 0 then 0 else 1 + 1.6 * (1 - pop(x))
		end
		local paid = smooth(span(t, 1.3, counted))
		total.Text = `+{Widgets.money(pay.total * paid)}`
		totalScale.Scale = pop(span(t, 1.15, 1.35)) * (1 + 0.16 * (1 - span(t, counted, counted + 0.25)) * paid)
		details.TextTransparency = 1 - span(t, counted, counted + 0.2)
		record.TextTransparency = details.TextTransparency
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
