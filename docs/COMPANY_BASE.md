# Company base: your trucks, your office, your yard

Written 2026-12-24. **Status: design approved by the owner on 2026-12-24 ("Yes, own lots"). Pieces 1 and 2 are done, piece 3 is next.**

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
- [ ] **Piece 2. Six plain lots.** Data in `CityLayout` (`LOTS`), the lots in `tools/city`, a server system that hands them out, name signs, trucks and players start on their own
  lot. Old depot buildings leave. Pass: six lots reachable with the biggest truck (`CheckCityRoads`), two players never get the same one.
- [ ] **Piece 3. Upgrades.** `Shared/Config/Base.luau` (steps, level, price, effect), rules in `Logic/Business`, profile section `base` (additive, repaired by `Schema`), purchase through
  `BusinessSystem`, tab in the Company menu, sign on the lot. Prices follow the M3 rule: 4 to 10 jobs of the tier where a step unlocks. Plain shapes stand in for the buildings.
- [ ] **Piece 4. The buildings.** Six designs with four office steps and a yard each, from Blender. Look first: the owner approves lot 1 before the other five. Uploading needs its own yes.
- [ ] **Piece 5. Life on the lot.** Parked trucks you own (anchored, no physics), crew at work, equipment on shelves, a desk that opens the Company menu.
- [ ] **Piece 6. Phone test and release**, each with its own yes.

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
- You start on your own lot, between the office and your truck. The sign over the gate has your company's name; without one it says "<your name>'s Moving Co.". Free lots say "FREE LOT".
- You come back to that lot after "Return to base", after a respawn, and when your truck falls out of the world. "At the base" means: on your own lot.
- Lots are handed out in order, so companies stand next to each other. You keep yours until you leave.
- The first job of a new company is the one nearest to its lot.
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

All five bays are open now; piece 3 starts a new company with two.
