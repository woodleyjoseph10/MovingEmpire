# Moving Empire — Visual Style Guide

One look for the UI, vehicles, buildings, characters and props: **bright, chunky, friendly
low-poly**. Readable from a phone at arm's length, never photoreal.

> **New direction (M7 look test, look approved by the owner on 2026-12-21).** The section "Look from M7" below replaces *Materials*,
> *Lighting*, *Shape language* and the budgets as each area is rebuilt (M8–M13). Until then the current city keeps the
> rules further down. Do not mix the two styles on one street.

## City look (cartoon look, 2026-12-24)

From the owner's style sheet, approved on 2026-12-24 after two rounds ("slightly more detailed, less saturated", then "infrastructure slightly more
vivid and deep"). It replaces the realistic surfaces of 2026-12-22; the map, the designs, gameplay and city life are the same. Where it differs
from "Look from M7", this section counts.

- **Two strengths of colour.** Buildings, street furniture, cars and trucks are rich and a little deep. Sky, light, ground and plants are calm, so
  the city never hurts the eyes. Do not brighten the light to make a colour stand out: change the colour.
- **One place for surfaces:** `tools/city/CityLook.luau` (ground, walls of every building, plants). Home colours in `tools/city/homes/*.json` are the
  bright originals; `CityLook.rich` tones them.
- **One colour sheet:** `assets/blender/palette_m7.png`, written by `me_kit.py` from `VIVID`. Uploading that one image and putting its id in
  `CityLook` recolours every model.
- **Company colours:** orange walls, blue doors and roofs, yellow dock doors and trucks, white trim. The box on the roof of the HQ is the landmark.
- **Walls** are one plain colour with white frames and deep shutters. Small raised details keep them from looking empty: board edges on wooden walls,
  ribs on metal, a few bricks or blocks on the rest (`assets/blender/city/details.py`; rerun it after a building or home changes).
- **Home roofs** have thick overlapping rows (`assets/blender/homes/rows.py`, also to rerun).
- **Signs are pictures, not letters:** white frame, blue panel, one emoji (`PICTURES` in `DressCity.luau`). Road names keep their letters.
- **Trees** are round balls with a few bumps, at most 1,500 triangles. Trees by district and the woods stay as they were.
- **Ground:** `Plaster` for lawns (matte: `SmoothPlastic` shows a white sun patch), with tufts and daisies from `DressLawns.luau`; `Asphalt` and
  `Concrete` for roads and paving. These built-in textures darken a colour: tint them brighter than what you want to see.
- **Sky and light:** painted sky with round clouds, no dynamic clouds; `LightingSystem` and `Shared.Config.TimeOfDay`.
- Buildings: windows set back in a frame, varied blinds, side walls never blank, roof equipment on flat roofs. No building stands alone on a lawn.
  At dusk a glass wall lights up pane by pane (`WALL` in `lit.py`).
- **Trucks:** five designs that differ in shape and colour, told apart from across a street (2026-12-30): teal old-timer with a canvas top, green and white
  step van, orange and yellow truck with the box over the cab, dark grey flat-nose, blue long-nose with chrome stacks.
- Old lanterns downtown and on the estates, tall street lights elsewhere, all charcoal. Small street things stand within 2.6 studs of the kerb or
  behind the buildings, never on the road.
- Budget: at most about 360k triangles in view within the 400 studs a player has loaded (837k ran at 60 fps on the test phone on 2026-12-25; a
  low-end phone has not been tried). The cartoon look adds about 54k triangles of wall details and 2,273 tufts over the whole map and is
  part of that run. If a weaker phone is slow, thin out `SHARE` in `DressLawns.luau` first.
- What stands in long rows (fences, wheels, books) has only the faces a player can see: at most about 220 triangles a piece.

## Look from M7

- **Scale:** 1 stud = 1 foot. Sizes for roads, doors, halls and stairs are in `VISUAL_ROADMAP.md`, section 3.
- **Shape:** rounded edges on everything the player can come close to, smooth shading, oversized trims. No bevels on
  backs, flat inlays or parts smaller than 0.3 studs.
- **Colour:** vivid palette `assets/blender/palette_m7.png` (`ME_STYLE=m7`). Neighbouring buildings never share a colour.
  White trim ties everything together; lamps and shutters are purple; safety and signal items are yellow or red.
- **Every house and building is its own design.** Never place one twice, and a new colour does not make it a new one.
  Buildings are rows in `assets/blender/looktest/buildings.py`; the export stops when two rows share more than three of
  eight features (floors, roof, windows, windows per floor, shopfront, awning, accent, width), the same roof and windows,
  a colour or a rooftop feature. Houses each get their own floor plan, front, roof line, garden and furniture. The map
  builder also stops when a design is placed twice.
- **Tinted parts:** paint, roof tiles, glass and lamp lenses are separate meshes without a texture, tinted with `Color`.
  One mesh in many colours is for cars and props only.
- **Materials:** `SmoothPlastic` and the palette, except lawns and roofs, which have a built-in texture (owner's wish, 2026-12-22).
  Lawns are `Snow` tinted green: softer and lighter than `Grass`. Home roofs are `ClayRoofTiles` (warm colours) or `RoofShingles`.
  Shops and offices get the roof their real counterpart is known for (`ROOFS` in `assets/blender/city/roofs.py` and `BuildHome.luau`):
  gravel, tar, pale membrane, planks, slate, clay, green copper or seamed metal. Roof materials darken their colour: tint them brighter.
- **Lighting:** see *Lighting* below (owner's values of 2026-12-22; they replace the look test's midday light). Room lamps hang 3 studs below the ceiling so the ceiling is lit too.
- **Sky:** painted gradient with round flat-based clouds. No dynamic clouds: they look like photographs and cost more.
- **Horizon:** no street may end in an empty field. Close it with hills, trees or another block.
- **Furnishing:** keep a clear lane, 5 studs wide, from every door into the room. Run `StairTest` on every item.

## Brand palette

The company livery (already on every truck mesh) is the brand: navy, white, orange stripe.

| Role | RGB | Use |
|---|---|---|
| Brand navy | 30, 79, 160 | Truck livery, uniforms, secondary buttons |
| Accent orange | 255, 140, 30 | Primary actions (Accept, Let's move), highlights, safety gear |
| Money green | 70, 215, 110 | Cash, pay, success |
| XP gold | 255, 200, 60 | Level, XP bars, "start here", rewards |
| Info blue | 70, 150, 255 | Navigation buttons, info toasts |
| Danger red | 230, 72, 77 | Abandon, close, errors |
| Text | 255, 255, 255 | Main text |
| Muted text | 170, 184, 214 | Secondary lines |

World palette: pastel house sidings (cream, mint, sky, blush, butter), white trim, dark slate
roofs, warm wood, saturated greens. District accents: Residential = pastel and green; Commercial
= awnings in brand colours; Downtown = glass blue and concrete; Industrial = corrugated green
and safety yellow; Premium Estates = white stone, hedges, gold lamps.

## Materials

- Meshes: one shared palette texture (`assets/blender/palette.png`), flat shading, no PBR maps.
- Parts: `SmoothPlastic` for painted surfaces, `Wood`/`WoodPlanks` for floors and porches,
  `Grass` for lawns, `Glass` (0.4 transparency) only on windows, `Neon` only for lights and signs.
- No realistic textures on palette meshes, except the grass and roof materials named under *Materials* in "Look from M7".

## Lighting

`LightingStyle = Soft`, warm late-afternoon sun (ClockTime 16), slightly lowered exposure and more contrast so pastels do
not wash out. Ambient lifted so shadows stay blue-grey, never black. Light bloom and sun rays, no depth of field. That is the
afternoon; morning (cooler, softer) and dusk (low orange sun, lit windows and lamps) are beside it in
`Shared.Config.TimeOfDay`. Never a dark night: only half a minute passes between dusk and morning. Fixed settings live in
`LightingSystem`. Since 2026-12-30 the day has a stronger, warmer sun, bluer shadows, less haze and a touch more colour. Real lamp lights only near the camera, few on phones.

## Shape language

Rounded, slightly oversized silhouettes: thick trims, chunky door frames, big readable windows,
bevel-like edge strips instead of fine detail. Interactive objects are a little larger than
real scale so they read at distance. Primary shapes first; detail only where the player looks
(truck rear, front doors, job-site porches).

## Characters

Standard Roblox R15 proportions (no custom rigs) so default animations work.
- **Customers:** everyday clothes in pastel palette colours; a gold "!" marker above the head
  when they have something to say.
- **Crew:** blue overalls over an orange shirt; the cap has the role's colour.
- **Pedestrians:** muted everyday colours so they never compete with customers or crew.

## Carrying

How movers hold things follows the guides for real movers (sources below). The numbers are in `Shared.Logic.Handling`; the item's `grip`
in `Shared.Config.Furniture` picks the pose; `Shared.Util.CarryPose` brings the hands there with `IKControl` over the walking animation.

- The load is close to the body, between hip and chest. Big items lean the upper body back against the weight, picking up bends it forward.
- A box is held by opposite corners: one hand low in front, one high at the back. A chair by the rails of its seat.
- Tall pieces lean back against the shoulder, one hand high and one low. Handles are held as handles, palms inwards.
- On the dolly or hand truck both hands are on the grips and the item stands on the tool, the hand truck tilted back.
- An arm reaches 1.73 studs from the shoulder: a grip point further away leaves the hand hanging in the air.
- Crew and players use the same poses. The server owns the place of the item, each client draws the arms.

Sources: hse.gov.uk (good handling technique), ccohs.ca (compact loads; pushing), Museum of London (handling furniture),
familyhandyman.com and lugg.com (moving a dresser).

## UI

Since 2026-12-31 every screen is part of a moving company (before that: `SHOP_AND_UI_PLAN.md`). It lives in `client/UI/Widgets.luau`; windows come from
`client/UI/Window.luau`. No screen sets its own colours or fonts.

- **Type:** big titles (in capitals) and money in *Luckiest Guy* (`Widgets.loud`; the owner's choice of 2026-12-31, not for small text);
  small titles, buttons and other numbers in *Fredoka One*; all white or coloured with a navy outline; longer text in *Builder Sans* (Medium / Bold / ExtraBold).
  12 px or more. Small text lies on a plain card, or on the faint pattern of a panel.
- **The idea:** a window is the open back of a moving truck: roof lamps, the blue door rolled up under the header, a red and white bumper, your money on the licence plate.
  Inside is cardboard (`kraft`) with paper on it (`Widgets.card`): jobs are work orders on clipboards, things to buy are shipping labels, the base is a blueprint
  with the real next building on it, trucks stand in a bay with a data sheet. Progress is always a road with a truck on it (`Widgets.road`).
- **On paper** text is dark ink without an outline (`Widgets.heading`, `ink*` colours: 4.5 to 1 or better); white with an outline is for buttons, tiles and coloured bands.
- **Surfaces:** 3 px navy outline (18, 22, 46) and a hard navy edge below, no soft shadows. The stitched
  moving-blanket pattern (`Widgets.pattern`) is behind goods in the shop; labels like GOAL are strips of packing tape (`Widgets.tape`).
- **Buttons:** `Widgets.button`: glossy, light upper and dark lower edge. Hover grows 4%, a press turns the shine over (never shrink: presses on the edge got lost), click sound.
  Green = go and buy, orange = shop and main action, blue = company and navigation, purple = crew, red = close and abandon, grey = not now.
- **Colours:** `Widgets.COLORS` is the list; the table above is the brand (trucks, uniforms).
- **Icons:** names in `Shared.Config.Icons`, pictures made by `assets/blender/ui/icons.py`. Without an uploaded picture the emoji of that name shows.
  Emojis stay for the furniture kinds and small marks: 📦 box, ⭐ XP, 🗺️ district, 🔒 locked, ✅ done.
- **Motion:** windows pop in (0.25 s); numbers count up; messages slide in below the top buttons, above an open window. Nothing loops except attention pulses.
- **One place per message:** the goal card gives its place to the job card while a job runs. Job hints are a place and a key: "Back of the truck: press E."
- **Red "!":** on Jobs without a job, on Company when the goal is bought there. On the daily roll when it is ready. Never on the shop, and the shop never opens by itself.
- **Layout:** six tiles and the daily roll on the left (a wide button under the tiles), Jobs and Base on top, money and level bottom left, goal or job card on the right.
  Pages of a window are on a rail on its left, cards stand in two columns (`Widgets.columns`).
  Touch screens: tiles in two rows of four right under Roblox's top bar, money and level top right. They end at 39% of the height, because Roblox's thumbstick takes the
  left 40% of the width and the lower two thirds. The put-down button is left of the jump button (70 px wide, 25 from the side and 20 from the bottom
  on screens up to 500 px high; 120 px, 50 and 90 on others: Roblox's own numbers).
- **Way to a job:** gold arrows on the road (`UI/RouteTrail.luau`), only the next 280 studs, from taking the job until 70 studs before the place.
  Phones (short side up to 620 px, `Widgets.isCompact`) get their own sizes in `Widgets.onLayout`: text 12 px or more, buttons 42 px or more.
  Windows on phones start under Roblox's top bar (`CoreUISafeInsets`): its row of buttons is wider for players with voice chat.
  Studio's edit view leaves out that bar (58 high) and the jump button: keep both places free.
- **Looks for sale:** round shapes must face outwards (Roblox does not draw the back of a face, Blender does). The stage in the shop shows the
  player's own truck or character; a name plate shows there only while plates or titles are being tried.

### Big moments (2026-12-30)

What makes them Moving Empire's own: everything is a thing from a moving company. Pictures: `assets/blender/ui/brand.py`, ids in
`Icons.PICTURES`; scenes: `UI/Reveal.luau` (words, badge, tags) in front of `UI/Stage.luau` (the 3D stage), `LoadingController`.

- **A real stage, not a picture:** the player's own truck with its paint and logo, real light and shadow, and a camera that comes closer with
  every knock and falls back when the door opens. A truck that was just bought is the prize itself: it swings round into the light.
- **Rhythm:** arrive, knock (one lamp per rank), a moment of silence, then everything at once: flash, boxes past the camera, confetti, title letter by letter.
- **The crowned box** is the mascot: a taped moving box with a face, gloves, blue boots and a gold crown. It cheers at wins and gives a thumbs up on the job slip.
- **The back of a truck** is where every reward comes from: blue roll-up door with the news painted on it, six lamps in the rank colours, the counter
  below the news. The loading screen is the same door, closed; it rolls up when the game is ready.
- **Rank badges:** one per rank with the level on a plaque; higher ranks get a crown, wings and gold.
- **New things** hang as shipping tags. **Job pay** is a clipboard slip with a DELIVERED stamp, and XP is a road on which the truck drives to the next badge.
- What flies out of the truck is moving boxes, with paper confetti around them; on the job slip it is tape rolls, keys, coins, notes and stars.

## Detail and optimisation standards

| Asset | Triangle budget | Collision |
|---|---|---|
| Prop | < 1,500 | Box or none (CanCollide off for decoration) |
| Furniture | < 1,000 | Box |
| Vehicle body (one truck per player) | < 11,000 | None (physics stays on the template parts) |
| Building | < 8,000 | Box / Hull |

- Furniture and boxes get a soft contact shadow on each client (`ContactShadowController`); new indoor furniture needs nothing extra.
- Decoration is anchored, `CanTouch` and `CanQuery` off, `CastShadow` off for small props.
- NPCs: capped counts (per client: 10 walkers and 8 people at benches, tables and playgrounds, or 6 and 4 on touch screens; client-side only), no per-frame raycasts.
- Nothing may block roads, sidewalks kept clear for trucks, driveways or drop-off pads.
