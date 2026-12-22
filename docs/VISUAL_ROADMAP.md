# Moving Empire: visual architecture proposal and roadmap

Status: **M7 done (Dec 22, 2026): look approved by the owner, 53 to 60 fps on the owner's phone. The low-end phone test moved to M8.** M8 onwards is a
proposal. Owner's rule from the approval: **every house and building must be a different design.**

Goal: a stylized, cartoon American city that looks designed. Layouts and proportions are believable; shapes are
rounded, colourful and polished. It is not photoreal, and not a set of plain Roblox boxes.

## 1. Where the game is today

Measured in the Studio edit place on Dec 21, 2026.

| Area | Today | Gap against the brief |
| --- | --- | --- |
| City layout | One grid, about 1,120 × 1,120 studs, four quadrants. Every road is the same 24-stud, two-lane road | No road hierarchy, parking lanes, alleys or plazas. Residential blocks have houses around the edge and an empty lawn in the middle |
| Buildings | 14 placed building meshes plus the HQ (690–2,900 triangles each). All are closed shells | Too few shapes, flat walls, hard edges, repeated rows |
| Job houses | 6 walk-in houses, all single-storey, built from plain Parts | They look plainer than the mesh houses beside them. No stairs, garages, second storeys, luxury homes, apartments or townhouses |
| Other job sites | Shops, offices, warehouses and estates are kerbside zones | No interiors to move furniture out of |
| Props and greenery | 14 street prop types; 79 trees and 1 bush in the whole city | Streets read as empty |
| Vehicles | 4 company bodies, each **one welded mesh** with the wheels baked in | Wheels cannot turn or steer, doors cannot open, no suspension, no working lights |
| Vehicle sound | Engine start, engine loop, air brake, reverse beep | No idle layer or shutdown; only the driver hears them |
| UI | Shared `Widgets` kit, consistent colours, emoji icons | No vehicle previews, custom icons or richer layouts. Touch and gamepad are untested |
| Rewards | Banner, particles, money count-up | No tiers, showcases or unlock scenes |
| City life | Up to 10 pedestrians per player, on sidewalks only. Job customers and crew | No traffic, parked cars, shop visitors, park life or construction |
| Performance | StreamingEnabled is on, but the target radius (1,024) loads nearly the whole city. No building uses distance models. City buildings and props total about 383,000 triangles | There is triangle budget to spend. The live city has never been measured on a phone; the M7 corner has (section 5.1) |

**Main conclusion:** the art direction is right, but the assets are too simple and the world is too uniform. Three
structural limits block the brief, so they come first: one-piece vehicles, Part-built job houses, and a city layout
whose coordinates are copied into several scripts.

## 2. What to take from the reference images

| Reference | Take | Do not copy |
| --- | --- | --- |
| Street view | Dense street walls, saturated facades, chunky trees, parked and moving cars, rooftop detail, people at every depth | Its characters, murals and logos |
| Living room | Rounded edges, warm wood, one accent colour, small props on every surface, soft window light | Its plush characters |
| Aerial city | Varied roof shapes and heights, coloured roofs, greenery between buildings, clear district silhouettes | Its exact buildings |

All assets stay original: built from our own Blender kit, or from a source with a licence that allows it.

## 3. City standards

**1 stud = 1 foot.** A character is a little over 5 studs tall, today's 12-stud lanes match real 12-foot lanes, and
the trucks already have real box-truck proportions.

| Element | Standard (studs) | Note |
| --- | --- | --- |
| Traffic lane | 12 | Real size; the widest truck body is about 9 |
| Residential street | 2 lanes + parking on one side: 32 | |
| Commercial street | 2 lanes + parking on both sides: 40 | |
| Avenue | 4 lanes + median: 56 | Main routes for large trucks |
| Alley or service lane | 16 | Behind shops and warehouses, for loading |
| Corner radius | 15 minimum, 30 on truck routes | The Heavy Hauler turns in about 29 at 12 studs/s |
| Sidewalk | 8 residential, 12 commercial and downtown | **Flush with the road at 0.1** (see below) |
| Parking space | 9 × 18; truck bay 14 × 36 | |
| Driveway | 12 single, 20 double | |
| Storey height | 12 (10 clear minimum) | Taller than real, for the camera |
| Interior door | 6 × 8.5 clear | Wider than real: carried furniture must fit |
| Hallway | 7 clear minimum | |
| Stairs | 7 wide, 8 × 8 landings, shallow slope | Must pass the furniture test in section 4 |
| Garage door | 10 × 9 single, 18 × 9 double | |

Two deliberate exceptions to real dimensions:

- **Doors, halls, stairs and ceilings are oversized** so the camera and a carried sofa fit.
- **Kerbs are painted and bevelled, not raised.** The truck chassis stops dead at any lip, so every drivable surface
  stays at 0.1.

## 4. Technical architecture

### 4.1 City layout becomes data

One new module, `Shared/Config/CityLayout.luau`, holds road segments (with a class), intersections, lots, districts and
lane paths. Everything else reads it: the Studio builders in `tools/city/`, pedestrian routes, traffic, parking and job
sites. Today the same avenue and street coordinates are copied into three builder scripts.

Kept as is: `Workspace.District` stays the gameplay contract that `World/District.luau` reads, and `Workspace.City` stays
decoration. The map size and four quadrants also stay. Premium Estates gets a real neighbourhood, and the bare edge of
the map gets a skyline and hills.

### 4.2 Buildings and houses

- **Kit in Blender, merged on export.** `me_kit.py` gains rounded edges, smooth shading and modules: walls, windows, doors,
  roofs, porches, stairs, garages, trims and rooftop units. A house exports as a few meshes (exterior, roof, one interior
  per storey), and doors and windows stay shared so they draw together.
- **Floor plans stay data.** One house spec generates both the invisible box collision and the measurements for the mesh, so
  walls you see and walls you hit cannot drift apart.
- **No two houses or buildings are the same design**, and a new colour does not count. Buildings come from a table of
  designs whose export stops when two are too alike (`buildings.py`); each house has its own floor plan.
- **Colour comes from tinted parts:** paint, roof tiles and lenses are separate untextured meshes that take a `Color`.
- **Split each job house into `Shell` and `Interior`.** Jobs hide and show decor at runtime, and Roblox's distance models
  (SLIM) do not support models that change. The shell can use SLIM; the interior cannot.
- **Furniture test.** A new automatic check moves each item's box from every item spot to the front door. A house that fails
  is not shipped.

| Category | Storeys | Planned count | Used for |
| --- | --- | --- | --- |
| Starter home | 1 | 4 (replace today's look) | Starter, Neighborhood |
| Traditional family home | 2 | 3 | Neighborhood, Family |
| Modern two-storey | 2 | 2 | Family |
| Luxury property | 2 + garage | 2 | Estate |
| Apartment and townhouse | Ground floor or walk-up | 3 | Neighborhood, Family |
| Shop, office, warehouse interior | 1 | 1 each | Shop, Office, Appliance jobs |

### 4.3 Vehicles

Physics does not change. The server still checks speed and access, and the hidden chassis still drives. Only the visible
body changes:

- **Split each truck** into body, wheels, cab doors, cargo door and light lenses.
- **One `Sprung` part, joined to the chassis, carries the body and the cargo.** Moving that one joint gives roll, pitch and
  suspension. Cargo is welded straight to the chassis today, so without this change boxes would poke through a leaning body.
- **Each client animates the trucks it can see,** using their replicated movement: wheel spin, steering angle, body lean,
  brake and reverse lights. This adds no network traffic. Only the cargo door and engine state are server attributes.
- **Load matters:** a full truck sits lower and leans more. This is visual only at first.
- **Sound moves onto the truck** so nearby players hear it: start, idle, load, braking, shutdown.
- **Branding:** company colour and name on the body. Player-entered names must go through Roblox text filtering.
- Handling differences between classes stay in `Shared/Config/Vehicles.luau`, which already has them.

Civilian cars (sedan, taxi, pickup, van, bus) reuse the same wheels and animation code.

### 4.4 UI

- Keep `Widgets.luau` as the single source and extend it: icon atlas instead of emoji, tabs, cards, 3D preview frame,
  progress steps, focus states.
- Screens in order: HUD and job tracker, contract board, truck dealership (rotating 3D preview, stats compared with your
  current truck), company dashboard, equipment, crew, notifications.
- New input uses Roblox's Input Action System, so keyboard, touch and gamepad share one handler.
- Every screen must pass at phone, tablet, desktop and TV sizes, using only a thumb and only a gamepad.

### 4.5 Rewards

One client module, `RewardController`, driven by events the server already sends. It never grants anything.

| Tier | Examples | Presentation |
| --- | --- | --- |
| 1 Routine | Equipment, small purchases | Toast, sound, under 1 s, never blocks play |
| 2 Good | Job paid | Counting money and XP, short burst |
| 3 Big | Level up, new truck | Full reveal, truck showcase, 3–5 s, skippable |
| 4 Landmark | New district | Camera flight over the district, skippable |

### 4.6 City life

All ambient life is **client-side**, like today's pedestrians: the server pays nothing and players see different background
traffic.

- Traffic follows lane paths from `CityLayout`, obeys signals, and stops for players and trucks. It never pushes a truck.
- Pedestrians gain activities: enter a shop, sit, talk, walk a dog, use the park.
- Parked cars leave and arrive. Rival and company moving trucks drive past.
- Set pieces: construction site, road crew, rooftop smoke, flags, birds, distant plane.
- Every group has a cap per quality level and turns off first when a device struggles.

### 4.7 Performance rules

These are starting targets. Section 5.1 has the first measurements; three runs on one phone are there too, but a low-end phone has still to confirm them.

| Item | Target |
| --- | --- |
| Frame rate | 30+ fps on a low-end phone, 60 on desktop |
| Building | 5,000–12,000 triangles; no single mesh over 15,000 (Roblox's limit is 20,000) |
| Truck, all pieces | 10,000 triangles; civilian car 3,000 |
| Furniture / prop | 1,500 / 1,000 |
| Different meshes in the city | 250 at most (68 today) |
| Moving ambient objects per client | Phone 8 cars + 8 people; desktop 20 + 25 |
| Textures | Shared palettes, one icon atlas, no detailed material maps |

- Streaming target radius drops from 1,024 to roughly 400–500, once distance models cover the gap.
- SLIM is set per block, not per prop. It only works in a **cloud-saved** place with Team Create on.
- 761 city meshes use default collision. Most are decoration and move to box or none.

## 5. Milestones

Size is relative effort. Each milestone ends with a playable build, clean checks, a two-player test and your approval.

| # | Milestone | Contains | Done when | Depends on | Size |
| --- | --- | --- | --- | --- | --- |
| **M7** | Standards and look test | Phone baseline, style guide update, lighting choice, rounded kit. **One finished street corner:** a two-storey house, a shop, a truck with turning wheels, trees, people | You approve the look, and it meets the frame target on a real phone | Launch checks (section 7) | M |
| **M8** | City plan and house kit | `CityLayout` data, grey-box of all roads, five house categories, furniture test, Residential rebuilt | All residential jobs play in the new houses, two-storey included, and Residential holds 30 fps on a low-end phone | M7 | XL |
| **M9** | Vehicles | Split bodies for all five trucks, animation, lights, doors, sound, branding, dealership models | Every truck steers, leans and lights correctly for the driver and for a second player | M7 | L |
| **M10** | Interface | Icons, HUD, contract board, dealership, dashboard, equipment, touch and gamepad | Every screen passes on phone, desktop and gamepad | M9 for truck previews | L |
| **M11** | City life | Traffic, parking, pedestrian activities, set pieces, quality caps | Ten minutes of play without blocked trucks or a frame drop below target | M8 roads, M9 wheels | L |
| **M12** | Rewards | Four reward tiers, showcases, district flights | Each milestone shows once, can be skipped, and works on phone | M9, M10 | M |
| **M13** | District variety | Commercial, Downtown, Industrial and Premium rebuilt, with walk-in job sites | No house or building design appears twice in the city; final performance pass | M8, M11 | XL |

This follows your priority order. The one adjustment: **all roads are laid out as a grey-box in M8**, because traffic,
parking and job sites depend on them. District dressing still comes last.

### 5.1 M7 results (2026-12-21)

The corner is in `looktest.rbxl`; how to rebuild it is in `tools/looktest/README.md`.

| Question | Answer |
| --- | --- |
| Can our own Blender kit reach the look? | Yes, approved by the owner on 2026-12-21 |
| Is every house and building different? | Yes: 21 building designs and 2 houses, none placed twice |
| Triangles | House 22,700 in 8 meshes, a third of it interior; cottage 10,200. Buildings 2,100 to 14,300, 5,000 on average. Truck 5,400 plus 572 per wheel, sedan 1,700 plus 572 per wheel, tree 1,284 |
| Cost of the finished corner | 355,000 triangles and 159 draw calls in the widest view measured, 128 different meshes (Studio, desktop). Different designs cost draw calls: it was 105 with repeated shops |
| Lighting style | Realistic. Same draw calls as Soft; outdoors nearly the same, indoors the lamps work |
| Do stairs work with furniture? | Yes. Sofa, dresser, bookshelf, desk, fridge, washing machine and dining table all reach the street, in both houses. In the two-storey house three items must wait for others to leave first |
| What does not fit | An assembled bed (5.8 × 8) and a mattress on its side. A bed frame taken apart (1.5 × 3.6 × 8) does |
| Frame rate on a phone (three runs, 2026-12-22, model not recorded, 832 × 440 screen units) | **60 fps in every view in the last run**, 53 to 58 in the first two (widest view: 352,000 triangles, 161 draw calls). Memory 902 to 999 MB. The first two runs had short stutters in every view (slowest 1% at 7 to 18 fps); the third, on the same street with the same people, had one frame of 57 ms. So the street does not cause them every time; what did is not known. **Still needed, in M8:** a low-end phone |

What this changes for later milestones:

- **Triangles are the first limit.** Unique buildings also add draw calls, so watch both on the phone. One corner costs as much as the whole city today, so M8 needs distance
  models and must not load interiors that nobody is near.
- **M8:** beds either come apart, or upstairs landings get wider than 6.7 studs. Carried items must tilt with the stairs;
  today they are held level.
- **M9:** `VehicleRig.luau` is the starting point. It costs about 0.04 ms per vehicle per frame on this PC.

### Asset list

| Group | New assets | Milestone |
| --- | --- | --- |
| Architecture kit | About 60 modules | M7–M8 |
| Houses and walk-in sites | 14 homes, 3 business interiors | M8, M13 |
| City buildings | One design per building on the map; 21 exist from M7 | M8, M13 |
| Trucks | 5 split bodies, shared wheels and doors | M7, M9 |
| Civilian vehicles | 6–8 | M9–M11 |
| Furniture and decor | 14 existing pieces remade, about 25 new small items | M8 |
| Greenery and street props | About 30 | M7, M8, M13 |
| Icons | About 40 | M10 |
| Sounds | About 20 | M9–M12 |

## 6. Risks

| Risk | What we do |
| --- | --- |
| Script-built Blender models may not reach the reference quality | M7 tests exactly this on one corner. If it falls short, choose an artist or a licensed asset pack **before** building the city |
| Phone performance is unknown | Measure first in M7; set budgets from the result |
| Moving roads breaks jobs, spawns, pedestrian routes and pay (pay includes distance) | One layout source, a world check for every job site, and a pay review in M8 |
| The place file is the only copy of the map | Build the new city in a copy; keep dated backups; keep builders in source |
| Stairs make carrying awkward | Prototype one staircase in M7 with a sofa before designing two-storey plans |
| Saved profiles | No change planned to saved data, apart from branding, which needs one migration step |

## 7. Decisions for the owner

1. **When does the public launch happen?** It was planned for Dec 21. The last recorded published version (8) predates M3–M6,
   and the launch checks for multiplayer, saving, phone and gamepad are still open. *Recommendation:* stay private, finish
   those checks first, then decide on launch after M7 shows the new look.
2. **Rebuild the roads, or decorate the current grid?** *Recommendation:* rebuild. Uniform roads are the main reason the
   city looks generated. Decorating is cheaper but keeps that problem.
3. **Who makes the assets?** *Recommendation:* our own Blender kit through M7, then decide from the result.
4. **May the place be saved to the Roblox cloud with Team Create?** SLIM needs it, and it is currently ruled out.
   *Recommendation:* allow it for a private test place. Without it, distant buildings disappear or cost full detail.

## 8. Requirement check

| Brief section | Covered in |
| --- | --- |
| 1 City and map | 3, 4.1, M8, M13 |
| 2 Architecture and houses | 3, 4.2, M7, M8 |
| 3 Vehicles | 4.3, M7, M9 |
| 4 UI and UX | 4.4, M10 |
| 5 Unlocks and rewards | 4.5, M12 |
| 6 City activity | 4.6, M11 |
| 7 Performance | 4.7, every milestone |
| 8 Priorities | 5 |
| Cartoon art direction | 2, 3, M7 style guide update |

Style guide points to settle in M7: it asks for flat shading (this plan uses rounded, smooth edges), and it says "Future"
lighting while the place currently uses the Soft style.
