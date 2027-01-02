# Best times

Status: approved by the owner on 2027-01-02. How it works now: "Special orders" in `docs/M3_PROGRESSION.md`.

## Why

A rush order is won or lost, and that is all. A record of their own gives players who know the jobs something to beat, without new windows or prizes.

## What the player sees

1. **Pay slip** of a rush order that earned the tip, one line:
   "0:33 left. Your first record!", "0:48 left. New record!" or "0:20 left. Your record: 0:48".
2. **Job Board**, a rush order for a job with a record: "Your record: 0:48 left. Can you beat it?" in place of the usual explanation.

## Rules

- The record is the time **left** on the clock, not the time taken: the clock already gives longer trips more time.
- One record per job type (template id); its versions share it.
- A missed rush order sets no record and shows no line. The same time again is not a new record.
- The server measures and saves it (`stats.bestRush`). A profile without it starts empty; no migration.
- No money, no XP, nothing for sale, no list of other players.

## Approaches

| | For and against |
| --- | --- |
| **Time left, per job type (chosen)** | Fair enough between short and long trips, and the same number the player watches during the job |
| Fastest time per job type | A short trip's record could never be beaten on a long one: the same Family Move got 253 to 344 s |
| Fastest time per job type and route | Fair, but the same route rarely comes back |
| List of the best players | Bigger, and players with a crew and every tool would always win |

## Known limits

Homes with long walks still leave less time. A crew, the Dolly and the Hand Truck make a record easier. Changing `RUSH_*` in
`Shared.Config.SpecialOrders` makes old records easier or harder to beat.
