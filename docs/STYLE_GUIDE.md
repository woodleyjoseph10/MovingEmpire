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
- Old lanterns downtown and on the estates, tall street lights elsewhere, all charcoal. Small street things stand within 2.6 studs of the kerb or
  behind the buildings, never on the road.
- Budget: at most about 360k triangles in view within the 400 studs a player has loaded (658k ran at 60 fps on the test phone on 2026-12-24; a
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
| Deep navy (panel) | 18, 28, 52 | UI panels (8% transparent) |
| Card navy | 30, 44, 78 | Cards and rows inside panels |
| Stroke navy | 8, 14, 30 | Panel and card outlines |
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
`LightingSystem`. Real lamp lights only near the camera, few on phones.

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

## UI

- **Type:** headings and numbers in *Fredoka One*; body in *Builder Sans* (Medium / Bold /
  ExtraBold). Minimum 12 pt, body 14–16 pt.
- **Panels:** deep navy, 12 px corners, 2 px stroke navy outline, 1 px light inner edge, soft shadow, subtle top-light gradient.
- **Cards:** card navy, 10 px corners, 1 px light stroke; locked cards desaturated with a lock.
- **Buttons:** solid colour with a top-light gradient and a darker 2 px outline, 10 px corners.
  Hover grows 4%, press shrinks to 95%, click sound. Primary = orange, positive = green,
  navigation = blue, destructive = red.
- **Chips:** pill-shaped tags for district, tier, difficulty and cargo.
- **Icons:** one emoji set, used consistently: 💵 money, ⭐ level/XP, 🚚 truck, 📦 box,
  🗄️ crate, 🥚 fragile, 👷 crew, 🧰 equipment, 🗺️ district, 🏢 company, 🔒 locked, 🎯 goal.
- **Motion:** windows pop in (scale 0.9 → 1, back-out, 0.25 s); numbers count up; toasts
  slide in from the top. Nothing loops except attention pulses.
- **One place per message:** the first job and its bonus show on the job card only; the goal card starts with the next goal.
  Status lines with nothing to say ("everything unlocked") are hidden. Job hints are a place and a key: "Back of the truck: press E."
- **Layout:** stats top-right, active job left, actions bottom-centre (thumb reach on phones).
  Every GUI uses `Widgets.autoScale` (0.6–1 by screen height).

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
