# Moving Empire — Release Checklist

Targets: private release candidate **Sat Dec 19, 2026**, final RC **Sun Dec 20**, public release **Mon Dec 21**.

Statuses: **Not Started**, **In Progress**, **Blocked**, **Verified**.
An item is **Verified** only with the evidence listed, gathered in Studio Play or a published server.
Unit tests alone never verify an item.

Last updated: Thu Dec 17, 2026 (truck-spawn obstruction fix).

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
| 1.1 | Durable copy of `MovingEmpire.rbxl` | Not Started | Copy the place file outside the repo and outside temp folders (cloud drive or external disk). The only copy today is in a temp scratchpad, which can be cleared. | User | Path of the copy, plus its size and date (171 KB or newer) |
| 1.2 | Backup before every place edit | Not Started | Before each Studio save that changes `Workspace.District`, copy the file to `backups/MovingEmpire_<date>_<step>.rbxl` in the durable location. | Claude (asks the user for the location) | Backup file listed before each edit is reported |
| 1.3 | Cloud version history | Blocked (needs 2.1) | After the private publish, confirm Roblox keeps place versions (Asset Manager / Version History). | User | Screenshot or version number |
| 1.4 | Code committed and reviewed | In Progress | Commit each release change on `development` after the validations and the review. Do not push. | Claude | `git log`, clean `git status` |

## 2. Private publishing and Roblox configuration

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 2.1 | Publish as a new private experience | In Progress (published as placeId 93134686037234; Private not yet confirmed by the user) | File → Publish to Roblox → **new** experience, privacy Private. Do not publish over Reel Rift or Bunker Boss. | User | `list_roblox_studios` shows Moving Empire with a placeId and `persistedToCloud: true` |
| 2.2 | Studio Access to API Services | In Progress (Play log on Dec 17 shows API services available, backend `Access`; awaiting user confirmation) | Game Settings → Security → enable, for this experience only. | User | Play log no longer says "Roblox API services unavailable" |
| 2.3 | Server size | Not Started | Set Max Players to 6 (4 houses, 6 truck bays). | User | Game Settings screenshot |
| 2.4 | Avatar / genre / devices settings | Not Started | Pick the genre. Enable Computer, Phone, Tablet, Console only after section 7 passes on them. | User | Settings screenshot |
| 2.5 | Input Action System setting | Not Started | Confirm the G-to-drop action works in a published server. There is a button fallback if the system is missing. | Claude + User | G drop works in a published test |

## 3. Real DataStore persistence (published private place, test accounts only)

| # | Item | Status | Action / test | Owner | Evidence for Verified |
|---|---|---|---|---|---|
| 3.1 | Profile creation | In Progress (Dec 17: the Studio owner account loaded through the real store, backend `Access`, money 0; no rejoin or test account yet) | First join on a fresh test account. | User joins, Claude checks | DebugHooks `status` in Studio (or server log): backend `Access`, money 0, level 1 |
| 3.2 | Money saves | Blocked | Finish one job, leave, rejoin. | User + Claude | Money is $300 after rejoin |
| 3.3 | XP and statistics save | Blocked | Same session as 3.2. | User + Claude | After rejoin: totalXp 25 and contractsCompleted 1 |
| 3.4 | Session locking | Blocked | Join the same account from two servers or devices one after the other, while the first session is still open. | User | The second join waits or kicks the first; no money is lost or duplicated |
| 3.5 | Duplicate payment prevention | Verified in Studio (mock store) | Repeat in a published server: replay a completed job's actions. | Claude | One ledger entry per job (`transactions`) |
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
| 5.0 | Prerequisites | Blocked | 1.1 done and 2.1 done (confirmed by the user). | User | User confirmation |
| 5.1 | Six truck bays | Not Started | `Depot.TruckSpawns` Spot1–Spot6 (see "Expansion spec" below). | Claude | Server log has no District warnings; screenshot |
| 5.2 | House_02, House_03, House_04 | Not Started | Clone the House_01 layout with the required names (see spec). | Claude | `District.getProperties()` returns 4 |
| 5.3 | Each house playable solo | Not Started | Force each house by reserving the others, then play the full job. | Claude | Paid job at each house |
| 5.4 | Bay obstruction | Verified (Studio, 1 player, 2 bays) | Done: before spawning, the bay footprint (10 studs high, starting 0.5 above the floor) is checked for collidable parts; player characters are ignored. Studio Play, Dec 17: **A** no blockers → truck in Spot1, resting at y 0.48 (no false positive). **B** an anchored stand-in truck parked in Spot1 → new truck in Spot2, stand-in untouched. **C** stand-ins in Spot1 and Spot2 → accept refused with "No truck is free right now. Try again in a moment.", house released, no boxes left, stand-ins untouched, offer still available. **D** stand-ins removed → truck in Spot1 again. Recheck with 6 bays after 5.1, and with a real second player's truck in 4.1. | Claude | Recorded above |
| 5.5 | Destination crowding | Not Started | Up to 4 trucks at Oak Street Home. Decide: keep one shared pad, or add Destination_02 (small code change). | User decides | Decision recorded; 4.1 passes |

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
- **Bay obstruction (fix needed, small):** a free bay *record* can still be physically blocked by another player's truck parked there. Add an overlap check (`GetPartBoundsInBox` against `Workspace.Vehicles`) in `VehicleSystem.spawnTruck`.
- **Shared destination:** every job uses `destinations[1]`. Four trucks fit on the 40 × 40 pad, but box drops can collide. If 4.1 shows crowding, add Destination_02 and pick the destination with the fewest active jobs (about 10 lines in `ContractSystem.accept`).
- **Offer availability** only checks for a free house. That is fine while bays (6) outnumber houses (4).
