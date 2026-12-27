# Moving Empire: launch checklist

Rewritten 2026-12-26 for version 118, brought up to **version 121** (shop, new screens, phone layout) and **version 122** (music, job arrows, menu buttons on the left) the same day. The December 17 checklist for version 8, with its Phase 1 and Phase 2 results, is in git: `git show cad7f62:docs/RELEASE_CHECKLIST.md`.

**Verdict: not ready to go public.** The game itself is stable; one blocker is open (B4, the owner's steps on Roblox). The old date, December 21, has passed and there is no new one.

## Blockers

| # | Blocker | Who | Done when |
| --- | --- | --- | --- |
| B1 | **Phone screens are too small to read and tap** (see "Phone layout"). **Done 2026-12-26:** live in version 121, owner on a real phone: "All good" | Done | No text under 11 px and no button under 40 px high on an 800 × 360 phone; nothing off the screen; the thumbstick area is free while a job is on |
| B2 | **Joining twice with the same account.** **Done 2026-12-26** in version 121, owner: the computer dropped out and the money was right at the end | Done | The five steps below pass |
| B3 | **A full job on a real phone.** **Done 2026-12-26** in version 121, owner: "All good" | Done | One job from Accept to paid with touch only |
| B4 | **Roblox's own release rules**: age check, first rating question, and more for players under 16 | Owner | See "What only the owner can do" |

Done on Roblox 2026-12-26: VR off, description, icon and pictures. Not a blocker, but do it before going public: one person who has never played finishing a job without help.

## The live game (read from Roblox 2026-12-26)

| Setting | Now | For launch |
| --- | --- | --- |
| Published version | 124 (2026-12-26, 6:06 PM); the owner played one job | 124 or newer |
| Who can play | Public for ages 16+ (seen on 2026-12-27 at 1:59 AM; still private at 1:46 AM) | Public, the owner's decision |
| Max players | 6 (six lots) | 6. Never higher: there is one lot per player |
| Name and description | "[NEW] Moving Empire", new description, genre Simulation, Tycoon | The same (the owner keeps "[NEW]") |
| Devices | Computer, phone and tablet; VR and console off | The same. Console stays off: the job board needs work for a gamepad |
| Voice chat | On | Owner decides; the game does not need it |
| Rating | 13+ | Set by the questions Roblox asks at release |

## What has been checked

| Area | State | How we know |
| --- | --- | --- |
| Jobs, pay, trucks, upgrades with two players | Good | Two-player test of the release file, 2026-12-25 (`COMPANY_BASE.md`, piece 6) |
| Someone else's boxes, truck, lot and sign | Refused | Same test |
| Leaving in the middle of a job | Everything is released, the other player goes on | Same test |
| Money, level and trucks in the live game | Good | Owner in version 118 and again in version 121: "Yes, all good" |
| Shop: 40 products, 4 passes | Pays out once each and is kept after a reload, in test files. **A real purchase was never made.** The live game sees all 4 passes as the owner's (Roblox gives a creator their own passes) | Two-player test of the release file and the owner in version 121, 2026-12-26 |
| Leaving and joining again | Good in the private phone place (two visits), and in the live game on two devices with one account | Phone runs 2026-12-25; owner in version 121, 2026-12-26 |
| Saving code | Good, read 2026-12-26 | One server owns a save at a time; a save that cannot load keeps the player out with a message instead of starting from zero; saves every 2 minutes, on leaving and when a server closes |
| Requests from players | Good, read 2026-12-26 | Every one is counted, limited and checked on the server; test hooks refuse to run outside Studio |
| Speed on the owner's phone | 60 fps in 16 views | Phone runs 2026-12-25, dry and by day |
| First minutes | A welcome card, steps for the first job, a card after it | In the code; no new player has tried it |
| Tablet layout | Good on an iPad (1180 × 820) | Imitated in Studio 2026-12-26, layout only |
| Six players at once | **Not tested** | Never more than two |
| Gamepad | **Not tested.** Driving, picking up, the Company menu and Put down have buttons. The job board does not take the focus by itself, so "Accept job" needs Roblox's own selection mode | Code, 2026-12-26 |
| A slower phone, rain on a phone | **Not tested** | |

## Phone layout (measured 2026-12-26)

The real interface code on imitated phones in Studio, with Roblox's thumbstick area and jump button drawn in. Not a run on a real phone.

| | Samsung A06 (800 × 360) | iPhone 13 (844 × 390) | iPad |
| --- | --- | --- | --- |
| Smallest text | 7 px | 7 px | 12 px |
| "Accept job" | 157 × 22 px | 157 × 22 px | 262 × 36 px |
| "Return to base" / "Abandon job" | 175 × 25 px | 175 × 25 px | 292 × 42 px |
| "Put down" | 132 × 32 px | 132 × 32 px | 220 × 54 px |
| "Company" | 90 × 31 px | 90 × 31 px | 150 × 52 px |
| Job board covers the thumbstick area | 59%, and its top is off the screen | 50% | 44% |
| Driving help line | Lies over the thumbstick area and the jump button | Over the thumbstick area | Fine |

- **Cause:** `Widgets.autoScale` shrinks everything to 60% on a phone, text and buttons alike. The Company menu does not use it and is readable.
- **Fixed on 2026-12-26 and live in version 121.** The owner played a job with it on a real phone the same day: "All good". Phones get their own layout (`Widgets.isCompact`).
  Measured again with room kept free for Roblox's 58 px top bar: smallest text 12 px, smallest button 42 px high, nothing off the screen. In the thumbstick area
  the job panel now covers 2% (19% during the guided first job; the opened details cover more). The Job Board is a window that opens with a button. Computers keep their layout.
- A message at the top covers part of the Company button.
- The cross on the Company menu's close button shows as a Roblox logo (the character ✕ is drawn that way).

## Tests for the owner

**B2, joining twice** (after a job, so there is money to compare):

1. Join on the computer. Note money, level and trucks. Take a job, but do not finish it.
2. Without leaving, join with the **same account** on the phone.
3. Pass: the computer is sent out; the phone shows the same money, level and trucks. The unfinished job is gone, which is right.
4. Finish one job on the phone. It is paid once.
5. Leave, wait 10 seconds, join on the computer: the money from step 4 is there.

**B3, a job on the phone:** touch only, from the job board to paid: accept, walk, get in, drive, load, put something down, unload. Note everything that is hard to hit or read.

Reading a save directly from Roblox is not possible for Claude: the request was refused on 2026-12-26 (no permission given). The steps above do not need it.

## What only the owner can do

Roblox's rules as of 2026-12-18 ([Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select), [publishing](https://create.roblox.com/docs/production/publishing/publish-games-and-places)).
They apply to every release, also to an update of a public game.

**To let in players of 16 and older:**

1. An age check on the Roblox account (face scan or ID). Shown as complete on 2026-12-26.
2. Answer two questions, whether the game has content best for 16+ or for 18+. It has none, so the answer is **No** twice.

**To let in everyone, also under 16**, on top of that:

1. Verify the account: ID for 18 and older, face scan for under 18. Turn on two-step verification. Both shown as complete on 2026-12-26.
2. Either Roblox Plus or Premium for two months in a row, or a one-time fee of 1,000 Robux for this game. Roblox pays it back under its conditions.
3. The whole questionnaire, with a rating of Minimal, Mild or Moderate.
4. The game starts with players of 16 and older only. It opens to younger ones after 100 of them, active and age-checked, have played it within 60 days, and Roblox has looked at it.

So a public launch reaches players of 16 and older **first**, whatever we do. The paid shortcut costs 50,000 Robux; not needed.

**Also the owner's:** voice chat yes or no, and switching to Public.

## Order

1. Claude: phone layout (B1), look first, then a two-player test.
2. Claude: new store text, questionnaire answers and picture ideas in `STORE_PAGE.md` (written 2026-12-26).
3. Done 2026-12-26: published over the live game, still private (version 121).
   Version 122 (music, job arrows, menu buttons on the left) followed the same day at 5:11 PM, without a player test before it (owner's choice). The owner on the live game: "All good".
   Version 124 (truck door, rating, working crew, starter jobs) followed at 6:06 PM, also without a player test (owner's choice). The owner played one job in the live game: "Went well", and on 2026-12-27: "All the new feature work perfectly".
   Version 125 (2026-12-27, 12:54 AM) keeps the load inside the closed truck. Checked in Studio with every truck packed full; not played before it went live.
   The owner's look at the live game was good. A real purchase is left out (no Robux to spend): watch the first sale after launch.
4. Owner: B3 and B2 (both done 2026-12-26).
5. Owner: one new player tries it; the account steps above.
6. Owner: Public. Afterwards join once while it is public, finish a job, and look at the error report in Creator Hub.
