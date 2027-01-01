# Special orders

Status: approved by the owner and built on 2027-01-01. How it works now: "Special orders" in `docs/M3_PROGRESSION.md`.

## Why

From level 3 on, players get new trucks, tools and bigger jobs, but every job plays the same way. From level 6 to 9 it takes about 12 Downtown jobs,
and after level 12 no new kind of job comes. Special orders make single jobs feel different, with the jobs and places the game already has.

## What the player sees

1. From **level 3** on, one job on the Job Board wears a coloured tag: "RUSH ORDER +25%" or "FRAGILE ORDER +25%", with one line that says what to do.
2. **Rush:** the clock starts when the first item is picked up, not when the job is taken. All items must be delivered before it is over. The job card shows
   the time left.
3. **Fragile:** the load can take three hits. A hard crash with items in the truck is one, an item that falls off is one. The job card shows what is left.
4. **Made it:** the tip, 25% of what the job pays, is its own line on the pay slip.
   **Missed it:** the card says so once, calmly, and the job goes on as a normal one with its normal pay. Nothing is taken away.
5. 3 to 5 minutes after a special order was finished or given up, another job gets a tag. The two kinds take turns.

Players at levels 1 and 2 see none of this.

## Rules

- The tag belongs to the place on the board and goes as soon as the job is taken. Somebody who gives the job up finds it again without a tag: no second try
  by starting over.
- Only a job the player can do now (level, permit, truck) gets a tag. If there is none, the tag waits.
- The tip counts from the pay after rating, bonuses and wages. No extra XP.
- The server has the clock and counts the hits. The client only shows them.
- Towing is allowed; the clock goes on. A tow or a reset of the truck by the server is never a hit.
- Nothing about it is for sale: no time, no hits, no second try.
- The board and the tag are not saved, as today. Joining again gives a new board, with a tag.

## Numbers to start with

| What | Value | Why |
| --- | --- | --- |
| Tip | 25% of the pay | With a pause of 3 to 5 minutes about every second job can be special: at most about 12% more money per hour |
| Rush time | 60 s (90 s since the measurements of 2027-01-01) + 18 s per item + the way by road at 45% of the truck's top speed | A guess; to be measured in play, alone and without crew. An ordinary careful run should have about a quarter of the time left |
| Hard crash | 16 studs/s or more lost within 0.2 s | The best brakes lose about 8 in that time |
| Hits | 3 | One mistake and one stutter of a phone are forgiven |

All of them live in one config file.

## Goals

Two new goals: "Finish 3 special orders" after the Family Moves ($600, 40 XP) and "Finish 10 special orders" after the Office Moves ($3,000, 100 XP).
They count finished special orders **with or without the tip**: goals come one after the other, so a goal somebody cannot manage would block all later ones.
The number is saved as `stats.specialOrders`; a profile without it starts at 0.

## Approaches

| | How | For and against |
| --- | --- | --- |
| **A. A tag on a job of the board (chosen)** | `JobBoard` marks one offer, `ContractSystem` carries it along | Every job type works at once; little new code |
| B. Job types of their own in `Contracts` | Ten more templates | Each needs its own load, text and balance, and goals for "Family Move" would not count them |
| C. A challenge offered during a job | A question on the screen while driving | Another window, and the owner wants fewer |

## Parts

- `Shared.Config.SpecialOrders`: kinds, texts and the numbers above.
- `Shared.Logic.SpecialOrder`: pure rules (time for a job, what a hit is, has the player made it, tip).
- `Server.Logic.JobBoard`: gives out, takes away and times the tag.
- `ContractSystem`: takes the tag along with the job, runs the clock, pays the tip through `EconomySystem` with its own reason, once.
- A small server system that watches trucks on fragile orders, next to `SpillSystem`.
- `ContractPanel`, `ContractController`, `RevealController`: tag on the board, line on the job card, line on the pay slip.
- `Objectives`, `ObjectiveLogic`, `Schema`: the new kind of goal and its number.

## Checks

- Unit tests: time, hits, tip, tag (one at a time, never below level 3, gone when taken), old profiles, goals.
- Play with two test players: a rush made and missed, a fragile order with a crash and with hard braking, giving up, towing. Ledger: the tip is paid once.
- A simulated stutter while braking must not use up all three hits.
- A phone-sized screen; then the text list for the translations is made again and has to be uploaded again.

## Not in it

Special orders with other players, other kinds (night, heavy), a list of best times, statistics in Creator Hub, anything to buy.

## Known risks

- The driver's own device moves the truck, so a cheater could hide a crash. They would win a 25% tip and nothing else.
- Rush may tempt players to drive faster than they can steer. It is always a choice: the other jobs stay on the board.
