# M8: new roads, a bigger city, and no repeated houses

Status: **approved by the owner on 2026-12-22.** Step 1 (grey roads) is done in the local copy `citytest.rbxl`: the
owner drove it and approved the feel. Step 2 (no-repeat rule and all 54 job places)
is done and passed a two-player test on 2026-12-22. Step 3 (first 14 homes) is built and passed a two-player test on
2026-12-22; the owner's own verdict on the homes is still open. The live map is unchanged.

![Map](m8_city_map.png)

## Why

The owner wants the roads rebuilt, the city expanded, and players not moving for the same house over and over. Today
`PropertySystem.reserve` picks at random and remembers nothing: with four Residential houses, one job in four starts at the
house the last one did.

## Goals

- Each district has its own street pattern on two shared avenues. The city covers about twice today's area.
- 30 homes, all different designs (6 today), and 24 other job sites (6 pickups and 5 drop-offs today).
- For a player on their own, a home comes back about 10 Residential jobs later (at the earliest 7), as pickup or drop-off; an
  Estate about 14 Estate jobs later (at the earliest 9); a shop, office or industrial site about 4 jobs of its type later (at
  the earliest 2).
- The depot, HQ, trucks, prices and saved progress stay. Pay per job stays close to today's.

Not in M8: traffic, new trucks, new UI, and new building designs outside Residential and the Estates.
It fails if two homes look alike, a truck gets stuck, or a new player's first job gets longer or harder.

## Approaches

1. **Streets shaped by district (chosen by the owner).** Different patterns, a few curves, buildings still line up.
2. Fully winding roads. Least like a grid, but buildings fit badly and it is the slowest to build.
3. The old grid with new widths. Quickest, still looks like a grid.

For repeats: more homes alone still repeat at random, and a memory alone runs out with four homes. Both are needed.

## Which house comes next

- Every home can be a pickup **or** a drop-off. The same goes for every shop, office and industrial site in its district.
- The game takes a free place this player has never seen. Once they have seen them all, it takes one of the two they have gone
  longest without seeing, at random. (Changed after the two-player test: always taking the oldest replayed the same trips in
  the same order. Drawing from two cuts that to about 1 trip in 8 for homes and 1 in 4 for the other sites.)
- Pickup and drop-off are at least 150 studs apart.
- A pickup belongs to one player. Two players may share a drop-off, as today, but never one that is somebody's pickup.
- The list of recent places is saved with the player, so rejoining does not reset it. This adds one small field to the saved
  profile with a default of empty; nothing existing changes.
- A new player's first Starter Move keeps a fixed, short route near the depot. Later ones follow the rule.
- If every place is busy the player gets today's "try again" message.
- Other players shorten the gap, because their places are taken (table below).

The rule is in `Server.Logic.HouseReservations`; `PropertySystem` applies it to the map. The game's own code, picking places on
the new map with everyone on one job type (soonest return, then usual, in jobs):

| Players | Homes | Estates | Shops, offices, industrial |
| --- | --- | --- | --- |
| 1 | 9, 10 | 9, 12 | 2, 4 |
| 4 | 7, 10 | 6, 11 | 1, 3 |
| 8 | 5, 10 | 3, 12 | 1, 1; about 1 request in 5 finds no free place |

Over 6,000 jobs alone, the soonest was 7 for homes and 9 for Estates.

## Roads

1 stud = 1 foot. Widths are kerb to kerb. Sidewalks: 12 on avenues and streets, 8 on home streets, none on alleys. Every
drivable surface stays at 0.1; the sidewalks are raised to 0.9 (row 4e below) and trucks pass through them. Turning circles have a 34-stud radius. Coordinates are (x, z) along the centre line.

| Road | Class | Route | Bend radius |
| --- | --- | --- | --- |
| Depot Avenue | Avenue (56) | (-480,-30) → (510,-30) | – |
| Grand Avenue | Avenue (56) | (250,-640) → (250,225) | – |
| Grand Avenue South | Avenue (56) | (250,365) → (250,480) | – |
| South Avenue | Avenue (56) | (-480,480) → (510,480) | – |
| Maple Street | Home street (32) | (0,-30) → (0,-290) | – |
| Cedar & Elm Court | Home street (32) | (-150,-175) → (150,-175) | – |
| Orchard Drive | Home street (32) | (250,-290) → (-250,-290) → (-250,-30) | 70 |
| Park Loop | Home street (32) | (-120,-290) → (-120,-470) → (120,-470) → (120,-290) | 60 |
| Lake Street | Home street (32) | (0,-470) → (0,-640) | – |
| Lake Drive | Home street (32) | (250,-640) → (-230,-640) | – |
| Lake Loop | Home street (32) | (-160,-640) → (-160,-840) → (120,-840) → (120,-640) | 60 |
| Summit Drive | Home street (32) | (-250,-150) → (-820,-150) → (-820,-560) → (-610,-560) | 90 |
| Hill Drive | Home street (32) | (-610,-560) → (-400,-560) → (-400,-150) | 90 |
| Hilltop Court | Home street (32) | (-400,-355) → (-660,-355) | – |
| Market Street | Street (40) | (250,-240) → (380,-240) → (380,-30) | 60 |
| Harbor Street | Street (40) | (250,-440) → (510,-440) → (510,-30) | 70 |
| Harbor Street South | Street (40) | (510,-30) → (510,480) | – |
| Bay Street | Street (40) | (510,-240) → (700,-240) → (700,295) → (510,295) | 70 |
| Shop Alley | Alley (16) | (445,-440) → (445,-30) | – |
| Union Street | Street (40) | (-480,115) → (700,115) | – |
| City Square | Street (40) | (250,225) → (320,225) → (320,365) → (180,365) → (180,225) → (250,225) | 35 |
| Bank Street | Street (40) | (320,295) → (510,295) | – |
| Theater Street | Street (40) | (180,295) → (50,295) → (50,480) | 60 |
| Freight Road | Street (40) | (-480,-30) → (-480,480) | – |
| Rail Road | Street (40) | (-480,115) → (-740,115) → (-740,480) → (-480,480) | 70 |
| Foundry Street | Street (40) | (-160,115) → (-160,480) | – |
| Loading Lane | Alley (16) | (-320,115) → (-320,480) | – |

Turning circles: (-150, -175), (150, -175), (-660, -355), (-230, -640).

## Homes

| Home | Type | Centre | Lot |
| --- | --- | --- | --- |
| Cedar 1 | Starter | -57, -110 | 60 × 74 |
| Elm 1 | Family | 57, -110 | 60 × 74 |
| Cedar 2 | Starter | -128, -101 | 70 × 54 |
| Elm 2 | Family | 128, -101 | 70 × 54 |
| Cedar 3 | Starter | -57, -232 | 60 × 60 |
| Elm 3 | Family | 57, -232 | 60 × 60 |
| Cedar 4 | Starter | -128, -241 | 70 × 44 |
| Elm 4 | Family | 128, -241 | 70 × 44 |
| Park 1 | Modern | -175, -350 | 60 × 60 |
| Park 2 | Modern | -175, -420 | 60 × 60 |
| Park 3 | Apartments | 174, -350 | 60 × 60 |
| Park 4 | Apartments | 174, -420 | 60 × 60 |
| Lake 1 | Starter | -122, -586 | 60 × 56 |
| Lake 2 | Starter | -58, -586 | 60 × 56 |
| Lake 3 | Family | 58, -586 | 60 × 56 |
| Lake 4 | Family | 122, -586 | 60 × 56 |
| Lake 5 | Modern | -215, -790 | 60 × 60 |
| Lake 6 | Modern | -55, -896 | 64 × 60 |
| Lake 7 | Modern | 20, -896 | 64 × 60 |
| Lake 8 | Apartments | 175, -740 | 60 × 64 |
| Estate 1 | Estate | -331, -235 | 88 × 76 |
| Estate 2 | Estate | -475, -210 | 88 × 70 |
| Estate 3 | Estate | -570, -210 | 88 × 70 |
| Estate 4 | Estate | -665, -210 | 88 × 70 |
| Estate 5 | Estate | -475, -292 | 88 × 76 |
| Estate 6 | Estate | -570, -292 | 88 × 76 |
| Estate 7 | Estate | -475, -418 | 88 × 76 |
| Estate 8 | Estate | -570, -418 | 88 × 76 |
| Estate 9 | Estate | -565, -497 | 88 × 74 |
| Estate 10 | Estate | -660, -497 | 88 × 74 |

## Other job sites

| Site | District | Kerbside position |
| --- | --- | --- |
| Market Row | Commercial | 320, -240 |
| Corner Bakery | Commercial | 380, -115 |
| Toy Shop | Commercial | 350, -440 |
| Harbor Storefront | Commercial | 510, -335 |
| Book Nook | Commercial | 600, -240 |
| Bike Shop | Commercial | 700, -120 |
| Music Store | Commercial | 700, 10 |
| Garden Shop | Commercial | 510, -135 |
| City Tower | Downtown | 250, 422 |
| Harbor Offices | Downtown | 510, 205 |
| Tech Hub | Downtown | 390, 480 |
| Grand Theater | Downtown | 50, 400 |
| City Bank | Downtown | 415, 295 |
| Law Offices | Downtown | 605, 115 |
| News Studio | Downtown | 600, 295 |
| Design Loft | Downtown | 145, 480 |
| Department Store | Downtown | 250, 545 |
| Empire Offices | Downtown | 250, 697 |
| Skyline Hotel | Downtown | 250, 857 |
| Brick Lofts | Downtown | 146, 640 |
| Radio House | Downtown | 403, 640 |
| Art Studios | Downtown | 145, 800 |
| Daily Paper | Downtown | 364, 800 |
| Riverside Club | Downtown | 359, 960 |
| North Warehouse | Industrial | -160, 215 |
| Freight Yard | Industrial | -480, 215 |
| Logistics Center | Industrial | -240, 480 |
| Rail Depot | Industrial | -740, 300 |
| Cold Storage | Industrial | -600, 115 |
| Lumber Yard | Industrial | -600, 480 |
| Tool Works | Industrial | -160, 380 |
| Glass Works | Industrial | -400, 115 |

## What it touches

- New `Shared/Config/CityLayout.luau` holds the tables above. The builders in `tools/city/`, `JobSiteSystem` and the pedestrian
  scan read it, so coordinates exist once.
- `Workspace.District` keeps its shape for `World/District.luau`. A site becomes both a Property and a Destination.
- The baseplate grows from 1,300 to 2,000 studs (limit 2,048).
- Distance pay: `payPerStud` is scaled so the average job pays what it does now (first estimate: Neighborhood 0.18, Family 0.22,
  Shop 0.55, Office 0.49, Appliance 0.44, Estate 0.38). Recalculated from the finished map.
- 30 furnished homes are too heavy to load at once. Interiors load only when a player is near, and distant homes show a simple
  shell.

## Order of work

Each step ends with something the owner can look at. All of it happens in a local copy; the live place changes only at step 5.

1. **Grey roads:** `CityLayout`, the road builder, plain blocks for lots. Test-drive with the smallest and largest truck.
2. **No-repeat rule** and the new job sites, with unit tests and a two-player test.
3. **Homes, first 14:** the courts, the park homes and two Estates. The two M7 houses are the first two.
4. **Homes, last 16:** the lake and the other Estates. A lot without a finished home is a garden and is never offered.
5. **Switch over:** backup, move the live place to the new city, pay check, low-end phone at 30 fps. See "Switch over" below.

## Checked so far, on paper

Every road is reachable from the depot. No lot overlaps a road, a turning circle or another lot. Every lot is within 14 studs of
a sidewalk. Every kerbside site is at least 45 studs from a junction. The picking rule was simulated for 1, 4 and 8 players.

Driven on a Local Server (2026-12-22): the owner drove the starter homes, the lake and Grand Avenue. Scripted Heavy Haulers drove
the estates loop (89 s) and City Square to Theater Street (70 s). Nobody got stuck, and there were no resets or errors. The
Heavy Hauler's body swung up to 6 studs over the kerb on a tight right turn (Summit Drive into Orchard Drive). Sidewalks are
flush, so it drives on; keep lights, signs and trees at least 8 studs back from every junction corner.

Not checked: the rest of the south and east streets with a real truck, the size of each finished house on its lot, frame rate.

## The first 14 homes

`assets/blender/homes/homes.py` holds the designs (one function per lot) and stops when two are too alike. It writes the meshes
to `assets/blender/export/m7/homes/` and each home's layout to `tools/city/homes/<lot>.json`; `tools/city/BuildHome.luau` places
both. An unfinished lot becomes a garden and is not a job place.

| Lot | Design | Lot | Design |
| --- | --- | --- | --- |
| Cedar 1 | M7 cottage | Elm 1 | M7 family house |
| Cedar 2 | Red barn with a silo | Elm 2 | Victorian, round tower, wraparound porch |
| Cedar 3 | Brick bungalow, pyramid roof | Elm 3 | Formal brick, portico, roof railing |
| Cedar 4 | Mid-century, low gable, block screen | Elm 4 | Timber-framed, carriage garage |
| Park 1 | Stacked boxes, roof terrace | Park 3 | Brick walk-up, fire escape, water tank |
| Park 2 | Courtyard house with a pool | Park 4 | Tower with curved balconies, roof garden |
| Estate 1 | Manor with giant columns and two wings | Estate 2 | Villa with bell tower and arcade |

Checked in Studio (2026-12-22, edit mode): every job that fits each home was set up (38 jobs, 262 pieces), and a path exists from
every piece to the street with the boxes still in place. This found one fault, box spots closing off the living room of Cedar 3;
the spots moved, and the design check now counts boxes as obstacles. Roads: 9,198 truck positions, no problems. 245 unit tests
pass.

Known: carried items do not collide, so some beds and sofas pass through a wall corner on the way out (listed as `CLIPS` by
`homes.py`; jobs take the other pieces first). At Park 2 a third crew member stands in a garden pier.

Played on a Local Server (2026-12-22, two scripted players walking and carrying for real; the truck was moved between lots by
script, not driven): Estate 1 to Cedar 4 (17 pieces), Elm 3 to Park 3, Park 4 to Cedar 2, Cedar 3 to Park 4. All 47 pieces were
carried out, loaded and delivered, and each job paid once. A player walked into all 14 homes and back out, and upstairs in the six
with a staircase. No game errors, nothing left behind. New homes came first until the player had seen them all. 58 to 60 fps at the
new streets on the owner's PC.

That test found three faults, now fixed:

- Indoors the camera ended up outside, looking at the wall (39 of 112 views). `BuildHome` now makes walls and floors block the
  camera; the 7 views left are narrow strips beside windows and doors, which Roblox looks past.
- Grey studs covered the ground around every home: a Rojo sync puts the base plate back level with the district ground. The builder
  now hides the base plate.
- Home names piled up in the sky. They now show within 80 studs (work sites keep 180).

Not checked: pieces carried down the stairs (these jobs only used ground-floor furniture), a phone, interiors that load only when
near.

## The last 16 homes

In `lake.py` and `estates.py`, next to `homes.py`. All 30 lots now have a home, and the design check passes over all of them.

| Lot | Design | Lot | Design |
| --- | --- | --- | --- |
| Lake 1 | A-frame cabin | Lake 5 | Four barrel vaults |
| Lake 2 | Lighthouse keeper's cottage | Lake 6 | Glass pavilion, butterfly roof |
| Lake 3 | Two-storey log cabin | Lake 7 | Shipping containers with a deck |
| Lake 4 | Twin canal houses, stepped gables | Lake 8 | Stepped terrace apartments |
| Estate 3 | Chateau, two round turrets | Estate 7 | Villa with a domed glasshouse |
| Estate 4 | Japanese house, koi garden | Estate 8 | Prairie house, wide low roofs |
| Estate 5 | Castle with a moat | Estate 9 | Storybook palace, swirling dome |
| Estate 6 | Wave-shaped roof, pool | Estate 10 | Art deco, like an ocean liner |

Checked in Studio (2026-12-22, edit mode): `tools/city/CheckHomeJobs.luau` sets up every job that fits each of the 30 homes
(70 jobs, 550 pieces) and walks a player-sized box to each piece: all can be reached. Roads: 9,198 truck positions, no problems.
245 unit tests pass.

Played by two test players (2026-12-22): a walk through all 16 homes, then four full jobs, each paid once, no server errors, nothing
left behind. Pieces upstairs were carried down in the log cabin, the villa and Park 1. Trucks were placed, not driven.

| Job | Pieces | Paid |
| --- | --- | --- |
| Estate 7 to Lake 7 | 17 | $4,255 |
| Lake 3 to Lake 7 | 10 | $1,230 |
| Estate 10 to Lake 3 | 17 | $4,302 |
| Park 1 to Lake 3 | 10 | $1,276 |

On the development computer, five of the new streets ran at 59 to 61 frames a second, up to 400,000 triangles in view.

Faults found and fixed:

- `rojo build` leaves out the base plate's height, so in a fresh copy it stood 10 studs above the roads, unseen but solid.
  `BuildCityRoads.luau` now sets it.
- Furniture or boxes in the way: the dining chairs in Estate 7, boxes at the foot of the stairs in Lake 3 and Park 1, a box corner in
  Cedar 2. The bathtub in Lake 3 also moved, for more room at the bedroom door. Only layouts changed, so nothing needed a new upload.

Known: eleven box places have a way in that fits a player but is narrow (Cedar 3, Estate 4, Estate 9, Lake 7, Park 4). At Estate 3 the
second crew member stands in a hedge. Estate 7 is the heaviest home, about 35,000 triangles. In 5 of 84 indoor camera spots the
camera ends up behind a wall. Two trucks at one drop-off must park side by side: a truck outside the delivery area cannot deliver.

## Switch over

Started 2026-12-22. **The live place has not been changed.** The steps are in `M8_LIVE_SWITCH.md` (2026-12-24); below is the history.

- Backup: `backups/live-map-2026-12-22.rbxm` holds the live city, district, spawn, base plate, asset library and lighting (2,713
  objects; its checksum matches the live window).
- **Gap found:** the new city has roads and homes only. The Commercial, Downtown and Industrial districts have no buildings, there are
  no street lights, trees or pedestrians, and the depot is plain blocks. The live city has all of these, so switching now would
  take them away.
- The owner chose to fill the districts first (2026-12-22). `tools/city/DressCity.luau` puts one building at each of the 24 work
  sites, 26 more along the streets and 3 at the depot, plus lights, traffic lights, trees and benches; every design stands once
  (21 from the M7 look test, 32 new ones in `assets/blender/city/city.py`). Uploaded with the owner's yes the same day.
  Checked in edit mode: roads 9,198 truck positions with no problems, 550 home pieces all reachable, no loading bay blocked, 245 unit
  tests pass. Pedestrians walk 117 runs from `ScanPedestrianRuns.luau` (`Pedestrians.M8_RUNS`), used only on the M8 map.
- Two-player test of the filled city (2026-12-22, trucks moved by script, not driven): three jobs, 45 pieces, each paid once, no game
  errors, nothing left behind. Pedestrians: 10 near the player, all walking, none on a road or inside anything in 400 samples.

| Job | Pieces | Paid |
| --- | --- | --- |
| Toy Shop to Music Store (shop) | 9 | $1,414 |
| News Studio to Grand Theater (office) | 16 | $2,102 |
| North Warehouse to Glass Works (appliances) | 20 | $2,744 |

- Frame rate on the owner's PC, with a server, two players and two editors open: 49 to 60 at nine places. The graphics card needs about
  1 ms a frame.
- **Probably too heavy for a phone as it is (not measured on one):** the widest view draws 857,000 triangles; the phone test in M7 went up to 352,000. Homes are
  490,000 of it. Hiding furniture in homes over 200 studs away takes that view to 640,000 and the others to 290,000 to 500,000. The copy has
  no streaming; the live place loads 1,024 studs. Next: streaming at about 400 to 500 studs with distance models (planned in
  `VISUAL_ROADMAP.md`), before the switch and the low-end phone test.
- Lightened in the copy (2026-12-22): streaming on, target radius 400 (`tools/city/copy.project.json`), roads and ground always loaded,
  each player's own truck always loaded for them, and distance models (SLIM) set on 226 models: home shells, buildings and groups of trees.
  Edit-mode checks and 245 unit tests pass. Two-player test (2026-12-22, trucks moved by script, not driven): four jobs, 52 pieces, each paid once
  (Corner Bakery to Bike Shop $1,300, Park 4 to Cedar 2 $1,299, Grand Theater to City Bank $1,990, Estate 7 to Park 3 $4,211). In each job
  the player left for the far side of the city and came back: the items unloaded, came back with one prompt each, and the player's own
  truck stayed loaded. A jump to an unloaded place took up to 3 seconds. No game errors, nothing left behind.

| View | Triangles before | Triangles now |
| --- | --- | --- |
| Widest (west edge) | 857,000 | 213,000 |
| Rail Depot | 613,000 | 133,000 |
| Grand Avenue | 417,000 | 198,000 |
| Homes | 380,000 | 254,000 |
| Estates | 498,000 | 460,000 |

- Still open: the Estates are above the 352,000 the M7 phone test reached. Frame rate was not measured this time, because Windows held both
  test windows at 17 fps in the background.
- Roblox makes the SLIM models in its cloud, so `citytest.rbxl` cannot show them: there, homes and buildings past the loaded area are
  simply missing. How they look and what they cost can only be checked in a place saved to Roblox with Team Create on.
- Phone test: `cityphone.rbxl` (the copy plus the city tour in `tools/looktest/PhoneTest.client.luau`) was published to the private "Look Test Phone"
  place as version 5 on 2026-12-22, with the owner's yes, also for letting that place use the uploaded models. Not run on a phone yet.
  Team Create was then turned on (owner's yes) and it was published again as version 7. Not yet seen: whether the SLIM models were made.
  On 2026-12-23 the city with the new look, downtown and city life was published there as version 13 (owner's yes, also for the assets it uses): place still
  private, all 1,963 meshes and textures load. The tour has three new stops, among them the heaviest views on the PC: Start (816k triangles) and Downtown (520k).
  "rain" behind a row means a shower was on.
- **Phone run passed (2026-12-23, version 13, dry, one run; model not recorded, same 832 x 440 screen as the M7 runs): 60 fps on average in all 12 views.** Memory 1,019 MB.
  The heaviest views: Start 601k triangles and 322 draw calls, Estates 569k, Downtown 555k, City Square 426k, West edge 422k. The slowest 1% of frames
  ran at 51 to 57 fps, except West edge (42), and Start (25) with the only stutter: one frame of 57 ms. Open: a low-end phone, and a run in rain.
  On 2026-12-24 the cartoon city (`citytest-cartoon.rbxl` plus the tour) was published there as version 15, with the owner's yes, also for access to the
  12 packs and the colour sheet: place still private, all 1,736 models and textures and 17 sounds load from that place in Studio.
- **Phone run of the cartoon city passed (2026-12-24, version 15, dry, one run, same 832 x 440 screen): 60 fps on average in all 12 views**, slowest 1% of frames
  51 to 57 fps, no stutters, memory 995 MB. Heaviest views: Start 658k triangles and 370 draw calls, Downtown 553k, Estates 542k, City Square 447k.
  Open: a low-end phone, and a run in rain.
  To see it in Studio: Visualization Options (gear above the viewport) > SLIM tint > TranscoderStatus (green = made, red = failed).
- At the switch, set by hand on the live Workspace (scripts cannot): `StreamingTargetRadius` 400, and on Lighting `LightingStyle` Realistic (since the new city look) with `PrioritizeLightingQuality` off. Its other streaming settings already match.
- Pay, from the finished map. Rates that keep the average distance pay the same as today. Not in `Contracts.luau` yet: the live map uses
  that file, so they change together with the map.

| Job | Average trip, old | Average trip, new | Rate now | New rate |
| --- | --- | --- | --- | --- |
| Neighborhood | 165 | 398 | 0.4 | 0.17 |
| Family | 165 | 398 | 0.5 | 0.21 |
| Shop | 300 | 292 | 0.5 | 0.5 |
| Office | 259 | 403 | 0.6 | 0.385 |
| Appliance | 256 | 372 | 0.6 | 0.41 |
| Estate | 287 | 610 | 0.8 | 0.38 |

## Calls made for the owner to check

- 20 Residential homes and 10 Estates; 8 shops, 8 industrial sites and 16 places Downtown (8 until 2026-12-23).
- Shops, offices and industrial sites get the same no-repeat rule, although the request was about houses.
- Recent places are saved between sessions.

## Look and feel requests (owner, 2026-12-22)

In the owner's order. Everything below stays inside the rules above: no repeated buildings, sidewalks and bays clear for trucks,
30 fps on a phone.

| # | Piece | State |
| --- | --- | --- |
| 1 | HUD: one first-job card, smaller right corner, short job text | Done; not yet played in a two-player test |
| 2 | Warm afternoon light, haze and colour grade | Done in `LightingSystem` (`Soft`); not yet measured on a phone |
| 3 | Contact shadows under furniture and boxes; tape, labels and room tags on boxes; blanket and runner on the front path | Done, no uploads needed (`ContactShadowController`, `Furniture` `labels`, `PropertySystem` `layOutProps`); not yet played in a two-player test or measured on a phone. Trims, porches, chimneys and shutters are already on the new homes |
| 4a | Done 2026-12-22 in `citytest.rbxl` (`DressCity`, `BuildCityRoads`): crossings, 71 parked cars, 11 bus stops, hydrants, stop signs, 24 road name signs, cafe tables, 239 stretches of hedge or fence | Uploaded models only. In Edit: 9,198 truck positions clear, 550 home pieces reachable as before, pedestrian runs unchanged, 249 unit tests. Adds about 40,000 to 87,000 triangles to a view with the whole city loaded (measured before the Estates got hedges in place of fences). Not played or run on a phone |
| 4b | Done 2026-12-22 in `citytest.rbxl`: "Maple Park" inside Park Loop (gazebo, pond, playground, picnic tables), a gas station on Depot Avenue, 34 hills and a water tower round the map | Models in `assets/blender/city/park.py` (`Park.glb`, uploaded), placed by `tools/city/DressPark.luau`. The hills are always loaded, and an invisible wall in each closes the map. In Edit: 9,198 truck positions clear, 550 home pieces reachable as before, pedestrian runs unchanged, 249 unit tests. Not played or run on a phone |
| 4c | Moving traffic: done 2026-12-22 in `citytest.rbxl`. Up to 10 cars near each player (6 on touch screens), working traffic lights with a pole for every direction | `TrafficController`, `Shared.Logic.TrafficLogic`, `Shared.Config.Traffic`; lanes and lights are in `CityLayout`. Client-side, no uploads. Simulated 3 × 10 minutes with 40 cars: none touched, every lane used, 4 cars gave up waiting. In Edit with a stand-in player: cars stop for people and trucks, and one that a truck hits fades away. Not played or run on a phone |
| 4d | Done 2026-12-22 in `citytest.rbxl`: up to 8 people near each player (4 on touch screens) sit on benches, chat, wait for the bus, picnic and play; two walkers have a dog on a leash, and walkers also use the park paths | `SpotController` (who may use which piece: `Pedestrians.SPOTS`), `DogController`, `Pedestrians.PARK_RUNS`; client-side, no uploads. Touch screens get 6 walkers instead of 10, so the total stays 10. Tried in Edit with a stand-in player; not yet played in a two-player test or measured on a phone |
| 4e | Done 2026-12-22 in `citytest.rbxl`: raised sidewalks with a grey kerb stone (0.8 above the road) and paving lines, sloped down at driveways, loading bays, the depot and the gas station; textured grass; tiles or shingles on the 27 home roofs that have them | `tools/city/BuildSidewalks.luau`, `CityLayout.SIDEWALK_TOP`, `Server.World.CollisionGroups` (trucks drive through the kerbs: their flat base stops at any step), `BuildHome` (roofs). Roofs of shops, offices and work sites: 64 thin covers in the material of the real roof type, `assets/blender/city/roofs.py` (pack `Roofs`), placed by `BuildHome.roofs`. City Tower's bay moved 6 studs, off a traffic light. About 5,000 more simple parts; the paving lines unload far away. Checked in Edit only; not yet played in a two-player test or measured on a phone |
| 5 | Done 2026-12-22 in `citytest.rbxl`: carried items lift and sway by size, dust where they are put down, a pulsing glow on the truck's back when the next step is there, a chime with the item's share of the pay, falling leaves and flocks of birds | `MotionController`, `AmbientController`, `FeedbackController` (`popShare`), `Handling.sway`; no uploads (the chime is the delivery sound played faster). The pay itself still comes once, at the end of the job. Tried in Edit with stand-ins on all five trucks; not played or run on a phone |
| 6 | Done 2026-12-22 in `citytest.rbxl`: morning (5 min), afternoon (7 min, the owner's values), dusk (5 min) and a short night of about half a minute, about 20 minutes in all. House windows, street lamps with light cones, and the headlights of moving cars come on by themselves at dusk | `Shared.Config.TimeOfDay`, `Shared.Logic.DayCycle`, `DayController`; client-side from the server clock, so all players see the same. Only the nearest 10 lamps are real lights (3 on touch screens). Painted shop windows glow through the pack `Lit.glb` (`assets/blender/city/lit.py`, 80 meshes, 11,730 triangles, uploaded). Not played or run on a phone |
| 7 | Trucks, furniture and boxes in the city materials: done 2026-12-22 in `citytest.rbxl`. Truck bodies got real lettering, wheels, arches, window seals, grilles, side guards and a lined cargo box; boxes got torn tape, hand holes, a shipping label and arrows; the wardrobe, filing cabinet, office crate and fragile box have their own model now | `Fleet.glb`, `Furniture.glb`, `Equipment.glb` in `assets/blender/export/m7/`. Uploaded with the owner's yes. All sizes are unchanged. Trucks went from about 1,700 to 3,700 triangles to 6,300 to 10,800 each. Checked in Edit only; not driven, not run on a phone |
| 8 | Environment upgrade: done 2026-12-22 in `citytest.rbxl`. Yards and garages at the homes, paved Downtown with gardens, City Square, works yards, planted avenues, a lake, softer hills and distant mountains | See `docs/M8_ENVIRONMENT_UPGRADE.md`. `Yards.glb`, `Park.glb` and `Furniture.glb` uploaded with the owner's yes. Checked in Edit only |
| 9 | City life: done 2026-12-23 in `citytest.rbxl`. Wind, bending plants, smoke, fountain, fire, rain, sound by neighbourhood, pigeons, waving walkers | See `docs/CITY_LIFE.md`, with task steps for the next layer. Checked in Edit only |
