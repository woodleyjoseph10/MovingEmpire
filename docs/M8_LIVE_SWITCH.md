# Live switch: putting the new city into Moving Empire

Written 2026-12-24. **Status: approved by the owner on 2026-12-24; parts A, B and C done: version 117 has been the published version since 2026-12-24, 9:00 PM. The owner played the live version the same evening: "The run went well" (part D). The switch is finished.**
Replaces the "set by hand" switch notes in `M8_CITY_PLAN.md`.

**Goal:** the live place "[NEW] Moving Empire" (place 93134686037234, universe 10789235694) runs the city in `citytest-sounds.rbxl` with
the current code and pay that fits the longer trips. Saved progress is kept, and there is a tested way back.

**Not part of this:** making the game public, the store page, the name, age questions, or Look Test Phone.

## What we know

| Fact | Source |
| --- | --- |
| The last recorded published version is 8, from 2026-12-17. It has the old map and none of M3 to M8, so this switch releases all of them at once | `RELEASE_CHECKLIST.md`; not checked again since |
| The game was private on 2026-12-17, so only the owner and invited people could play it | Same; check again in part B |
| Saved progress works in both directions: version 8 and the new code both use the store `MovingEmpire_Profiles_v1` and data version 2. The one new field (`recentPlaces`) is filled in when missing, and the old code leaves it alone | `Schema.luau`, `Migrations.luau`, commit `de2d151` |
| The city file already has streaming at 400 studs and lighting style Realistic, which scripts cannot set. `PrioritizeLightingQuality` could not be read by script: look at it in A2 | Read from the open file, 2026-12-24 |
| **The city file uses Roblox's old chat system** (`LegacyChatService`), because it was built by Rojo without a chat setting | Same |
| Trip lengths still match the planned pay rates after the 8 new Downtown places | Measured on the 62 places, 2026-12-24 |
| The code since M3 has never run on a real Roblox server with real saves, as far as the notes show: Studio tests use made-up saves, and the phone place was used for the frame-rate tour | `RELEASE_CHECKLIST.md` P-1 to P-7 |

## How: publish a finished file over the live place

| Way | For | Against |
| --- | --- | --- |
| **Publish a finished file over it (chosen)** | Exactly the file that was tested goes live, in one step, with its settings. Same route as the phone place (versions 13 and 15). The old version stays in Version History | Anything that exists only in the live place is replaced, so part B looks for that first |
| Rebuild the city inside the live place | Keeps everything else in the place | Team Create saves each half-finished step to Roblox; two settings must be set by hand; what goes live was never tested as a whole |

## Part A: prepare the file (does not touch the live game)

- [x] **A1. Pay rates (done 2026-12-24).** Change `payPerStud` in `src/shared/Config/Contracts.luau` and the job table in `docs/M3_PROGRESSION.md`. Base pay and XP stay the same.

  | Job | Rate now | New rate | Average trip, old and new | Average distance pay, old and new |
  | --- | --- | --- | --- | --- |
  | Neighborhood Move | 0.4 | 0.17 | 165, 399 | $66, $68 |
  | Family Move | 0.5 | 0.21 | 165, 399 | $83, $84 |
  | Shop Relocation | 0.5 | 0.5 | 300, 293 | $150, $147 |
  | Office Relocation | 0.6 | 0.385 | 259, 400 | $155, $154 |
  | Appliance Haul | 0.6 | 0.41 | 256, 371 | $154, $152 |
  | Estate Move | 0.8 | 0.38 | 287, 616 | $230, $234 |

- [x] **A2. Release file (done 2026-12-24; all points below pass, 143 of 143 scripts equal the repo).** Copy `citytest-sounds.rbxl` to `release-m8.rbxl`, put the new `Contracts` in it, and set `TextChatService.ChatVersion` to
  `TextChatService` in the Properties window (scripts cannot). Pass: every script equals the repo, no `PhoneTest` script, all 62 job places, 6 truck
  bays, streaming radius 400, lighting style Realistic, `PrioritizeLightingQuality` off.
  The chat setting is now also in `tools/city/copy.project.json`, for future rebuilds.
- [x] **A3. Checks.** Done 2026-12-24: the validation commands and all 291 unit tests pass in the release file.
  Two-player test 2026-12-24 (trucks moved by script, not driven): Neighborhood Move, Park 1 to Elm 4, 6 pieces, $656; Family Move, Lake 3 to Park 2,
  10 pieces, $1,155. Each paid once and to the dollar at the new rate; no errors, no violations, nothing left behind.
  Chat: the current system is on and each player's own message goes out. Roblox does not let two made-up test players chat with each other, so that is checked in part D.
  **Found and fixed:** a delivered piece was solid and cannot be picked up again, so an armchair put down in a doorway (Elm 4) shut its player in the room; walking and
  jumping did not help. Delivered pieces no longer block anyone (`FurnitureSystem.restAt`). Tested in a second two-player run: an armchair delivered into a doorway
  of Elm 2 lets its player walk out in about a second (made solid again for comparison: shut in), it looks the same, and the job paid once ($649).
- [x] **A4. Commit M8 on `development`** (approved by the owner 2026-12-24, no push), so the live version can always be traced to one commit.

## Part B: look at the live game and back it up (owner's yes to open it; nothing is changed)

- [x] **B1.** Before opening, make sure Rojo does not connect to that window: its live sync would write new code into the live place. Dismiss its message.
- [x] **B2. Full backup.** Open the live place, save a complete copy to `backups/live-full-<date>.rbxl`, and open that copy to prove it works. The backup of
  2026-12-22 holds only the map, not the scripts or settings.
- [x] **B3. Write down** the newest and the newest *published* version numbers (Version History), private or public, max players, chat version and devices.
  I cannot read these through Roblox's web service at the moment (permission not granted), so they are read in Studio or by the owner in Creator Hub.
- [x] **B4. Compare** the copy with `release-m8.rbxl`: every service's contents and settings. Anything found only in the live place is shown to the owner
  before going on. Expected: the old map, the old asset library and Rojo's leftover `__Rojo_SessionLock`.
- [x] **B5.** Close the live window.

### What part B found (2026-12-24)

- **Backup:** `backups/live-full-2026-12-24.rbxl` (632,629 bytes, sha256 `37a07d69…`, not tracked by git). A copy of it was opened and has the same parts, scripts and
  lighting objects as the live place (same counts and checksums in every service). The release file as tested by two players: `backups/release-m8-bd48db0-2026-12-24.rbxl`.
- **Players would get version 8**: Version History marks it "Published". Versions 2 and 6 are "Previously Published". Version 8 is also the way back.
- **Saved but never published:** versions 9 to 116. The newest content is unfinished M8 code of 2026-12-22 (129 scripts, no single commit) on the old map: Rojo was connected to the
  live window that day and Team Create saved it. So never press Publish in the live window itself: that would release this mix.
- **"Download a Copy" saves to Roblox first**: it made version 115 from the unchanged contents, and 116 followed four minutes later. Nothing was edited or published.
- **Only in the live place:** the old map and old models, a `SpawnLocation` directly in Workspace (the release has its own in the depot), sky and light effects
  (`LightingSystem` makes its own). Nothing that has to be kept. `__Rojo_SessionLock` is gone. Nobody else was editing.
- **Settings that differ** (live, then release): respawn time 3 s, 5 s; farthest camera zoom 128, 400; jump by height 7.2, by power 50 (a little lower); streaming radius
  1024, 400 and lighting Soft, Realistic (both chosen for M8). The first three were leftovers of the file's defaults: on the owner's
  yes, `release-m8.rbxl` and `tools/city/copy.project.json` now use the live values. Exact copy of that file: `backups/release-m8-final-2026-12-24.rbxl`.
- **Experience settings:** Team Create on, voice chat and camera on, HTTP requests off, Studio access to API services on, third-party sales and teleports off.
- **Creator Hub** (read in the owner's signed-in browser, nothing changed): private, only the owner and collaborators; 0 visits; max players 6; devices desktop, mobile, tablet
  and VR on, console off; all ages, all regions, free, no private servers.
- **Before it can go public** (Creator Hub's own list, not part of this switch): game details, content rating questionnaire. For players under 16 also 100 highly engaged
  players and a refundable fee of 1,000 Robux.

**Stop if** the game is public, someone else is editing it, or B4 finds something we do not understand.

## Part C: publish (its own yes from the owner, on the day)

- [x] **C1.** In the `release-m8.rbxl` window: File, Publish As, choose Moving Empire, choose its existing start place, Overwrite. Version note: "M8 new city" plus the commit.
- [x] **C2.** Roblox will probably ask to give Moving Empire access to the uploaded models and images ("Grant Permissions and Publish"), as it did for the phone place.
  The yes for part C must cover this. Any other question from Roblox (age, audience, price): stop and ask the owner.
- [x] **C3.** Close that window without saving. After Publish As it belongs to the live place, so a save would go to Roblox.
- [ ] **C4.** Restart old servers if any are running (Creator Hub, Server management, "only servers with outdated versions").

### What part C did (2026-12-24)

- `release-m8.rbxl` (commit `4d3e51b`, sha256 `d15db77d…`) is published as **version 117**; access to the uploads was granted. Studio showed no field for a version note, so there is none.
- Checked afterwards on Roblox: version 117 is the published one, the game is private, max players 6, same devices. All 1,736 models and 21 sounds load for this game.
- Studio's log shows 130 refused requests ("too many requests") to `publish/v1/Scripts`, and its "Applying script changes" message never closed. The phone publish of the same day had the same
  130 and ran well on the phone, so they are probably Studio's separate history per script. The owner's live job was fine, so the scripts do run.
- C4 was not needed: the owner joined and reported no problem.

## Part D: check the live game (owner plays, about 10 minutes)

| Check | Pass |
| --- | --- |
| Join from the Roblox app, not Studio | New city, no missing models or grey shapes |
| Money, level and trucks | Same as noted before the switch |
| One full job | Paid once, the amount matches the job card |
| Leave, wait 10 seconds, join again | Money and XP are kept |
| F9 console, Server and Client | No red errors and no `[DebugHooks]` line |
| Settings | Still private, max players still 6, chat works between two real accounts |
| One full job on the phone | Can be finished with touch controls; runs smoothly |

**Result (2026-12-24):** the owner played one job in the live version: "The run went well." The checks were not reported one by one, so the phone job and the chat between
two real accounts are not confirmed. Their remark: the truck disappears when the job is done, which takes away the point of building a company.

## Going back

1. Creator Hub: Moving Empire, Configurations, Places, Version History, Restore the published version noted in B3. If that fails, open the full backup from B2.
2. Restoring does not publish. Open the place in Studio and publish it, then restart the old servers.
3. Saved progress stays. Money and XP earned in the new city are kept; the old version simply does not show things it does not know.

Go back if players cannot join or lose progress, a job pays wrongly or twice, or the game is unplayable on a normal phone. Smaller faults are fixed forward.

## Still open afterwards, before the game goes public

- A slower phone, and rain on a phone. Neither blocks this switch while the game is private.
- Touch, tablet and gamepad runs of a full job; saves and locking on a real server (P-1 to P-7 in `RELEASE_CHECKLIST.md`); age questions.
- `STORE_PAGE.md` describes the old game (four houses, boxes only, $300 a job) and needs a rewrite, with new pictures.

Sources: Roblox documentation on [publishing](https://create.roblox.com/docs/production/publishing/publish-games-and-places),
[version history](https://create.roblox.com/docs/projects/version-history) and [updates](https://create.roblox.com/docs/projects/update-games).
