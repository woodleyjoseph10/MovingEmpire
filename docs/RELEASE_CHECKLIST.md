# Moving Empire — Release Checklist

Targets: private release candidate **Sat Dec 19, 2026**, final RC **Sun Dec 20**, public release **Mon Dec 21**.

Statuses: **Not Started**, **In Progress**, **Blocked**, **Verified**.
An item is **Verified** only with the evidence listed, gathered in Studio Play or a published server.
Unit tests alone never verify an item.

Last updated: Thu Dec 17, 2026 (district expansion: 4 houses, 6 truck bays).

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
    - **Saving does not publish.** The published version is still **version 2**, so players do not see the expansion until the user publishes.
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
| 1.2 | Recovery point before every place edit | Verified (Dec 17) | Before a change to `Workspace.District`, save a labelled cloud version and confirm it through Open Cloud. | Claude | Version 4 (pre-expansion), confirmed before any district change |
| 1.3 | Cloud version history | Verified (Dec 17) | Versions are listed with `GET /assets/v1/assets/93134686037234/versions`. | Claude | Versions 2 (published), 4 (pre-expansion) and 6 (expansion) |
| 1.4 | Code committed and reviewed | In Progress | Commit each release change on `development` after the validations and the review. Do not push. | Claude | `git log`, clean `git status` |

## 2. Private publishing and Roblox configuration

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 2.1 | Publish as a new private experience | Verified (Dec 17: placeId 93134686037234, universe 10789235694; the user confirmed Private) | The published version is 2. **Publish again** so that the expansion (version 6) reaches the private release candidate. | User | Studio lists the cloud place; user confirmation |
| 2.2 | Studio Access to API Services | Verified (Dec 17: user confirmed; Play log shows "data will be saved", backend `Access`) | — | User | Confirmed |
| 2.3 | Server size | Not Started (**user action**) | Game Settings → Places → Configure Place → Max Players 6 (4 houses, 6 truck bays). Claude cannot change or check this setting. | User | User confirmation or screenshot |
| 2.4 | Avatar / genre / devices settings | Not Started | Pick the genre. Enable Computer, Phone, Tablet, Console only after section 7 passes on them. | User | Settings screenshot |
| 2.5 | Input Action System setting | Not Started | Confirm the G-to-drop action works in a published server. There is a button fallback if the system is missing. | Claude + User | G drop works in a published test |

## 3. Real DataStore persistence (published private place, test accounts only)

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 3.1 | Profile creation | In Progress (Dec 17: the owner account's profile was created and loaded through the real store, backend `Access`; no fresh test account yet) | First join on a fresh test account. | User joins, Claude checks | DebugHooks `status`: backend `Access`, money 0, level 1 |
| 3.2 | Money saves | Verified in Studio (real store, owner account); published server not yet | Dec 17: 4 jobs paid $1,200. A kick was followed by Play stop and Play start; the profile then reloaded with money 1200. `foundedAt` was unchanged, so the profile was not reset. During the session one autosave got a transient DataStore 502 (`UpdateAsync`, Roblox-side). ProfileStore retried and the later save succeeded. Repeat in a published server. | User + Claude | Money after rejoin matches |
| 3.3 | XP and statistics save | Verified in Studio (real store, owner account); published server not yet | Same reload: totalXp 100 (Level 2), contractsCompleted 4, lifetimeEarnings 1200. | User + Claude | Values after rejoin match |
| 3.4 | Session locking | Blocked | Join the same account from two servers or devices one after the other, while the first session is still open. | User | The second join waits or kicks the first; no money is lost or duplicated |
| 3.5 | Duplicate payment prevention | Verified in Studio (mock store; Dec 17 real store: 4 jobs → exactly 4 `contract:StarterMove` ledger entries of $300, and abandons paid nothing) | Repeat in a published server: replay a completed job's actions. | Claude | One ledger entry per job (`transactions`) |
| 3.6 | Profile load failure | Verified in Studio (fault injection), not in a published server | A failed load must keep the player out of gameplay with a clear kick message. | Claude | Kick message observed |
| 3.7 | Migration v1→v2 | Not Started | No real v1 profiles exist yet. Confirm a fresh profile saves as version 2. | Claude | Saved profile `version = 2` |

## 4. Multiplayer

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 4.1 | Two simultaneous jobs | Blocked (needs 5.x and a 2-player session) | Studio Test → Clients and Servers, 2 players. Both accept, both finish. | User starts, Claude drives | Two trucks, two houses reserved, both paid once |
| 4.2 | Another company's boxes (test 9) | Not Started | Player B tries to pick up, load or drop Player A's box. | Claude | Refused; A's box state unchanged |
| 4.3 | Another company's truck (test 11) | Not Started | Player B uses the Drive prompt or sits in A's seat. | Claude | Ejected with "That's not your truck." |
| 4.4 | Disconnect during a shared session | Not Started | A leaves mid-job while B keeps working. | Claude | A's truck, boxes and house released; B unaffected |
| 4.5 | Store page wording | Not Started | Do not advertise multiplayer until 4.1–4.4 are Verified. | Claude | Description reviewed |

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

- **No map-edge barrier.** The baseplate ends at z = −256, about 24 studs south of the cross street. A truck driven off the edge is reset to its bay by the fall check. Its cargo stays loaded and the job continues. Players can still fall off on foot. Consider an invisible wall or a wider ground plane before launch.
- **House signs are collidable beside the road.** All four signs sit at x = ±16, 4 studs outside the main road edge (x ±12), and run parallel to it. A truck that drifted off the road at about 35 studs/s hit the House_02 sign. The speed sanity check then reset the truck twice to its last good position: harmless, but jarring. Consider making the signs non-collidable.
- **Fall reset ignores bay occupancy.** The reset teleports to the truck's own bay without an occupancy check. With several players a fallen truck could land on another truck. This needs a multiplayer test (4.x).
- **Abandon needs two taps** ("Tap again to abandon"). This is by design; it is noted here for testers.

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
| 9.1 | Description | Not Started | Draft; no unverified features. | Claude | Text in `docs/` |
| 9.2 | Icon (512×512) and thumbnails | Not Started | Concepts and Studio screenshots. | Claude drafts, User uploads | Uploaded images |
| 9.3 | Experience questionnaire / maturity | Not Started | Complete the questionnaire. | User | Rating shown |
| 9.4 | Public access | Not Started | Switch to Public on Dec 21. | User | Store page loads logged out |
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
