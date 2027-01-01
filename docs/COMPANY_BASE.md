# Company base: your trucks, your office, your yard

Written 2026-12-24. **Status: design approved by the owner on 2026-12-24 ("Yes, own lots"). Pieces 1 to 5 are done; piece 6 is published as version 118 (2026-12-25) and the owner's live check is good. The design is finished.**

## Why

The owner's words after the first live run: "once the job was completed the truck just disappeared. This kinda removes the purpose of building a
moving company so make the actual office building and truck depot expandable, upgradable and tangible." Money has to turn into something you can see,
walk into and show to others.

## What we decided

| # | Decision | Whose |
| --- | --- | --- |
| 1 | The truck stays after a job. You keep driving it and can take the next job from anywhere. A free "Return to base" button brings you and the empty truck home | Owner approved |
| 2 | Every player gets one of six company lots on Depot Avenue, with the company's name on the sign, for as long as they are in the server | Owner approved |
| 3 | Upgrades are bought at a sign on the lot or in the Company menu, and everyone in the server sees them | Owner approved |
| 4 | Office: small walk-in office, bigger office, two floors, headquarters with the giant box. It gives more crew places and better pay | Owner approved |
| 5 | Truck yard: 2 bays, up to 5, then a garage. It gives room to buy more trucks | Owner approved |
| 6 | Every truck you own is parked in the yard, the crew works there, and the equipment you bought stands on shelves | Owner approved |
| 7 | Nobody loses anything: money, trucks and crew stay, and a company gets enough bays for the trucks it already owns | Owner approved |
| 8 | No copies: each lot has its own building design (the owner's rule) | Owner approved |

**Not part of this:** moving or choosing your lot, decorating it piece by piece, visitors using your base, new trucks, going public.

**It has failed if** a player's truck or purchase disappears, someone else can drive or empty your trucks, or the city drops below 60 fps on the owner's phone.

## Approaches

| Way | For | Against |
| --- | --- | --- |
| **Own lots (chosen)** | Everyone sees your company grow next to theirs | Most building work; the depot block is rebuilt |
| One shared depot | Little work | You would only see your own upgrades; nobody sees yours |

## What was measured (`citytest-base.rbxl`, a copy of the released file)

- The block between Depot Avenue and Union Street is free from x -448 to 210 and z 12 to 83: **658 x 71 studs**, so six lots of about 108 x 71. Only HQ, the depot office,
  the fleet garage, the gas station, trees and fences stand in it. No job place reaches into it.
- The longest truck body is about 30 studs long and 9 wide (Heavy Hauler), so five bays of 11 studs fit beside an office of about 40.

## Order of work

Each piece is tested with two players in Studio before the next one. The live game changes only with the owner's yes for a new version.

- [x] **Piece 1. The truck stays.** Below. Done 2026-12-24: 293 unit tests and two two-player runs pass. In the repo and `citytest-base.rbxl` only, not in the live game.
- [x] **Piece 2. Six plain lots.** Done 2026-12-24, tested with two players. Data in `CityLayout` (`LOTS`), the lots in `tools/city`, a server system that hands them out, name signs, trucks and players start on their own
  lot. Old depot buildings leave. Pass: six lots reachable with the biggest truck (`CheckCityRoads`), two players never get the same one.
- [x] **Piece 3. Upgrades.** Done 2026-12-25, tested with two players. `Shared/Config/Base.luau` (steps, level, price, effect), rules in `Logic/Business`, profile section `base` (additive, repaired by `Schema`), purchase through
  `BusinessSystem`, tab in the Company menu, sign on the lot. Prices follow the M3 rule: 4 to 10 jobs of the tier where a step unlocks. Plain shapes stand in for the buildings.
- [x] **Piece 4. The buildings.** Done 2026-12-25 (two-player test below). Six designs with four office steps and a yard each, from Blender. Look first: the owner approves lot 1 before the other five. Uploading needs its own yes.
- [x] **Piece 5. Life on the lot.** Parked trucks you own (anchored, no physics), crew at work, equipment on shelves, a desk that opens the Company menu.
- [x] **Piece 6. Phone test and release**, each with its own yes. Done 2026-12-25: version 118.

## Piece 1: the truck stays

**What changes for the player**
- The truck is waiting at the depot when you join, before you take a job.
- After a job (or after abandoning one) nothing moves: you and the truck stay where you are, and the board shows the next jobs.
- "Return to base" is on the job board while you have no job. It takes you and the truck home.
- Trucks are switched at the base. A truck bought on the road waits there until you select it.
- The truck leaves with its owner.

**How**

| File | Change |
| --- | --- |
| `Server/Systems/FleetSystem.luau` (new) | One truck per player: `ensure(player): (Truck?, string?)`, `isHome(player): boolean`, `returnToBase(player)`. Spawns when the profile is ready, swaps when the selection changes, removes it when the player leaves |
| `VehicleSystem` | `spawnTruck` no longer needs a job; `setContract(truck, id?)`, `configure(truck, cargo, speed)`, `sendToBay(truck)` |
| `ContractSystem` | Borrows the truck for the job instead of making and deleting it; `ReturnToBase` action, refused during a job |
| `CargoSystem.clear` | Also resets what the truck shows, because the truck is still there |
| `PropertySystem` | A new job avoids places where somebody else's truck is parked, while others are free |
| `BusinessSystem` | Trucks are selected only when the current one is home and free |
| `WorldInvariants` | One truck per player; a truck without a job is empty |
| `ContractController` | The button |

**Must hold** (each one is a test)
1. Join: one truck, no job, no violations. Leave: the truck is gone.
2. Job done: same truck, same place, empty, still drivable; the next job uses it.
3. Abandon with a loaded truck: the pieces go, the truck stays.
4. Return to base while driving: player and truck are home, the seat is free, driving works again. Refused during a job.
5. Another player still cannot drive or empty the truck when it has no job.
6. Selecting a truck away from home is refused; at home the old one is replaced by the new one.

**Known limit:** a parked truck is solid, so it can stand in another player's way, as during a job today.

### Two-player test, 2026-12-24

- Passed: one truck each on joining; Starter Move finished and paid once, truck and player stayed; job abandoned with two boxes loaded; "Return to base" refused during a job; Box Truck and City Van
  bought and switched, refused away from home; truck gone when its player left. No errors, no violations.
- **Found: another player could stay in your driver's seat** (older than this piece). Roblox was still attaching the seat weld when the server removed it, so the player stayed, and
  moving them dragged the truck. Now the seat ignores touches (only the prompt seats anyone) and anyone else is thrown out a moment later.
- **Found: "Return to base" while driving left the player behind.** Their device still held them in the seat for about 0.2 seconds and undid the move. Now the move waits half a second and is checked.
- **Found: no "Return to base" after abandoning the very first job.** Now it shows.
- **Second run, same day: all passed.** The three fixes hold (the seat was tried by bumping, by the prompt and by forcing it from the other player's device). A second job taken away from the
  base uses the same truck. A new job avoids a home where someone else's truck is parked, and offers it again once the truck is gone. No errors, warnings or violations.

## Piece 2: six plain lots

**What changes for the player**
- You start on your own lot, between the office and your truck. The sign over the gate has your company's name; without one it says "<your name>'s Moving Co.". Free lots belong to companies of the city since 2026-12-30 (`docs/RETENTION.md`); before, they said "FREE LOT".
- You come back to that lot after "Return to base", after a respawn, and when your truck falls out of the world. "At the base" means: on your own lot.
- Lots are handed out in the order of `CityLayout.LOT_ORDER`, the shortest first drive first (`docs/RETENTION.md`). You keep yours until you leave.
- The first job of a new company is the one with the shortest drive from its lot.
- HQ, the depot office and the fleet garage are gone (their models stay in the library). The gas station moved to Union Street, opposite the lots.

**How**

| File | Change |
| --- | --- |
| `CityLayout.LOTS` | Six lots of 106 x 72, 3 studs apart |
| `tools/city/BuildCityRoads.luau` (`buildCompanyLot`) | Yard, office plot of 40 x 50 with a plain block of 30 x 20, five bays of 10.7 x 37, gate with the sign, steel fence |
| `Server/Systems/LotSystem.luau` (new) | `get(player): Lot?` hands out a lot on the first call, `isAt(player, position)`; the lot is free again when the player leaves |
| `World/District.getLots` | Replaces `getTruckSpawns` and `getReturnPoint`. A map with the old `Depot` counts as one lot that everybody shares |
| `FleetSystem`, `VehicleSystem`, `SpawnSystem`, `ContractSystem` | Use the player's own lot; every truck remembers the bays of its own lot |

**Checked in `citytest-lots.rbxl` (Edit):** 294 unit tests pass; the biggest truck gets out of all 30 bays and round into the lane as tight as it can turn, touching nothing
(`CheckCityRoads`, which now does this too); every job piece can still be reached. The gate is wider than the bays on the left because the rear of a long truck swings out there.

**Two-player test (2026-12-24, Local Server): passed, nothing had to be fixed.**
- Player 1 got Lot 1 and Player 2 Lot 2, each with their name on the sign, their truck in the first bay and a first job near their lot.
- Starter truck and Heavy Hauler driven out of the first bay with the keys; one full Starter Move, paid once ($300 and the $150 bonus), the truck stayed.
- Buying and switching trucks works on the own lot and is refused on the neighbour's ("Return to base to switch trucks.").
- "Return to base" from the driver's seat on the neighbour's lot, and a respawn, both lead to the own lot. A truck that fell out of the world came back to the second bay, because the first was taken.
- Player 2 left in the middle of a job: truck, items and house were released and the sign says "FREE LOT".
- 294 unit tests pass on the server; no violations or unexpected errors.

**Not tested:** a new player getting a lot that somebody left (only the unit tests of the reservation book cover it), six players at once, phone and gamepad.

## Piece 4: the buildings

Made with `assets/blender/base/lots.py` (checks and pictures); one file per lot (`lot1.py` to `lot6.py`), shared parts in `basekit.py`.

**Lot 1 (look approved by the owner on 2026-12-25):** the brand's own colours. The first little orange office is never torn down:
each step is built onto it in white and blue, and the box on the roof grows from 4 to 13 studs.

| Step | What stands there | Inside |
| --- | --- | --- |
| Small Office | Orange gable house, lean-to full of boxes | One room |
| Bigger Office | White wing with a shop window | One large room |
| Two-Floor Office | Two floors behind, a terrace with a sunshade on the wing, side door to the yard | Both floors, with stairs; the terrace too |
| Headquarters | Three floors, a glass hall over two floors, orange fin, flag, giant open box | Two floors and the hall; the third is closed |
| Truck Garage | Five blue and white barrel vaults, tools and tyres on the back wall | Open front |

**Lots 2 to 6 (look approved by the owner on 2026-12-25, "Approve all five").** Every step is built out of the one before (its roof may give way to an upper floor), and the landmark grows with it.

| Lot | Style | What grows | Headquarters | Truck Garage |
| --- | --- | --- | --- | --- |
| 2 | Brick mill, stepped gable, sawtooth roofs, black steel windows | Water tower | Brick block with the tank on its roof | Five sawteeth with glass |
| 3 | Teal ribbed steel in yellow frames | Tower crane that holds the box | White glass top floor with a terrace, showroom | Yellow trusses, travelling crane |
| 4 | Purple pavilions under red and white striped tents | Hot-air balloon that carries the box | Big top on three floors, second tent beside it | Ten striped tents with flags |
| 5 | 1950s space age: zigzag roof, slanted posts, mosaic | Leaning sign with a star | Stepped block with a flying saucer on a stem | One zigzag roof with stars |
| 6 | Timber boards and grass roofs in an L round a court | A tree, from sapling to giant | Tree house in the crown, bridge to the house | Rolling meadow with skylights |

In every lot steps 1 and 2 have one floor, step 3 has two you can walk through; the third floor, the saucer and the tree house of the headquarters are closed.

The yard steps before the garage add props that are already uploaded behind the office (container, pipes, fuel tank, floodlight, forklift).

- Offices use the kit of the homes (`homes/homekit.py`, category `Office`): walls with collisions, furniture from the library, plan as JSON for `BuildHome`. They stay inside the 40 x 50 plot.
- `lots.py` checks: every desk can be reached from the street, nothing overlaps, no gap in the walls, nothing in the garage below 15 studs over the bays.
- Triangles: step 1 7k to 8k, step 2 8k to 13k, step 3 16k to 22k, headquarters 20k to 27k, garages 6k to 11k (homes in the game: up to 36k).
  Six headquarters with garages are about 190k: measure on the phone in piece 6.
- Uploaded 2026-12-25 (all Approved; ids in `BuildHome.PACKS` and `AssetManifest.json`), from `assets/blender/export/m7/base/`: `Lot1.glb` to `Lot6.glb` (`lots.py -- --lot=N --export`: four offices and the garage; plans go to `tools/city/homes/Lot<n>_Office<step>.json`)
  and `LotDetails.glb` (`city/details.py -- --base --export`: board edges for lot 1, raised bricks for lot 2; the others have their own). No roof rows: these roofs are metal, tent, glass and grass.
- Placed by `BuildCityRoads` (`buildOffice`, `buildYard`): the office through `BuildHome.build` on a lawn, the garage in the colours of the headquarters. Uploads work only through the
  Look Test Phone place: a local file has no upload permission.

**Checked in `citytest-buildings.rbxl` (Edit, 2026-12-25):** 299 unit tests pass; the biggest truck gets out of all 30 bays with every headquarters and garage in place, no problems on 12,174 spots;
every office stays on its plot; first and last step of all lots looked at, one room in the game's morning light.

**Two-player test (2026-12-25, Local Server): passed, nothing had to be fixed.**

- All 24 offices walked by a player: in from the sidewalk, through the rooms, up the stairs, out again. `PathfindingService` gave up in a few rooms (lot 3 stairs, corners of lots 2 and 6); walking straight there works.
- Every step of lots 1 and 2 bought through the remote: paid once each ($99,500), seen by both players. A second click and a skipped step are refused and cost nothing.
  Whoever the new building would trap goes to their own lot; others stay where they are.
- Heavy Hauler driven with the real keys out of lot 1's garage onto the avenue, and back with Return to base. The camera is fine on both floors. No errors, no violations.

**Known, small:** the painted windows of the top floors (headquarters of lots 1 and 2 seen) stay dark at dusk (fixed in piece 5).
On lot 5's upper floor the gap between the two rows of desks is too narrow to walk through; the way around is free.

**Not checked:** speed on a phone (piece 6), driving out of the other five garages by hand (all 30 bays pass `CheckCityRoads`).

## Piece 6: phone test and release

1. **Phone test file** `cityphone-lots.rbxl`: the city built new from the repo, plus the camera tour (`tools/looktest/PhoneTest.client.luau`: the 12 old views and four of the lots) and
   `PhoneLots.server.luau`, which fills all six lots: last steps, five trucks, crew of eight, all equipment each.
2. **Publish to the private "Look Test Phone" place** (its own yes), also for access to the seven lot files and `LotLife.glb`. The owner runs the tour twice: the second visit also shows whether a
   saved company comes back on a real server.
   **Published 2026-12-25 as version 18**, with the owner's yes, also for that access: place still private, all 2,153 models and 21 sounds load in Studio in that place, the live game is
   still version 117.
   **Phone runs 2026-12-25: passed.** Owner's phone, two visits, dry and by day: 60 fps on average in all 16 views both times, no stutters, and the second visit found the saved company.

   | | First visit | Second visit |
   | --- | --- | --- |
   | Slowest 1% of frames | 51 to 57 fps, Depot 44, Estates 47 | 54 to 57 fps |
   | Lots street | 763k triangles, 436 draw calls | 750k, 440 |
   | Lots back (heaviest) | 837k, 459 | 817k, 459 |
   | Memory | 1,057 MB | 929 MB |

   The view "Start" showed almost nothing (68k): its camera spot is on the office plot of lot 5 now. It is out of the tour; the two lot views cover that street.
   Not measured: rain, dusk, other real players in the server, a weaker phone.
3. **Pass:** 60 fps on average in every view on the owner's phone (the rule of this design), no company lost between the two visits.
4. **Release** (its own yes): release file without the two test scripts, checks, two-player test, then publish over the live game the way `M8_LIVE_SWITCH.md` did it. The way back is version 117.
   - [x] **File** (2026-12-25): `release-base.rbxl`, the city built new from the game code of commit `cad7f62`, without the test scripts. Exact copy: `backups/release-base-cad7f62-2026-12-25.rbxl` (sha256 `6114f901…`).
   - [x] **Checks:** 302 of 302 unit tests; 12,174 road spots, 0 problems; 550 jobs with the known 11 tight squeezes; 62 job places, 6 lots. All settings a script can read equal those of the file
     published as version 117 (chat, respawn, zoom, jump, lighting; streaming radius 400).
   - [x] **Saves** (read in the code, not tried on a real server): a company from version 117 starts with the small office and a bay for every truck it owns. Going back to 117 loses nothing: it leaves the base steps alone.
   - [x] **Two-player test** in this file (2026-12-25, Local Server): passed, nothing had to be fixed, no errors or warnings on the server.
     - Both players got their own lot and truck and took a job with the real buttons; player 1 drove out of the gate with real keys. Loading and unloading went through the game's own requests, both to the same home; each was paid once ($300 + $150 first-job bonus) and both trucks stayed.
     - All office and yard steps, five trucks, equipment and eight crew bought: each charged once (also with three requests at once); full yard, skipped step and swapping during a job are refused.
     - The other player cannot take your boxes, unload or drive your truck, or use your sign and desk. The Heavy Hauler leaves the full yard past the crew member at the gate.
     - Player 2 left in the middle of a job: job, boxes, truck, crew and lot released, player 1's job went on. Player 1's company was the same after a save and load (Studio's stand-in storage).
     - Trucks were moved across town by script, not driven the whole way.
   - [x] **Publish** (2026-12-25, 8:50 PM, with the owner's yes): **version 118** is the published version, made from a byte-for-byte copy of `release-base.rbxl`; access to the lot models granted.
     Checked afterwards on Roblox: still private, max players 6, same devices. All 2,153 models and 21 sounds load for this game. Studio's log has 160 refused requests to `publish/v1/Scripts`, as with version 117.
     While a Local Server test runs, its Studio window hides Publish As: publish from a second window. The way back is version 117.
   - [x] **After it:** the owner checked the live game. Asked whether money, level and trucks came back and whether the truck stayed after a job: "Yes, all good".
     Not confirmed one by one: leaving and joining again, and buying an upgrade in the live game.

## Piece 5: life on the lot

| What | How | Where |
| --- | --- | --- |
| Parked trucks | Every truck you own except the one you drive stands in a bay beside it: the body and one solid box, anchored. Choosing another truck swaps them. Only trucks in the first bay can be driven | `FleetSystem.park`, `VehicleSystem.buildParked` |
| Equipment | A rack with a small roof stands behind the office from the start, empty. What you buy appears on it | `LotLifeSystem`; the rack is `EquipmentRack` on the lot (`BuildCityRoads`) |
| Crew | Everyone you hired: a dispatcher sits at the reception desk, movers and packers hold a box, a driver waits at the trucks. During a job the first three, dispatchers left out, are at the job instead | `LotLifeSystem`, places in `Shared.Logic.CrewPlaces` |
| Desk | E at the reception desk opens the Company menu on its first page, for the owner only | `BuildCityRoads` (tag `UpgradePrompt`), `CompanyController` |

Rules: nothing here is saved or sent to clients by itself, it only shows what the profile already says. Whoever stands where a truck is parked goes home, as with a new building. Nothing blocks a bay's way out.
New meshes (rack, straps, route planner, toolbox, organizer, padding, lit panes for the offices) come in one file, `LotLife.glb`; uploading it needs its own yes.
Left out: crew who walk around, getting into a parked truck to switch to it.

State 2026-12-25: code, unit test, rack and equipment models and lit panes are made; the bay check now parks the biggest truck in every other bay.
`LotLife.glb` is uploaded (approved) and the city is built with it in `citytest-lotlife.rbxl`: 302 unit tests pass, `CheckCityRoads` 12,174 spots with 0 problems, 550 jobs reachable.

**Two-player test 2026-12-25: passed.** All five trucks and yard steps bought in turn: the other trucks stand in the next bays, a swap changes both, no swap during a job or away from the
base, and a player in a bay that fills goes to their own lot. The Heavy Hauler was driven out of the full garage with the real keys. All eight pieces of equipment appear as they are bought.
A full crew of eight stands in place, the first three go to a job and come back; hiring and firing in quick succession leaves exactly the roster. The dispatcher follows the desk when the office grows
(all 24 offices checked by position). The desk opens the menu for the owner only. The top-floor windows of both headquarters seen glow at dusk. A player who leaves takes everything along; no errors, no violations.
Changed after it: one crew place stood in front of the UPGRADES sign and is now at the gate (checked on the map of all six lots, not seen in play).

A save and reload in the running test left everything as it was, once each.

Speed on a phone and joining with a saved company: checked in piece 6.

## The building unpacks itself (2026-12-31)

A new step of the base arrives as a giant moving box: it drops on the lot, shakes, bursts open, and the building flies out piece by piece, from the
ground up. The owner gets a camera flight around it with the name of the step and what it gives; everybody else within 450 studs sees it on the lot.

| File | What it does |
| --- | --- |
| `UI/Unpack.luau` | The box and the flying pieces. They are copies; the real building stands there all the time and is only hidden on this client |
| `Controllers/BaseController.luau` | Plays it for others when `LotSystem` sets `Built` (`"<track>:<step>"`) on the lot; the floating READY TO BUILD parcel over your own sign while you can pay the next step |
| `UI/Reveal.luau` `build` | The owner's camera flight and words. A lot that is not loaded on the client gets the truck-door scene instead |
| `LotSystem` `plan` | Puts the next office and yard into `PlayerGui.BasePlans`, so the Base page can show the real thing on its blueprint |

## Piece 3: upgrades

| Office | Level | Price | Gives (in total) |
| --- | --- | --- | --- |
| Small Office | 1 | free | |
| Bigger Office | 4 | $5,000 | 1 more crew place, pay +5% |
| Two-Floor Office | 8 | $14,000 | 2 more crew places, pay +10% |
| Headquarters | 13 | $35,000 | 3 more crew places, pay +15% |

| Truck yard | Level | Price | Gives (in total) |
| --- | --- | --- | --- |
| Two-Bay Yard | 1 | free | Room for 2 trucks |
| Three-Bay Yard | 2 | $1,500 | Room for 3 trucks |
| Four-Bay Yard | 5 | $5,000 | Room for 4 trucks |
| Five-Bay Yard | 8 | $9,000 | Room for 5 trucks |
| Truck Garage | 14 | $30,000 | Room for 5 trucks, truck speed +5% |

**What changes for the player**
- The "UPGRADES" sign on your own lot, or the new Base tab in the Company menu, shows the next step of the office and the yard and builds it at once. Everyone sees it.
- A truck needs a free bay in the yard. With a full yard the Fleet tab leads to the Base tab.
- A company from before this piece starts with the small office and a yard with a bay for every truck it owns.
- When you leave, the lot goes back to the first step for the next player.

**How**

| File | Change |
| --- | --- |
| `Shared/Config/Base.luau` (new) | The steps above |
| `Logic/Business`, `Logic/Bonuses` | `checkBaseUpgrade` (next step only, level, money), bays limit truck purchases, office adds crew places, step effects |
| `Data/Schema.luau` | Section `base = { Office, Yard }`, additive, no migration |
| `BusinessSystem` | Action `UpgradeBase` with the id of the step, so a double click never buys two |
| `LotSystem` | Shows the owner's steps from `ServerStorage.CompanyLots.<lot>`; whoever stands or is parked where something is built goes home |
| `BuildCityRoads.luau` | Makes the plain step models for each lot, and the sign |
| `CheckCityRoads.luau` | Drives out of every bay with the largest office and yard in place |
| `CompanyController` | Base tab; the sign works for the lot's owner only |

**Checked in `citytest-upgrades.rbxl` (Edit):** 299 unit tests pass; the biggest truck gets out of all 30 bays with the largest office and garage in place (a wall put there on purpose is reported).

**Known limits:** all five bays can be driven on from the start (a truck must always find a free place to stand); the earth patch only shows what is not yours yet.
An item lying where a bigger office is built ends up inside it.

**Two-player test (2026-12-25, Local Server): passed, nothing had to be fixed.**
- The sign (E) opens the Base tab, for the lot's owner only. All steps of both tracks bought and paid once; the other player sees them.
- Double click, three identical requests at once, a skipped step, an unknown step, too low a level and too little money: refused or charged once.
- A visitor standing where the office goes up is sent to their own lot; a truck there with its driver goes home, and the driver to the spawn point.
- A full yard refuses the next truck and its button leads to the Base tab. All five trucks owned with five bays. Crew full at 8 (level 14 and the headquarters).
- Garage: truck speed 1.05; the Heavy Hauler driven out of the first bay and onto the avenue with the keys.
- Starter Move with the headquarters and no crew paid $345 ($300 + 15%), once.
- Reloading the profile keeps base, trucks and crew; a reset company and a lot whose owner left show the first steps again. No violations, errors or warnings.

**Not tested:** saving on a real server (Local Server keeps profiles in memory), phone and gamepad, an upgrade bought in the middle of a job. A company from before this piece is covered by a unit test only.
