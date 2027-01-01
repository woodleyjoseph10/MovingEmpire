# Keeping players: first minutes, celebrations, drivers

Built 2026-12-30 on the owner's seven wishes; live since the same day (version 134), the 3D scenes and the title font since 2026-12-31 (version 136), the daily roll since the same day (version 137), its button since the same day (version 138).

## What the numbers said (Creator Hub, 2026-12-30)

Of 100 new players about 80 still play after 30 to 60 seconds, 62 after 1:30, 50 after 2:00, 27 after 5:00 and 9 after
12:00. About 2 in 100 come back the next day. Reasons found by playing the start as a new player:

| Problem | Now |
| --- | --- |
| Nothing covered the city while it loaded | `LoadingController` with tips |
| A wall of text, then a board with a choice | A picture card with one button: "Start my first job!" |
| Drive to a house before anything happens | The first job is loaded at the company's own lot (`PropertySystem.atBase`), the truck door works itself |
| First reward after minutes, level 2 after two jobs | The first job and its goal give level 2 and a big reveal |
| No picture of where they stop | `AnalyticsSystem`: a funnel of 10 steps on the Creator Hub |
| No reason to come back tomorrow | A daily gift (since 2026-12-31 a daily roll of the dice), and drivers that work alone |

## How long players wait

Nobody knew how long it takes until a player can move, and Creator Hub has no chart for it. `AnalyticsSystem` sends two custom events (Creator Hub, Analytics, Custom events):

| Event | When | Number |
| --- | --- | --- |
| Loading finished | The door of the loading screen is open and the character stands | Seconds since the player connected to the server, 120 at most |
| Left while loading | The player left before that | The same |

Both carry the device (Phone, Tablet, Computer, Console; "Unknown" for those who left), the wait in groups (0-5 s to 60+ s, because Creator Hub shows averages only)
and whether the company is new. The server has the clock; the client only says "I can move" and its kind of device (`LoadReport`, counted once per visit).
Not in it: the time between pressing Play and reaching the server, which the game cannot see. Studio sends nothing.

What to look at: the share of "30-60 s" and "60+ s" on phones, and "Left while loading" against "Loading finished".

## Rules

- **Big moments** are scenes in `UI/Reveal.luau` on the 3D stage of `UI/Stage.luau`: a truck backs in, something knocks on its door from inside, a lamp on the roof
  lights for each rank, and the door flies up (the look: "Big moments" in `STYLE_GUIDE.md`). `RevealController` queues them, from
  confirmed state only, and never while someone sits in a truck. A scene is drawn from its time alone, so every moment can be
  looked at in a preview. One press skips the knocking, the next closes.
- **Nothing in the truck is for sale, and only the daily roll is random.** Everything else shows what the player has already earned.
- **Ranks** (`Shared.Config.Ranks`) are names and colours by level, for show only.
- **Drivers on their own jobs:** `Shared.Logic.Dispatch` (rules) and `DispatchSystem`. One driver and one spare truck per trip;
  210 s + 25 s per job level, 10 % less per skill above 1; pay 45, 55 or 65 % of the job by skill, a quarter of the XP. A truck or driver that is away
  is missing everywhere else (bays, crew at jobs, bonuses). "Repeat" goes on only while the owner plays; of the time away
  only the running trip is paid.
- **Daily roll:** `Shared.Logic.DailyGift`, days of UTC, from the second finished job on. Two regular white dice wait
  in front of the truck and roll at a tap anywhere (owner's wish: no boxes); every dot pays (level 3: $40 on day 1, $120 from the 7th day in a row on), doubles count twice. An average throw pays about 17 % more than
  the fixed gift it replaced. The server throws, saves and pays when it is asked, before the dice are seen: leaving gives no second try. It rolls by itself for a
  player who is away. It shows by itself once; the dice button on the left opens it again, or shows the time until the next one (midnight UTC, `DailyGift.countdown`;
  the server then tells everyone who is playing). Roblox forbids betting of any kind, so nothing is ever staked, no roll, second try or better odds is ever sold, and nothing looks like a casino.
- **Neighbours:** a lot without a player belongs to a company of the city (`NEIGHBORS` in `LotSystem`), with a bigger office and
  parked trucks. `OwnerUserId` stays empty there.
- **Phones** (`PhoneController`): no bloom, sun rays or moving clouds, less haze, no shadows of things under 5 studs; all shadows go
  only when the frame rate stays low.
- **Arriving:** a truck on the street in front of a place is there (`Zones.STREET`). The arrows end on the road: before this, 110 of 248
  ways ended without "arrived" (`Route_Test` checks all places in the place file).
- **The pad** (`UI/Waypoint.luau`) only shows a good place at the drop-off; anywhere on the lot counts.
- **The first job cannot go wrong:** its door works itself, nothing falls out, and it counts 3 steps instead of 5.
- **The first money comes with the first box,** not after the drive: $20 for each of the three boxes of the first $300 job, part of its pay
  ("A fifth of the pay" in `docs/M3_PROGRESSION.md`).
- **Three screens between the first and the second job, not five:** pay slip, level-up, "Buy your first tool!". Both buttons of that card start the
  next job (`ContractController.takeNext`): no scene for the tool, no Job Board. The board comes after the second job.
- **The first drive is the shortest there is:** lots are handed out in the order of `CityLayout.LOT_ORDER` (shortest drive to a home first) and the home is chosen by the
  drive, not the straight line (`PropertySystem`). Before, a player alone on a server got Lot 1 and drove 725 studs; now Lot 4 and about 200.
- **A new company starts beside the back of its truck** (`SpawnSystem`, `BESIDE_BOXES`), looking at the place of the first boxes. From the normal spawn point the truck hid them.
  The customer stands behind the row (`JobNpcSystem`), never between the player and the boxes.
- **A truck between the camera and the player turns see-through** (`TruckGhostController`).
- **Before the drive "Unload" is a longer press**, because the same key loads.
- **Window frames are buttons** (`UI/Window.luau`): a plain picture lets taps through to the dark part, which closed the window.
