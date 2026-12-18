# Moving Empire — Release Checklist

Targets: private release candidate **Sat Dec 19, 2026**, final RC **Sun Dec 20**, public release **Mon Dec 21**.

Statuses: **Not Started**, **In Progress**, **Blocked**, **Verified**.
An item is **Verified** only with the evidence listed, gathered in Studio Play or a published server.
Unit tests alone never verify an item.

Last updated: Thu Dec 17, 2026 (Phase 1: published version 8 verification; Phase 2 run in Studio, 2-1 to 2-8 PASS after fixes D-1 to D-3 and W-1 to W-3).

## Phase 1 — published version 8 verification (Dec 17)

**Experience stays PRIVATE. Public-release readiness is not declared.**

### Published build (Open Cloud, read-only)

| Check | Result | Evidence |
|---|---|---|
| Experience and start place | Correct: universe 10789235694, root place 93134686037234, owner user 11787127809 | `GET /cloud/v2/universes/10789235694` → `rootPlace` |
| Latest published version | **Version 8**: the newest version flagged `published: true`. The owner reports publishing it from Studio | `GET /assets/v1/assets/93134686037234/versions` |
| Version 9 | Saved 14:31:56Z, **not published**, not made by Claude (probably the owner's Studio save or a Team Create autosave around the publish) | Same call |
| Is version 9 content the same as 8? | Yes for everything checked. The Edit place it came from has the same district (116 parts / 143 descendants, same houses, bays and walls) and the same Adler-32 checksums for all 70 scripts as at the version 8 audit. The saved file itself cannot be downloaded with the granted scopes | Studio Edit inspection |
| Max Players | 6 | Place `serverSize: 6` |
| Visibility | Private | Universe `visibility: PRIVATE` |
| Name / description | Still "[NEW] Moving Empire" / empty (see Store-page verification) | Universe `displayName`, `description` |

### Phase 1 checks

"Claude" checks were run on the version 8 content in Studio, with no live server and no real profile changes. "Owner" checks need the owner's own Roblox client in the published private server, because DebugHooks are absent in live servers.

| # | Check | Claude (tools) | Owner (live client) |
|---|---|---|---|
| 1 | Four houses present | **Verified**: Maple, Birch, Cedar, Elm, each with `Zone`, 3 `BoxSpots`, `DisplayName` | Look at the four signs from the main road |
| 2 | Six truck bays present | **Verified**: Spot1–Spot6 at x −37.5…37.5, z 40 | Optional: look at the yard |
| 3 | Four visible concrete walls | **Verified**: `WallNorth/South/East/West`, Concrete, transparency 0, collidable, anchored, 12 high, inner faces at ±252 | Confirm the walls are visible at the map edges |
| 4 | Truck cannot cross the walls | **Verified (Studio physics)**: a welded truck body at 64 studs/s stopped at every wall (max \|x\|,\|z\| 243.9, no climbing). The player-driven truck also stopped at 40 studs/s (RC stability pass) | **Required:** drive into the south wall at full speed. The truck stops; it is not teleported back to the depot |
| 5 | House signs non-collidable | **Verified**: `Sign`/`SignPost` `CanCollide = false` on all 4 houses; truck bodies passed through both sign lines | **Required:** drive through one sign. No stop and no teleport |
| 6 | All four houses accessible | **Verified (Studio)**: `PathfindingService` finds a walking path from the main road to 3/3 box spots at every house. Per-house deliveries passed on version 6 (the sign change only removed obstacles) | **Limited:** a player alone in a server always gets **House_01** (see finding F-1). The owner can visit houses 2–4 but cannot get jobs there solo. The per-house job check moves to Phase 2 |
| 7 | Complete delivery | Studio, version 8 content: passed (RC stability pass) | **Required:** accept → load 3 boxes → drive → deliver |
| 8 | Payment exactly once | Studio: one `contract:StarterMove` ledger entry of +300 per job (RC stability pass) | **Required:** the HUD money rises by exactly $300, once. The owner was at $1,500 after the last Studio run, so expect $1,800 unless the owner has played since |
| 9 | XP awarded correctly | Studio: +25 XP per job | **Required:** HUD XP rises by 25 (125 → 150 unless the owner has played since) |
| 10 | No unexpected errors | **Verified (Studio)**: 133/133 unit tests, 0 error messages besides the tests' own expected ones; validation 5/5 | **Required:** F9 Developer Console → Server and Client tabs: no red errors during the run, and **no `[DebugHooks]` line** (it must not install live) |

### Finding F-1 (Dec 17): solo players always get House_01 — fixed in code, not yet published

**Fix (option a, owner-approved):** `Server/Logic/HouseReservations.luau` now picks uniformly at random among free houses, and `PropertySystem` uses it. The reservation and release lifecycle, attributes, rewards and payments are unchanged.

**Evidence:**
- 142/142 unit tests pass (9 new in `HouseReservations_Test`).
- Studio Play, through the real `PropertySystem` with placeholder holds (no profiles touched): 40 single reservations landed on House_01 7×, House_02 9×, House_03 13× and House_04 11×. A request for 5 houses gave 4 distinct houses. Attributes were set and cleared every time.

**Still needed:**
- A Studio gameplay check with real jobs on houses 2–4.
- Publishing a new version: the published version 8 still has the old first-free behaviour.


- **Cause:** `PropertySystem.reserve` takes the first free house in name order (`District.getProperties` sorts by name). A player alone in a server is therefore always sent to Maple House; houses 2–4 are used only when other jobs already hold the earlier houses.
- **Not a crash or data risk.** It does affect the store description: "Moving jobs at four different houses" is true per server, but a solo player never sees the other three.
- **Options (owner decides; scope is frozen, so nothing changed):**
  - (a) A small change so `reserve` picks a random free house. About 5 lines plus a unit test; needs a re-test and a new published version.
  - (b) Reword the description, for example "Moving jobs across four houses on Maple Street".

### Phase 1 owner run (live, private server)

1. Join the published experience from the Roblox app (not Studio). Note the HUD money and XP before starting.
2. **Walls and signs:** from the depot, look at the walls and signs. Drive through one house sign, then drive into the south wall (z ≈ −252, past the cross street) at full speed. Pass: no stop at the sign; a stop at the wall; no teleport.
3. **Delivery:** accept the job, pick up and load all 3 boxes at Maple House, drive to Oak Street Home, unload and put each box down.
4. **Money and XP:** the money rises by $300 once and the XP by 25. Wait about 10 s and confirm neither rises again.
5. **Errors:** open F9 and check the Server and Client logs for red errors and for any `[DebugHooks]` line.
6. **Saving:** leave, rejoin, and confirm the money and XP from step 4.
7. Send Claude the results, or screenshots of the HUD and F9 logs, to record here.

## Phase 2 — two-player procedure (run Dec 17 in Studio; results below)

- **When:** only when a real second player is available. That is a second Roblox account on another device, or Studio Test → Clients and Servers with 2 players.
- **Players:** A is the owner; B is the second account.
- **Data:** Studio local test players (−1, −2) have their own profiles and never touch real ones. In the published place, B's profile is created on first join; A's profile only changes through normal play.
- **Reading state:**
  - In Studio, Claude reads the server state with `MovingEmpireDebug` (`status`, `transactions`) and the attributes `OwnerUserId`, `ContractId`, `ItemState`, `ActiveOwnerUserId` and `ActiveContractId`.
  - In the published place, the players report what they see on screen and in F9.
- **Order:** run in Studio first (2 clients); then repeat 2-1, 2-5 and 2-8 in the published place.

| # | Test | Steps | Pass when |
|---|---|---|---|
| 2-1 | Simultaneous contracts | A and B accept within 5 s of each other. Both finish. | Two trucks in different bays (Spot1, Spot2) and two different houses (House_01, House_02). Each is paid $300 and 25 XP **once**. New offers appear for both. |
| 2-2 | House reservation conflicts | A accepts (House_01). B accepts (House_02). A abandons (two taps). B continues. A accepts again. | B never gets House_01 while A holds it. A's abandon clears only House_01. A's new job takes House_01 again; B is unaffected throughout. Bonus: this exercises houses 2–4 (F-1). |
| 2-3 | Box ownership | B walks to A's boxes. In Studio, also fire B's `FurnitureAction` pickup, load and drop with A's item id from B's client. | B sees no prompts on A's boxes. Every forced action is refused, and A's boxes keep their owner, state and position. |
| 2-4 | Truck ownership | B uses Drive on A's truck, tries A's seat, and tries to load B's box into A's truck. | B is refused or ejected ("That's not your truck."). Nothing of B's ends up in A's truck, and A can still drive. |
| 2-5 | Shared destination | Both trucks park on the Oak Street Home pad and unload at the same time. | Both fit. Each box counts only for its own job; both finish and are paid once. Record any blocking or physics trouble. |
| 2-6 | Dropped-box overlap | A and B put a box down (G) on the same spot, then each picks theirs up. | No boxes are flung. Each player can only pick up their own box, and the delivered counts are correct. |
| 2-7 | Truck reset interactions | (a) Studio only: B parks on Spot1 (A's bay). The server moves A's truck below y −50 to trigger the fall reset. (b) A and B drive into each other at about 30 studs/s. | (a) Record the result. The fall reset ignores bay occupancy, so overlap or flinging is a known risk; if it happens, it is a launch-blocking bug. A's cargo stays loaded. (b) No reset unless a truck really jumps, and both trucks are still drivable. |
| 2-8 | Disconnect during another player's job | A has a job with boxes loaded; B also has a job. A leaves (closes the client). B finishes. | Within 5 s A's truck and boxes are gone, House_01 is free and A's bay is free. B finishes and is paid once. A rejoins with the money A had before the abandoned job. |

**Record for each test:** date, place (Studio or published), pass/fail, and the evidence (debug output or screenshots). A test is Verified only with that evidence.

**Attempt, Dec 17 (Studio Local Server): BLOCKED, nothing run.** The local server started normally ("[Server] started 14 systems", no errors) but no test player joined in about 150 s. Claude's Studio tools could reach only the server; the client DataModel answered "Target is not reachable", and the client windows were not listed. The payout runs (Willow Cottage and an original house) and tests 2-1 to 2-8 are all still open. Next try: start the session with 2 players, wait until both client windows show a character, then hand over.

### Phase 2 results, Dec 17 (Studio Local Server, 2 players, test profiles −1/−2)

Driven through the real client → server remotes and prompts (test driver `tools/mptest/ClientDriver.luau`); server state checked with `MovingEmpireDebug` `snapshot` (`WorldProbe` + `WorldInvariants`). No profile edits, grants or forced state. Test shortcuts: characters were repositioned on their own client (no server change), and the fall in 2-7a was triggered by the driver's client moving its own truck below y −50.

| # | Result | Evidence |
|---|---|---|
| Payouts | **PASS** | Session 1, by hand: Player1 (Birch House) and Player2 (Willow Cottage) each $0 → $300, 25 XP, one `contract:StarterMove` entry. |
| 2-1 | **PASS** | Separate houses, trucks and boxes; profiles independent. |
| 2-2 | **PASS** | While Player1 held House_02, Player2 did 5 abandon/accept cycles and never got it; every abandon released everything and paid nothing; a forged offer id and a second accept were refused. |
| 2-3 | **PASS** | Cross pickups refused ("That isn't yours to move."), from far away and from 2 studs. |
| Invalid cargo | **PASS** | Refused: load with empty hands, slot 4, slots 0/1.5 (schema), full slot, other player's truck, second pickup, drop-off of a box that never came off the truck. |
| 2-4 | **PASS** (rerun after D-1) | Player1 refused by the Drive prompt and by touch-sitting on Player2's seat; then F on its own truck seated it. Player2 drove its own truck; network owner of each truck = its driver. |
| 2-5 | **PASS** (after W-1, W-2) | Both trucks drove out of the depot to Oak Street Home and parked in the zone together. Player1's unload from Player2's truck was refused. Each delivered 3 boxes: $300 → $600, 25 → 50 XP, exactly one ledger entry each. Afterwards 0 trucks, 0 boxes, 0 houses held, 0 violations. |
| 2-6 | **PASS** (rerun after D-3) | Two boxes dropped at the same spot at the same server time landed 2.13 studs apart (boxes are 2 studs), with no overlapping parts; cross pickups refused both ways. |
| 2-7a | **PASS** (rerun after D-2) | Player2's truck parked on Spot1; Player1's truck fell and was reset to Spot3 (clear, unclaimed), upright, cargo still loaded; Player2's truck did not move. |
| 2-7b | **PASS** | Impacts at 27 studs/s (Player2 seated) and 28 studs/s (unoccupied, held by the server's zero-velocity Drive): Player2's truck moved ≤ 0.1 stud, both stayed upright, no speed reset, cargo intact; both trucks drove afterwards. |
| 2-8 | **PASS** | Player1 InTransit with 3 boxes loaded (House_01, Spot1); Player2 Loading with 2 of 3 loaded (House_03, Spot2). Player1 kicked: within 1.08 s its contract, truck and 3 boxes were gone, House_01's reservation attributes cleared and Spot1 clear; Player2's contract, truck, slots, boxes and house unchanged; 0 violations. Player2 then finished: $600 → $900, 50 → 75 XP (level 2), exactly one new ledger entry. Afterwards 0 trucks, 0 boxes, 0 houses held. Player1's saved profile after the kick was not checked (its client closed). |

Unit tests 164/164 (rerun after 2-8); validation commands 5/5. Server log: only the expected unit-test messages, the fall-reset warning, and two errors from Claude's own malformed debug commands.

**Defects found and fixed (local, not committed):**
- **D-1** `VehicleSystem.requestSeat`: a refused seat left a stale `Humanoid.SeatPart`, which then blocked the Drive prompt on the player's own truck. Only a seat whose `Occupant` is the humanoid counts now.
- **D-2** fall reset ignored bay occupancy and dropped a truck onto another one. `BayOccupancy.chooseLanding`: own bay if clear, else a clear unclaimed bay.
- **D-3** dropped boxes could interpenetrate. `InteractionSystem.dropCFrame` skips spots that overlap another box.
- **W-1** trucks could not leave the depot (yard 0.0–0.03 vs street 0.1). Invisible `DepotYardApron` at road height (x −50..50, z 7..60); truck spawns raised to 0.2.
- **W-2** every ground plate (lawns, driveways, lots, the yard sides) sits at 0.03, so a truck that left the road could never climb back. Invisible `GroundCollision` floors at road height over every plate.
- **W-3** the sidewalk is deliberately left out at the drop-off entrance (`SIDEWALK_GAPS`), leaving an 8-stud trench at baseplate height (0.0) between the street and the lot. A slowly approaching truck dipped its nose in and stuck at the zone edge (2-8). Invisible road-height floor over each sidewalk gap.
- **V-1 (fixed Dec 17; re-verified Dec 18 on the M3 build: driving, House_02 driveway incl. 3 studs/s crawl, Oak Street Home slow/diagonal/reverse entries and turn-and-exit, occupied and unoccupied truck hits at 27–31 studs/s, fall reset with 3 boxes)** the truck's flat, frictionless box chassis settled about 0.05 into the ground and, with pitch and roll held steady, caught on the edge of any adjacent collision part even when both were flush at 0.1 (stuck at the avenue → sidewalk seam outside House_02 and at the drop-off gap floor's end seam). Fix: `VehicleSystem.addSkids`, four frictionless, massless 1.2-stud ball skids under the chassis corners, 0.15 below it. Studio validation (2 players, real seat input): acceleration and braking match a no-skid baseline truck (~32 studs/s² braking), full-lock yaw 1.100 rad/s as configured, ride height 0.70–0.77 with no bounce or tilt through slaloms at 34 studs/s; House_02 driveway forward entry, reverse exit, forward re-entry, lawn U-turn exit and a 3 studs/s crawl all clear; Oak Street Home slow, diagonal and east turn-in entries, turn-and-exit forwards and reverse exits clear; side hits at 25 (unoccupied: other truck moved 0.03) and 32 studs/s (occupied: 1.16) with no ride-up or reset; fall reset with 3 boxes landed in its clear bay and settled in 0.5 s; full job paid once. Body offset unchanged (4.15): on the skids the wheels sit on the road (mesh bottom 0.109).
- W-1, W-2 and W-3 are in `tools/city/BuildCityGrid.luau` and applied to the edit place; the edit place is not yet saved to the cloud.

## Public launch audit (Dec 17)

**Recommendation: NO-GO for public access** until the blockers below are closed. The game is stable for private testing.

### Live build (Open Cloud and Studio, read-only)

| Check | Result | Evidence |
|---|---|---|
| Experience and start place | Correct. Universe 10789235694 "[NEW] Moving Empire", owner user 11787127809; root place 93134686037234 | `GET /cloud/v2/universes/10789235694` → `rootPlace` |
| Latest tested cloud version | **Version 8** (boundary walls and sign fix; RC stability pass) | `GET /assets/v1/assets/93134686037234/versions`: v8 is the newest (12:42:47Z, Approved) |
| Published version | At audit time: version 6 (only v6 carried `published: true`). **Later the same day, version 8 also shows `published: true`**; see "Store-page verification" | `GET /assets/v1/assets/93134686037234/versions` |
| Edit place = version 8 | Yes | 116 district parts / 143 descendants, as saved. All 70 scripts have Adler-32 checksums identical to the repo at `de2d151` |
| Max Players | 6 | Place `serverSize: 6` |
| 4 houses, 6 bays | Present | Maple, Birch, Cedar, Elm with 3 box spots each; `TruckSpawns` has 6 |
| Boundary walls, signs | Present | 4 visible, collidable, anchored walls; all house `Sign`/`SignPost` have `CanCollide = false` |
| Debug and test objects | None in Workspace; no runtime attributes | `DebugHooks` installs only when `RunService:IsStudio()`; `UnitTest` runs only when required. Both are server-only |
| Leftover tool object | `ServerStorage.__Rojo_SessionLock` (ObjectValue left by the Rojo plugin after the Studio crash) | Server-only and invisible to clients; harmless. Left in place to avoid an untested place change. The game code never reads it |
| Visibility | **Private** | Universe `visibility: PRIVATE` |
| Age rating | **13+** shown | Universe `ageRating: AGE_RATING_13_PLUS` (see 9.3) |
| Devices | Desktop, phone, tablet and **VR on**; console off | Universe flags. Phone, tablet and VR are untested |
| Voice chat | **On** | Universe `voiceChatEnabled: true` |
| Store metadata | Name "[NEW] Moving Empire", **empty description** | Universe and place `description: ""` |

### Gameplay and technical audit

The evidence is in this checklist. Nothing new was recorded after the RC stability pass, so items without evidence stay open.

| Area | Status | Evidence |
|---|---|---|
| Contract accept and complete | Verified (Studio, 1 player) | 5.3, RC pass |
| Box pickup, carry, load, unload | Verified (Studio, 1 player) | 5.3, RC pass |
| Truck spawning, driving, parking | Verified (Studio, 1 player) | 5.1, 5.4, RC pass |
| Cargo stays loaded while driving | Verified (Studio) | RC pass: wall impact and long drives |
| Payment and XP | Verified (Studio, real store) | One ledger entry per job (3.5) |
| House reservation and release | Verified (Studio, 1 player with placeholder holds) | 5.3 |
| Multiple simultaneous contracts | **Not run** | 4.1, MP-1 |
| Ownership and permission checks | **Not run with two players** | 4.2, 4.3, MP-3, MP-4. Code review only |
| Disconnect cleanup | Verified for 1 player; **shared-session case not run** | Regressions; 4.4, MP-8 |
| DataStore persistence | Verified in Studio (owner account); **published-server plan P-1…P-7 not run** | 3.1–3.3 |
| Session locking | **Not run** | 3.4, P-6 |
| Mobile and gamepad | **Not run** | 7.2–7.5 |
| First-time onboarding | **Partial.** Step-by-step objective text and a waypoint guide every step. No welcome card (6.1) and no fresh-tester run (6.4) | 6.x |
| Unit tests | 133/133 (Dec 17, after the audit) | Play server, backend `Access` |
| Validation commands | 5/5 pass | Dec 17 |

### Blockers for public access

1. ~~Publish version 8~~ **Done** (the owner published it; Open Cloud confirms version 8 as the newest published version). Live owner checks remain (Phase 1).
2. **Multiplayer:** run MP-1…MP-8 in Studio with 2 clients, then MP-1, MP-5 and MP-8 in the published place. Public servers hold 6 players, so a multiplayer bug reaches every public player.
3. **Published-server persistence and session locking:** run P-1…P-7 with a fresh test account.
4. **Devices:** run 7.2/7.4 (phone and gamepad), or turn off phone, tablet and VR in Creator Hub until they pass. Console is already off.
5. **Questionnaire and age rating:** complete the questionnaire (9.3) and confirm the resulting rating.

**Not blocking, but recommended before launch:**
- a fresh-tester run (6.4);
- the store description, icon and thumbnails (`docs/STORE_PAGE.md`);
- deciding on voice chat;
- removing `[NEW]` from the title.

### Exact steps to go public (user; only after the blockers pass)

1. **Publish:** in Studio (Moving Empire window), File → Publish to Roblox. Confirm in Open Cloud, or ask Claude to check, that the newest version shows `published: true`.
2. **Basic info:** Creator Hub → Creations → Moving Empire → Configure → Basic Info.
   - Name "Moving Empire".
   - Paste the description from `docs/STORE_PAGE.md`.
   - Genre Simulation, plus a subgenre.
3. **Icon and thumbnails:** Configure → Places/Thumbnails → upload the icon (512 × 512) and at least 3 thumbnails.
4. **Devices:** Configure → Basic Info (Devices) → keep only the devices that passed section 7.
5. **Communication:** decide whether voice chat stays on.
6. **Questionnaire:** Configure → Questionnaire → answer with the table in `docs/STORE_PAGE.md` → check the resulting maturity label.
7. **Server size:** Configure → Places → Moving Empire → Max Players is already 6; just confirm.
8. **Visibility:** on launch day, Creator Hub → Moving Empire → **Public**. Then run 9.4–9.7: join while logged out, finish a job, check error reports, and confirm `MovingEmpireDebug` is absent.

Claude does none of steps 1–8 without explicit approval.

### Store-page verification (Dec 17, Open Cloud, read-only)

The user reported saving the name, description and genre in Creator Hub. Read back with `GET /cloud/v2/universes/10789235694`, `GET …/places/93134686037234` and `GET /assets/v1/assets/93134686037234/versions`:

| Setting | Expected | Observed | Result |
|---|---|---|---|
| Experience name | "Moving Empire" | "[NEW] Moving Empire" | **Not applied** |
| Description | Text from `docs/STORE_PAGE.md` | Empty | **Not applied** |
| Experience `updateTime` | Later than 12:31:22Z | 2026-12-17T12:31:22.982Z (unchanged since the audit) | No experience-level save reached Roblox |
| Genre / subgenre | Simulation + closest subgenre | Not exposed by the Open Cloud experience API | **Cannot verify here**; check Creator Hub or the store page |
| Visibility | Private | `PRIVATE` | Verified |
| Max Players | 6 | `serverSize: 6` | Verified |
| Published version | 6 (per the user) | **Version 8 now has `published: true`**; version 6 also keeps the flag | **Changed:** version 8 was not flagged at the audit. Claude made no publish or save calls; the user should confirm who published it |
| Other settings | Unchanged | Voice chat on, `AGE_RATING_13_PLUS`, desktop/phone/tablet/VR on, console off, root place unchanged | Unchanged |
| Place name | — | Root place display name is also "[NEW] Moving Empire" | Rename it in Creator Hub (Places) too |

**How the flag behaves:** `published: true` stays on every version that was ever published. Earlier, versions 2 and 6 both carried it. So the newest flagged version (now version 8) is most likely the one players get. Confirm it by joining the published place and checking that the boundary walls are there.

## Audit baseline (Dec 17)

These were all observed directly in Studio:

- **Unit tests:** 126/126 Studio unit tests pass (102 from M0/M1 + 24 from M2 P1).
- **Validation:** all five validation commands pass (rojo build, stylua, selene, sourcemap, luau-lsp analyze).
- **Solo delivery loop:** played start to finish twice with real keyboard/mouse input.
- **Also tested in Studio:**
  - repeat job
  - abandon
  - payment ($300, one ledger entry)
  - XP and level display
  - one-player disconnect cleanup
- **Unverified:** multiplayer, mobile, gamepad and real DataStore persistence.
- **Never published:** placeId 0, no Studio API access.
- **Commits:** branch `development`, 7 commits ahead of `origin/development`, nothing pushed.

## Change log

- **Dec 17, RC stability pass (place change only; no gameplay code changed).**
  - **Live build checked through Open Cloud:**
    - `GET /assets/v1/assets/93134686037234/versions` marks **version 6 as published** (`published: true`).
    - `GET /cloud/v2/universes/10789235694/places/93134686037234` returns **`serverSize: 6`** (Max Players 6).
  - **Recovery point:** published version 6. The Edit place matched it before the change (112 district parts, 138 descendants).
  - **Map boundary:** `Workspace.District.Boundary` holds 4 anchored, collidable, **visible** concrete walls (`WallNorth`, `WallSouth`, `WallEast`, `WallWest`).
    - Size: 12 studs high, 4 thick, on the baseplate edges, inner faces at ±252.
    - Clearance: the nearest driven area is the cross street (edge z = −232), 20 studs away. Nothing invisible was added to any driving area.
    - `District.luau` only reads `Properties`, `Destinations` and `Depot`, so the new folder is ignored by code.
  - **House signs:** `Sign` and `SignPost` in House_01–House_04 are now `CanCollide = false`.
    - They stay visible and anchored.
    - The destination sign (on the house front, y 7.5–10.5) was left as it is.
    - The speed and fall checks in `VehicleSystem` are unchanged.
  - **Saved:** cloud **version 8**, note "RC Stability - Map Boundary Walls, Non-Collidable House Signs - December 17, 2026" (Roblox reported it truncated).
    - Open Cloud: `versions/8`, created 2026-12-17T12:42:47Z, Approved.
    - Version 7 (12:34:35Z) is a Team Create autosave from around a Studio crash (below).
    - **Version 6 is still the published version; the user must publish version 8.**
  - **Studio crash during testing:** the Moving Empire Studio instance disconnected in the middle of a Play job and reopened in Edit.
    - The unsaved place edits were kept by Team Create.
    - The next Play loaded the owner's real profile at once with unchanged values ($1,200, 100 XP, 4 jobs, same `foundedAt`) and no ProfileStore warnings.
    - The unfinished job was discarded and nothing was paid for it.
  - **Tests:** results are under "RC stability pass results" in section 5. 133/133 unit tests and the five validation commands pass.
- **Dec 17, district expansion (place change, cloud place 93134686037234).**
  - **Recovery point:** before any district change, cloud **version 4** was saved with the note "Pre-expansion - 1 House, 2 Truck Bays - December 17, 2026". Open Cloud confirmed `assets/93134686037234/versions/4` (created 2026-12-17T07:50:21Z, moderation Approved). By the user's decision, Roblox version history replaces local `.rbxl` backups.
  - **Houses:** House_02 "Birch House" (46, −110), House_03 "Cedar House" (−46, −170) and House_04 "Elm House" (46, −170) were added, cloned from House_01.
    - Each has 16 parts, a `Zone` (72 × 50) and `BoxSpots` Spot1–Spot3.
    - The only attribute is `DisplayName`.
    - Zones do not overlap each other or the destination.
    - No collidable geometry sits on any box spot.
  - **Yard and bays:** the yard was widened from 80 to 96 studs. Bays Spot1–Spot6 (10 × 21) sit at x = −37.5, −22.5, −7.5, 7.5, 22.5, 37.5 and z = 40; the existing two were moved.
  - **Saved expansion:** cloud **version 6** was saved with the note "District Expansion - 4 Houses, 6 Truck Bays - December 17, 2026". Roblox reported the note as truncated.
    - Open Cloud confirmed `assets/93134686037234/versions/6` (created 2026-12-17T08:06:25Z, moderation Approved).
    - Version 5 (08:02:23Z) was not made by Claude; it is probably a Team Create autosave.
    - **Saving does not publish.** At that time the published version was still version 2. The user later published version 6 (see the RC stability pass entry).
  - **Code:** `DebugHooks` gained the Studio-only commands `holdProperties` and `releaseProperty`. They reserve houses under placeholder ids so that a test job lands on a chosen house. No gameplay code changed.
  - **Tests:** 133/133 unit tests pass (run twice in Play on the cloud place) and the five validation commands pass. Play results are recorded under 3.x and 5.x.
- **Dec 17, truck-spawn obstruction fix.**
  - `VehicleSystem.spawnTruck` now skips bays that are physically blocked (`Server/Logic/BayOccupancy.luau`).
  - 133/133 unit tests pass (7 new) and the five validation commands pass.
  - Studio Play tests A–D are recorded under 5.4.
- **Dec 17, environment.**
  - The Moving Empire Studio window now opens the **published** place (placeId 93134686037234, universe 10789235694), not `MovingEmpire.rbxl`.
  - Rojo sync into it was confirmed: the new module appeared in that window.
  - A Play session there logged "Roblox API services available - data will be saved" and the backend was `Access`. The user has not yet confirmed the API setting or the experience's privacy.
  - The district in that window is unchanged: 74 parts, 1 house, 2 bays.
  - The local `MovingEmpire.rbxl` was not modified (last saved Dec 17 02:13).

## 1. Place backup and version control

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 1.1 | Durable copy of `MovingEmpire.rbxl` | Superseded (user decision, Dec 17) | The cloud place is now the working copy; 1.3 is the recovery mechanism. The local `MovingEmpire.rbxl` was left untouched. | User | — |
| 1.2 | Recovery point before every place edit | Verified (Dec 17) | Before a change to `Workspace.District`, save a labelled cloud version and confirm it through Open Cloud. | Claude | Version 4 (pre-expansion), confirmed before any district change; published version 6 before the RC stability pass |
| 1.3 | Cloud version history | Verified (Dec 17) | Versions are listed with `GET /assets/v1/assets/93134686037234/versions`. | Claude | Versions 4 (pre-expansion), 6 (expansion, **published**) and 8 (RC stability pass) |
| 1.4 | Code committed and reviewed | In Progress | Commit each release change on `development` after the validations and the review. Do not push. | Claude | `git log`, clean `git status` |

## 2. Private publishing and Roblox configuration

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 2.1 | Publish as a new private experience | Verified (Dec 17: placeId 93134686037234, universe 10789235694; the user confirmed Private) | Dec 17, later: Open Cloud marks **version 8** `published: true` (the newest version with the flag). Version 8 is the tested RC build (boundary walls, sign fix). | User | Open Cloud `published: true` on the version |
| 2.2 | Studio Access to API Services | Verified (Dec 17: user confirmed; Play log shows "data will be saved", backend `Access`) | — | User | Confirmed |
| 2.3 | Server size | Verified (Dec 17, Open Cloud) | Max Players 6 (4 houses, 6 truck bays), set by the user. | User | `GET /cloud/v2/universes/10789235694/places/93134686037234` → `serverSize: 6` |
| 2.4 | Avatar / genre / devices settings | In Progress (Dec 17 audit: desktop, phone, tablet and VR are **on**, console off; genre not checked) | Pick the genre (Simulation; see `docs/STORE_PAGE.md`). Keep only the devices that pass section 7; turn off phone, tablet and VR until then. | User | Settings screenshot |
| 2.5 | Input Action System setting | Not Started | Confirm the G-to-drop action works in a published server. There is a button fallback if the system is missing. | Claude + User | G drop works in a published test |

## 3. Real DataStore persistence (published private place, test accounts only)

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 3.1 | Profile creation | In Progress (Dec 17: the owner account's profile was created and loaded through the real store, backend `Access`; no fresh test account yet) | First join on a fresh test account. | User joins, Claude checks | DebugHooks `status`: backend `Access`, money 0, level 1 |
| 3.2 | Money saves | Verified in Studio (real store, owner account); published server not yet | Dec 17: 4 jobs paid $1,200. A kick was followed by Play stop and Play start; the profile then reloaded with money 1200. `foundedAt` was unchanged, so the profile was not reset. During the session one autosave got a transient DataStore 502 (`UpdateAsync`, Roblox-side). ProfileStore retried and the later save succeeded. Repeat in a published server. | User + Claude | Money after rejoin matches |
| 3.3 | XP and statistics save | Verified in Studio (real store, owner account); published server not yet | Same reload: totalXp 100 (Level 2), contractsCompleted 4, lifetimeEarnings 1200. | User + Claude | Values after rejoin match |
| 3.4 | Session locking | Blocked (needs a published server and a test account; plan P-6 below) | Join the same account from two servers or devices one after the other, while the first session is still open. A Studio crash on Dec 17 did not block the next load of the owner profile, but that is not a locking test. | User | The second join waits or kicks the first; no money is lost or duplicated |
| 3.5 | Duplicate payment prevention | Verified in Studio (mock store; Dec 17 real store: 4 jobs → exactly 4 `contract:StarterMove` ledger entries of $300, and abandons paid nothing) | Repeat in a published server: replay a completed job's actions. | Claude | One ledger entry per job (`transactions`) |
| 3.6 | Profile load failure | Verified in Studio (fault injection), not in a published server | A failed load must keep the player out of gameplay with a clear kick message. | Claude | Kick message observed |
| 3.7 | Migration v1→v2 | Not Started | No real v1 profiles exist yet. Confirm a fresh profile saves as version 2. | Claude | Saved profile `version = 2` |

### Persistence test plan (published private server, fresh test account) — not yet run

**Safety rules:**
- Use only a **fresh test account** that has never joined, so its key `Player_<testUserId>` in `MovingEmpire_Profiles_v1` does not exist yet.
- Never reset, delete or overwrite the owner's real profile (`Player_11787127809`), and never write to any DataStore entry.
- If a step shows lost or duplicated data, stop and report. Do not retry destructive steps.

**Preparation (user):**
1. Publish version 8 and confirm it in Open Cloud.
2. Give the test account access while the experience stays private (for example, add it as a collaborator). Confirm the account can join before testing.
3. Note the test account's userId.

**Reading the data:** `DebugHooks` refuses to run outside Studio. Evidence comes from:
- the in-game HUD (money, level, XP bar);
- a **read-only** Open Cloud call: `GET /cloud/v2/universes/10789235694/data-stores/MovingEmpire_Profiles_v1/entries/Player_<testUserId>`. Its scope is `universe-datastores.objects:read`, which the user grants. The entry is the ProfileStore wrapper; the game data is under `Data`.

| # | Test | Steps | Pass when |
|---|---|---|---|
| P-1 | Profile creation | Test account joins the published server for the first time. | The character spawns only after loading. The HUD shows $0 and Level 1. After about 60 s (one autosave) the Open Cloud read shows the entry with `version = 2`, money 0, totalXp 0 and a `foundedAt`. |
| P-2 | Money saving | Finish one job (+$300). Wait for an autosave, or leave the game. | The Open Cloud read shows money 300. |
| P-3 | XP saving | Same job. | totalXp 25, Level 1 (60 XP reaches Level 2). |
| P-4 | Completed-job statistics | Same job. | contractsCompleted 1, lifetimeEarnings 300, contractsFailed 0. |
| P-5 | Rejoining | Leave, wait about 10 s, join again (a new server is fine). | The HUD shows $300, the same level and XP, and the same `foundedAt`. A second job takes money to 600, with exactly one +300 step. |
| P-6 | Session locking | The test account is in server A with a job in progress. Join the same account from a second device or client. Roblox ends the first session; ProfileStore hands the lock to the new server. Then finish a job in the new session. | The new session loads after A releases. It shows A's last saved money (no loss) and no duplicate +300. The Open Cloud read matches the HUD afterwards. |
| P-7 | Owner profile untouched | Read `Player_11787127809` (read-only) before and after P-1 to P-6. | Unchanged unless the owner played in between. |

## 4. Multiplayer

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 4.1 | Two simultaneous jobs | Blocked (needs 5.x and a 2-player session) | Studio Test → Clients and Servers, 2 players. Both accept, both finish. | User starts, Claude drives | Two trucks, two houses reserved, both paid once |
| 4.2 | Another company's boxes (test 9) | Not Started | Player B tries to pick up, load or drop Player A's box. | Claude | Refused; A's box state unchanged |
| 4.3 | Another company's truck (test 11) | Not Started | Player B uses the Drive prompt or sits in A's seat. | Claude | Ejected with "That's not your truck." |
| 4.4 | Disconnect during a shared session | Not Started | A leaves mid-job while B keeps working. | Claude | A's truck, boxes and house released; B unaffected |
| 4.5 | Store page wording | Not Started | Do not advertise multiplayer until 4.1–4.4 are Verified. | Claude | Description reviewed |

### Multiplayer test plan — not yet run; nothing here is Verified

**Setup:**
- Studio → Test → Clients and Servers → 2 players, on the version 8 place.
- Local test players have userIds −1 and −2, so they use their own profile keys and never touch the owner's profile.
- Server-side checks use `ServerStorage.MovingEmpireDebug` (`status`, `transactions`) and the `OwnerUserId`, `ContractId`, `ItemState`, `ActiveOwnerUserId` and `ActiveContractId` attributes.
- Then repeat MP-1, MP-5 and MP-8 in the published server with two real accounts.

| # | Test | Steps | Pass when |
|---|---|---|---|
| MP-1 | Two simultaneous jobs (4.1) | A and B accept within a few seconds of each other, and both finish. | Two trucks in two different bays (Spot1, Spot2) and two different houses reserved. Each player is paid $300 and 25 XP **once** (one `transactions` entry each). New offers appear for both. |
| MP-2 | Independent property reservations | A accepts, then B accepts. A abandons (two taps); B keeps working. Then A accepts again. | B never gets A's house while A holds it. A's abandon clears only A's house attributes; B's house, truck and boxes are unchanged. |
| MP-3 | Box ownership (4.2) | B walks to A's boxes. B's client then fires `FurnitureAction` pickup, load and drop with A's item id (Client `execute_luau`). | No prompt is shown to B on A's boxes. The server refuses every action, and A's box keeps its `ItemState`, position and owner. |
| MP-4 | Truck ownership (4.3) | B uses the Drive prompt on A's truck, then tries to sit in A's seat, then tries to load B's own box into A's slots. | B is refused or ejected with "That's not your truck." No B box ends up in A's truck, and A's driving is unaffected. |
| MP-5 | Simultaneous destination use (5.5) | Both trucks park on the Oak Street Home pad and unload at the same time. | Both trucks fit. Each delivery counts only for its own job; both finish and are paid once. Note any blocking or physics trouble on the pad. |
| MP-6 | Dropped-box overlap | A and B both drop a box (G) on the same spot, then each picks up again. | Nothing is flung off the pad. Each player can pick up only their own box, and delivered counts stay correct. |
| MP-7 | Truck reset interactions | (a) B parks on A's bay (Spot1). On the server, move A's truck below y −50 to trigger the fall reset. (b) Drive A and B into each other at speed. | (a) Record what happens. The fall reset ignores bay occupancy, so overlap or flinging is possible; if it occurs, log it as a launch-blocking bug. A's cargo stays loaded. (b) No speed-check reset unless a truck really jumps; both trucks still drivable. |
| MP-8 | One player disconnects (4.4) | A leaves (closes the client) mid-job with boxes loaded. B continues and finishes. | Within 5 s: A's truck and boxes are gone, A's house is released and A's bay is free. B's job finishes and is paid once. A rejoins with the money A had before the job. |

## 5. District expansion (4 houses, 6 truck bays)

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 5.0 | Prerequisites | Verified (Dec 17) | Cloud recovery point (version 4), Private and API access confirmed by the user. | User | User confirmation |
| 5.1 | Six truck bays | Verified (Studio, 1 player) | Spot1–Spot6 are in the place (cloud version 6). Bay sweep, Dec 17: stand-in blocks (collidable, anchored, Play only) were placed in the first *k* bays, then a job was accepted and abandoned. Results: k = 0 → Spot1, 1 → Spot2, 2 → Spot3, 3 → Spot4, 4 → Spot5, 5 → Spot6. With k = 6, the accept was refused with "No truck is free right now. Try again in a moment.", no house was reserved and no boxes or truck were left. No stand-in was moved or deleted at any step. | Claude | Recorded here; screenshot `depot_six_bays` |
| 5.2 | House_02, House_03, House_04 | Verified (Edit, Dec 17) | The district has 4 houses (16 parts each), each with `Zone`, `BoxSpots` Spot1–Spot3 and `DisplayName`. There are no runtime attributes in the saved place and no District warnings at server start. | Claude | Edit-mode inspection before the version 6 save |
| 5.3 | Each house playable solo | Verified (Studio, 1 player, real store) | Placeholder reservations (`holdProperties`) forced each job onto the chosen house. All 11 steps passed at every house; see "Per-house results" below. | Claude | Recorded below |
| 5.4 | Bay obstruction | Verified (Studio, 1 player, 2 bays) | Done: before spawning, the bay footprint (10 studs high, starting 0.5 above the floor) is checked for collidable parts; player characters are ignored. Studio Play, Dec 17: **A** no blockers → truck in Spot1, resting at y 0.48 (no false positive). **B** an anchored stand-in truck parked in Spot1 → new truck in Spot2, stand-in untouched. **C** stand-ins in Spot1 and Spot2 → accept refused with "No truck is free right now. Try again in a moment.", house released, no boxes left, stand-ins untouched, offer still available. **D** stand-ins removed → truck in Spot1 again. Recheck with 6 bays after 5.1, and with a real second player's truck in 4.1. | Claude | Recorded above |
| 5.5 | Destination crowding | Decided: keep one shared destination for launch; **crowding untested** | Up to 4 trucks at Oak Street Home. Test it in the multiplayer session (4.1). Add Destination_02 only if that test shows a problem. | User decided; Claude tests in 4.1 | 4.1 passes with several trucks at the pad |

### Per-house results (Studio Play, Dec 17, 1 player, real DataStore)

Every house passed all 11 steps:
accept → correct house reserved → 3 boxes spawned at its BoxSpots → all 3 picked up → all 3 loaded → drove to Oak Street Home → unloaded and delivered → +$300 and +25 XP → exactly one new ledger entry → house released after cleanup → house reserved again by a later accept.

| House | Truck bay | Money after | Total XP | Ledger entries | Reserved again |
|---|---|---|---|---|---|
| House_01 Maple | Spot1 | $300 | 25 | 1 | Yes (bay sweep, k = 0) |
| House_02 Birch | Spot1 | $600 | 50 | 2 | Yes (placeholder hold) |
| House_03 Cedar | Spot1 | $900 | 75 | 3 | Yes (placeholder hold) |
| House_04 Elm | Spot1 | $1,200 | 100 (Level 2) | 4 | Yes (accept while 01–03 held) |

### Regressions (Studio Play, Dec 17)

- **Starter loop:** House_01 played start to finish. Pass.
- **Repeat jobs:** 4 consecutive jobs, each followed by a new offer. Pass.
- **Abandon:** with the two-tap confirm; repeated 6 times in the bay sweep. Each time the truck and boxes were removed, the house was released and nothing was paid. Pass.
- **Disconnect while carrying a box:** Kick while carrying. Within 5 s there were 0 trucks, 0 boxes and no reserved house. Pass.
- **Payment and XP:** $300 and 25 XP per job; Level 2 reached at 60 XP. Pass.
- **No duplicate payment:** 4 jobs gave 4 ledger entries. Pass.
- **Persistence:** see 3.2 and 3.3. Pass in Studio.

### Findings (Dec 17)

- **No map-edge barrier — fixed in version 8 (boundary walls).** The baseplate ends at z = −256, about 24 studs south of the cross street. A truck driven off the edge was reset to its bay by the fall check, with its cargo still loaded. Players could also fall off on foot. The walls now stop both.
- **House signs were collidable beside the road — fixed in version 8.** All four signs sit at x = ±16, 4 studs outside the main road edge (x ±12). A truck that drifted off the road hit the House_02 sign, and the speed sanity check reset it twice. Signs and posts are now non-collidable.
- **Fall reset ignores bay occupancy.** The reset teleports to the truck's own bay without an occupancy check. With several players a fallen truck could land on another truck. The walls make falling out of the map unlikely, but test it in MP-7 before deciding on a code change.
- **Abandon needs two taps** ("Tap again to abandon"). This is by design; it is noted here for testers.

### RC stability pass results (Studio Play, Dec 17, 1 player, real DataStore)

**Physics test (Play server, test bodies only):** truck-template clones, welded into one body with friction removed, were pushed into the walls and through the sign lines. They were destroyed afterwards.
- South wall head-on at **64 studs/s** (just under the 69 studs/s speed-check limit) and at 40: stopped, centre at z −243 at most, no climbing (max y 1.7).
- Glancing south wall, east, west and north walls at 40: all stayed inside (|x|, |z| ≤ 247.6, max y 2.1).
- Sign lines x = +16 and x = −16 at 30 studs/s: passed straight through, from z −85 to −120 and from −100 to −134.

**Player-driven truck (keyboard input, real `VehicleSystem`):**
- **Signs:** drove through the House_02 sign line (x ≈ 19, z ≈ −102) at a steady 40 studs/s. No slowdown and no reset.
- **South wall, head-on:** hit at 40 studs/s and stopped at z −243, inside the wall. No reset.
- **South wall with cargo:** in the delivery run, 3 boxes were loaded and the truck hit the wall at an angle and slid along it. **The cargo stayed Loaded** and there was no reset.
- **No resets fired:** `[VehicleSystem] reset truck` never appeared in the console during either session. That warning prints on every reset.
- The only slowdown came from driving into House_04's walls, which are real building geometry, as intended.

**Starter loop:** House_01 job (bay Spot1).
- Accept → 3 boxes picked up and loaded → drive → 3 unloaded and dropped on the pad → all Delivered.
- Money $1,200 → $1,500, XP 100 → 125, contractsCompleted 4 → 5.
- Exactly one ledger entry (`contract:StarterMove`, +300). Pass.

**Not re-run in this pass:** the 6-bay sweep, abandon and disconnect regressions, and the other three houses. The change touched only signs and a new folder at the map edge (≥ 200 studs from the yard), and none of those parts are read by gameplay code. Last verified on version 6 (above).

**Unit tests:** 133/133 (Play server, after the changes). **Validation:** all five commands pass.

## 6. First-time player experience

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 6.1 | Welcome message | Not Started | One short card: you own a moving company, take jobs, earn money. Shown once (tutorial flag in the profile). | Claude | Fresh-profile screenshot; not shown after rejoin |
| 6.2 | Step list | Not Started | The panel shows the steps in order: accept → collect → load → drive → unload → paid. | Claude | Screenshots at each step |
| 6.3 | Prompts readable | In Progress | Pick up (E), Drive (F), Load/Unload (E), Put down (G / button). | Claude | Screenshot of each prompt |
| 6.4 | Fresh tester | Not Started | Someone who has never played finishes a job without help in about 5 minutes. | User | Time plus notes |

## 7. Desktop, mobile and gamepad

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 7.1 | Desktop keyboard and mouse | Verified (Studio) | Full loop. | Claude | Done Dec 17 (two runs) |
| 7.2 | Phone (Device Simulator) | Not Started | Tap prompts, thumbstick driving, Drop button, panel not covering controls. | Claude | Screenshots at phone resolution, finished job |
| 7.3 | Tablet | Not Started | Same as 7.2 on a tablet profile. | Claude | Screenshots |
| 7.4 | Gamepad | Not Started | ButtonX pick up, ButtonY drive, ButtonB drop, triggers or stick to drive. | Claude (Controller Emulator) / User (real pad) | Finished job |
| 7.5 | Real phone in the published place | Blocked (2.1) | Join from a phone and finish a job. | User | Screenshot or video |

## 8. Presentation and audio

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 8.1 | Sounds | Verified (Studio) | Pickup, place, engine, delivered, payment all play. All 5 assets are public. Recheck in the published place. | Claude | Published-server check |
| 8.2 | Contract panel layout | In Progress | Progress line wraps; tidy it. | Claude | Screenshot |
| 8.3 | Money and level HUD | Verified (Studio) | — | Claude | Screenshot Dec 17 |
| 8.4 | Spawn experience | Not Started | Spawn faces the depot and the offer panel is visible. | Claude | Screenshot |
| 8.5 | Truck controls hint | Not Started | Show controls while seated (W/S, A/D, Space to exit; mobile equivalents). | Claude | Screenshot |

## 9. Public release

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 9.1 | Description | Drafted (Dec 17), **not applied**: the Open Cloud check after the user's Creator Hub edit still shows an empty description | Title, short description, 917-character description and feature list are in `docs/STORE_PAGE.md`; no multiplayer claims. The live description is still empty. | Claude drafts, User applies | Store page shows the text |
| 9.2 | Icon (512×512) and thumbnails | Concepts ready (Dec 17), no images yet | One icon and three thumbnail concepts in `docs/STORE_PAGE.md`, built from real Studio screenshots. | Claude drafts, User uploads | Uploaded images |
| 9.3 | Experience questionnaire / maturity | Not Started (answers prepared) | Answer with the content-based table in `docs/STORE_PAGE.md`. Open Cloud currently shows `AGE_RATING_13_PLUS`; confirm the label after answering. | User | Rating shown |
| 9.4 | Public access | Not Started (experience is **Private**, Dec 17) | Switch to Public on Dec 21, only after the launch blockers above pass and with the owner's approval. | User | Store page loads logged out |
| 9.5 | Public join and finished job | Not Started | Join the public server and finish a job. | User + Claude | Screenshot; server log has no errors |
| 9.6 | Server errors | Not Started | Developer Console / Error Report clean after the public test. | User | Screenshot |
| 9.7 | Studio-only hooks absent | Not Started | `MovingEmpireDebug` must not exist in live servers (it refuses outside Studio). | Claude | Live server check |

## Expansion spec (for section 5)

What the code needs. Read from `World/District.luau`, `PropertySystem`, `VehicleSystem`, `ContractSystem` and `InteractionController` on Dec 17.

### Houses

Each house is a **Model** under `Workspace.District.Properties`. Required parts:

- **Name:** unique; it is the reservation key.
- **`DisplayName` string attribute:** shown in the panel and notifications.
- **`Zone` Part:** the house plus its driveway. The truck must be inside it for "at property". Zones must not overlap each other or the destination.
- **`BoxSpots` Folder:** at least 3 Parts, sorted by name (Spot1–Spot3). Items rest on top of each part.
- **No `ActiveContractId` or `ActiveOwnerUserId` attributes in the saved place.** These are set at runtime only.

### Truck bays

- Truck bays are Parts in `Depot.TruckSpawns`, sorted by name (Spot1–Spot6).
- The truck faces the part's −Z and its wheels rest on the part's bottom face.
- Each bay needs at least 10 × 21 studs of clear space.

### Proposed layout

| New part | Centre (x, z) | Notes |
|---|---|---|
| House_02 "Birch House" | (46, −110) | Mirror of House_01 across the main road; door faces −X |
| House_03 "Cedar House" | (−46, −170) | West side, 60 studs south of House_01 |
| House_04 "Elm House" | (46, −170) | East side |
| Bays Spot1–Spot6 | x = −37.5, −22.5, −7.5, 7.5, 22.5, 37.5; z = 40 | Yard widened from 80 to 96 studs. Existing Spot1/Spot2 move |

### Code findings

- **Reservations:** each house is reserved under its own name (`reservations[name] = contractId`). `reserve` and `release` run on the single server thread, so two accepts cannot take the same house.
- **Truck bays:** each bay is held in `occupiedSpawns` until the truck despawns. With 6 bays and 4 houses there is always a free bay record.
- **Ownership:** client prompts, the vehicle controller and the server checks all key on `OwnerUserId` or the contract id, so other players' boxes and trucks are ignored.
- **Bay obstruction (fixed in e1b0089):** a free bay *record* could still be physically blocked by another player's truck parked there. `VehicleSystem.spawnTruck` now checks the bay footprint (`Logic/BayOccupancy.luau`); verified with 6 bays under 5.1.
- **Shared destination:** every job uses `destinations[1]`. Four trucks fit on the 40 × 40 pad, but box drops can collide. If 4.1 shows crowding, add Destination_02 and pick the destination with the fewest active jobs (about 10 lines in `ContractSystem.accept`).
- **Offer availability** only checks for a free house. That is fine while bays (6) outnumber houses (4).
