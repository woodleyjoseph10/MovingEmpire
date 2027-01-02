# Milestone 3: Company progression, fleet, crew and expansion

## The loop

Jobs pay money and XP. XP raises the company level (`Shared.Logic.Progression`, unchanged
curve: L2 at 60 XP, L3 210, L4 460, L6 ~1,300, L9 ~3,300, L12 ~6,100). Levels unlock trucks,
equipment, roles and district permits. Money buys them. Bigger trucks and permits open better
job tiers, which pay more per minute. A goal chain (22 goals) always shows the next thing to aim
for and pays a reward when met.

## Systems (server-authoritative)

| Piece | Where | Notes |
| --- | --- | --- |
| Catalogs | `Shared/Config/{Vehicles,Equipment,Employees,Districts,Contracts,Objectives}` | Tuning lives here only. |
| Rules | `Shared/Logic/Business` | Purchase/unlock/contract gates. Used by the server before money moves, and by the UI for display only. |
| Bonuses | `Shared/Logic/Bonuses` | Equipment + roster. Caps: pay +100%, XP +100%, truck speed +30%, +2 box layers (limited by each truck's `cargo.maxStack`). |
| Goals | `Shared/Logic/ObjectiveLogic` | First uncompleted goal is current. |
| Purchases | `Server/Systems/BusinessSystem` | Owns `CompanyAction` (BuyVehicle, SelectVehicle, BuyEquipment, Hire, Train, Fire, UnlockDistrict). Spend through `EconomySystem.trySpend`, then write; refund through `grant` if the write fails. |
| Goals | `Server/Systems/ObjectiveSystem` | Marks a goal done *before* paying it, so each goal pays once. |
| Carry speed | `Server/Systems/PerksSystem` | The server sets WalkSpeed: 12 while carrying × (1 + carry bonus), capped at 19, × the item's handling factor (`Shared/Logic/Handling`: big pieces are slow by hand); 16 otherwise. |
| Job sites | `Server/Systems/JobSiteSystem` | Builds 10 curbside sites in source at startup and labels every site with its district. |
| Jobs | `Server/Systems/ContractSystem` | One offer per template. Accept re-checks level, district and that the whole load packs into the truck. Pay, bonus, wages and XP are fixed at accept and paid once on completion. |
| Trucks | `Server/Systems/VehicleSystem` | Spawns the selected truck with its scale, generated cargo grid (2×5 per layer, 2 layers) and speed multiplier. The sanity check uses the same multiplier. |

Profile: additive sections `fleet`, `equipment`, `employees`, `districts`, `objectives`, and
`stats.contractsByTemplate`. `Schema.normalize` fills and repairs them (unknown ids dropped, the
starter truck is always owned, the selection must be owned, the roster is capped at 8 and skill
is clamped). No migration step is needed (additive).

## Balance (M6 values)

| Tier | Job | Level | Items | Base pay (+distance) | XP |
| --- | --- | --- | --- | --- | --- |
| Residential | Starter Move | 1 | 3 | $300 | 25 |
| Residential | Box Run | 1 | 6 | $342 + $0.05/stud | 30 |
| Residential | Studio Move | 1 | 6 | $426 + $0.07/stud | 34 |
| Residential | Bedroom Move | 2 | 7 | $514 + $0.09/stud | 40 |
| Residential | Neighborhood Move | 2 | 6 | $605 + $0.17/stud | 45 |
| Professional | Family Move | 3 | 10 | $1,100 + $0.21/stud | 80 |
| Commercial | Shop Relocation (Commercial) | 4 | 9 | $1,140 + $0.5/stud | 100 |
| Commercial | Office Relocation (Downtown) | 6 | 16 | $1,755 + $0.385/stud | 160 |
| Commercial | Appliance Haul (Industrial) | 9 | 20 | $2,600 + $0.41/stud | 230 |
| Premium | Estate Move (Premium Estates) | 12 | 17 | $3,720 + $0.38/stud | 360 |

| Truck | Level | Price | Cargo floor, boxes high (max with upgrades) | Top speed | Notes |
| --- | --- | --- | --- | --- | --- |
| Starter Truck | 1 | free | 6 × 6, 2 (3) | 40 | |
| City Van | 2 | $1,500 | 6 × 12, 2 (3) | 46 | Fast; takes Neighborhood Moves |
| Box Truck | 3 | $3,500 | 6 × 14, 2 (3) | 38 | Scale 1.1; takes Family Moves |
| Large Mover | 6 | $9,500 | 6 × 18, 2 (3) | 36 | Scale 1.2 |
| Heavy Hauler | 9 | $24,000 | 7 × 22, 3 (4) | 34 | Scale 1.45; needed for Estate Moves |

Districts (permit): Commercial L4 $2,500, Downtown L6 $6,000, Industrial L9 $12,000,
Premium Estates L12 $20,000. Roster size: 1 at L2, 2 at L4, 3 at L6, 4 at L9, 5 at L12. Wages are
paid out of each job, per skill point. The office and truck yard (prices, bays, extra crew places): `docs/COMPANY_BASE.md`, piece 3. A Mover costs $20 per skill and adds +10% pay per skill,
so a crew costs money on starter jobs and pays for itself on bigger ones.

Box Run, Studio Move and Bedroom Move (2026-12-26) all fit the Starter Truck. Their goals come after the first job and before "Buy a second truck".
Their pieces are ones every home shows in the open: nightstands and dining chairs stand out of reach in some homes (`CheckHomeJobs`).

### New jobs after finished ones (2026-12-27, live as version 127, not played in a two-player test)

A finished job leaves its owner's Job Board at once. After 3 to 5 minutes (`NEW_JOB_MIN`, `NEW_JOB_MAX` in `Contracts`) the next version of
that job type takes its place: five per type, each with its own name and text, most with their own load (`VERSIONS`). A version fits the same
trucks and pays 93 to 109% of the first one; XP is the same. The board says how many jobs are on the way and when the next one comes.

- Jobs above the player's level are not on the board (`ContractSystem.buildView`); the level-up message names the new ones. A job that needs a permit or
  a bigger truck does show, with what is missing.
- Rules: `Server.Logic.JobBoard` (pure, `JobBoard_Test`). An abandoned job keeps its place. The time also runs during a job.
- If the player can do no job that is left, the next one they can do comes at once (a new company has only three jobs).
- Nothing is saved: joining again gives a full board, with a random version of every job type done before.

### Special orders (2027-01-01, live as version 156)

From level 3 one job on the board wears a tag and pays a tip of 25% on top when its challenge is met. Missing it costs the tip and nothing else.
Numbers: `Shared.Config.SpecialOrders`; rules: `Shared.Logic.SpecialOrder`; design and reasons: `docs/superpowers/specs/2027-01-01-special-orders-design.md`.

- **Rush**: the clock starts with the first item picked up and stops with the last one delivered. Time = 90 s + 18 s per item + 2.2 × the driving seconds
  of `Route.find`, more for a truck slower than 40. Measured alone without crew or tools, of the time there is now:
  7 items 152 of 242 s, Office Relocation (Large Mover) 295 of 464, Appliance Haul (Heavy Hauler) 354 of 470. It began with 60 s (until version 158): too tight for a Family Move
  by hand in the homes with the longest walks (Park 2, Cedar 3).
- **Fragile**: the third hit costs the tip. A hit is an item that falls off, or a crash: 16 studs/s lost within 0.2 s (`CrashSystem`). Measured: full
  brakes lose 8 to 9, also with a device that freezes for half a second; driving into a wall loses 25 to 38.
- `JobBoard.tag` gives the tag to a job the player can do now; the two kinds take turns. It leaves the board when the job is taken: who gives up gets that
  job back without it. The next one comes 3 to 5 minutes after the last one ended. Not saved.
- Best times (live as version 160): a rush order made in time leaves seconds on the clock; the most per job type is the player's record (`stats.bestRush`), shown on the pay slip
  and on the board. It pays nothing. Design: `docs/superpowers/specs/2027-01-02-best-times-design.md`.
- The tip is its own entry in the ledger (`tip:<job>`) and its own part of the pay slip. Goals count finished orders with or without it (`stats.specialOrders`).

Each purchase was priced at roughly 4–10 jobs of the tier where it unlocks. Goal rewards cover
the gaps (the six goals before the second truck pay $950, the truck itself $750).

## Job sites

Commercial: Market Row Shops, Corner Bakery → Harbor Storefront. Downtown: City Tower Offices,
Harbor Offices → Tech Hub Campus. Industrial: North Warehouse, Freight Yard → Logistics Center.
Residential: a second drop-off, Pine Street Apartments. Premium Estates: the two interior houses
(House_05/06) → Residential drop-offs. Each new site is a painted loading bay over the near lane
and sidewalk, in the district colour. Zones and item spots were checked clear of buildings and
props in Studio (`GetPartBoundsInBox`, ground at 0.1).

## Crew at work, truck door and rating (2026-12-26)

- The first three hired people come to each job and work there (`CrewSystem`), on top of their bonuses. **Mover**: carries items to the truck and
  from the truck to the lawn; small ones at skill 1, medium at 2, large at 3. **Packer**: wraps items in the house. **Driver**: opens and shuts
  the truck's door, and from level 3 can be sent on jobs of their own with a spare truck (`docs/RETENTION.md`). **Dispatcher**: stays at the office; the free tow comes 1 minute sooner per skill (at most 3).
- Each training makes them walk 25% faster at a job (`Employees.pace`): 11 studs/s when new, 13.75 and 16.5 when trained (player: 16), with a small item
  9, 11.25 and 13.5. It counts from the next job.
- Where a Mover puts things down (`Server.Logic.DropSpots`): on the lawn of a home or the sidewalk of a work site, the free place nearest to the
  truck that no wall or fence cuts off, with 5 studs free behind the truck. Before 2026-12-30 it was the farthest corner of the lot.
- What a Mover cannot walk to is left for the player. The player and the crew can work on the same job at the same time.
- The roll-up door (R, D-pad down) must be open to load and unload. Driving faster than 12 studs/s with it open drops one item every 1.5 s
  (`SpillSystem`). Fallen items must be loaded again.
- Rating: a job starts at 5 stars; each item that falls costs one, a wrapped one half, never below 1. Each lost star takes 10% off the pay
  (`ContractLogic.stars`, `ratedPay`).
- A fifth of the pay comes while loading, a little for each item (`Contracts.LOADING_PERCENT`, `ContractLogic.loadPay`); the rest on delivery. The job
  pays no more than before. An abandoned job keeps what it paid, but stays on the board with that number (`JobBoard.Offer.advance`) and pays it only once.

## Known limitations

- Jobs are single-trip: a job needs a truck the whole load packs into.
- Items stack up to 3 high on a site's spots. Picking up a lower item lowers the ones above.
- Bigger trucks reuse the starter mesh at a larger scale; there are no unique models yet.
- Durability is not modelled.
- Job sites in the new districts are curbside zones, not new buildings.
