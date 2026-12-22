# Moving Empire — Visual Style Guide

One look for the UI, vehicles, buildings, characters and props: **bright, chunky, friendly
low-poly**. Readable from a phone at arm's length, never photoreal.

> **New direction (M7 look test, look approved by the owner on 2026-12-21).** The section "Look from M7" below replaces *Materials*,
> *Lighting*, *Shape language* and the budgets as each area is rebuilt (M8–M13). Until then the current city keeps the
> rules further down. Do not mix the two styles on one street.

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
- **Materials:** `SmoothPlastic` and the palette only. Clear glass only where there is a room behind it; other windows are
  opaque with two white reflection streaks.
- **Lighting:** `LightingStyle = Realistic`, ClockTime 13.6, Brightness 2.3, lifted blue-violet shadows, light bloom,
  saturation +0.16. Room lamps hang 3 studs below the ceiling so the ceiling is lit too.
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
- Never mix realistic textures with palette meshes.

## Lighting

Future lighting, late-afternoon sun (ClockTime 14.5), warm sun, cool sky. OutdoorAmbient
lifted so shadows stay blue-grey, never black. Light bloom and sun rays, gentle atmosphere
haze for depth. Shadows on.

## Shape language

Rounded, slightly oversized silhouettes: thick trims, chunky door frames, big readable windows,
bevel-like edge strips instead of fine detail. Interactive objects are a little larger than
real scale so they read at distance. Primary shapes first; detail only where the player looks
(truck rear, front doors, job-site porches).

## Characters

Standard Roblox R15 proportions (no custom rigs) so default animations work.
- **Customers:** everyday clothes in pastel palette colours; a gold "!" marker above the head
  when they have something to say.
- **Crew:** brand-navy shirt, orange safety vest stripe, navy cap. Role colour on the cap
  badge: Packer orange, Driver blue, Dispatcher gold.
- **Pedestrians:** muted everyday colours so they never compete with customers or crew.

## UI

- **Type:** headings and numbers in *Fredoka One*; body in *Builder Sans* (Medium / Bold /
  ExtraBold). Minimum 12 pt, body 14–16 pt.
- **Panels:** deep navy, 12 px corners, 2 px stroke navy outline, subtle top-light gradient.
- **Cards:** card navy, 10 px corners, 1 px light stroke; locked cards desaturated with a lock.
- **Buttons:** solid colour with a top-light gradient and a darker 2 px outline, 10 px corners.
  Hover grows 4%, press shrinks to 95%, click sound. Primary = orange, positive = green,
  navigation = blue, destructive = red.
- **Chips:** pill-shaped tags for district, tier, difficulty and cargo.
- **Icons:** one emoji set, used consistently: 💵 money, ⭐ level/XP, 🚚 truck, 📦 box,
  🗄️ crate, 🥚 fragile, 👷 crew, 🧰 equipment, 🗺️ district, 🏢 company, 🔒 locked, 🎯 goal.
- **Motion:** windows pop in (scale 0.9 → 1, back-out, 0.25 s); numbers count up; toasts
  slide in from the top. Nothing loops except attention pulses.
- **Layout:** stats top-right, active job left, actions bottom-centre (thumb reach on phones).
  Every GUI uses `Widgets.autoScale` (0.6–1 by screen height).

## Detail and optimisation standards

| Asset | Triangle budget | Collision |
|---|---|---|
| Prop | < 1,500 | Box or none (CanCollide off for decoration) |
| Furniture | < 1,000 | Box |
| Vehicle body | < 6,000 | None (physics stays on the template parts) |
| Building | < 8,000 | Box / Hull |

- Decoration is anchored, `CanTouch` and `CanQuery` off, `CastShadow` off for small props.
- NPCs: capped counts (pedestrians ≤ 10 per client, client-side only), no per-frame raycasts.
- Nothing may block roads, sidewalks kept clear for trucks, driveways or drop-off pads.
