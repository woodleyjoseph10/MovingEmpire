# 8. Plan

Status on 2027-01-01: **all of Priority 1 is live** as version 141, with the statistics. The column "Now" describes version 140, before it.
Priority 2 and 3 wait for your yes. Revenue effects are hypotheses.

## Priority 1: now, no new products

| # | Now | Proposal | Reason | Expected reaction | Revenue | Work | What can go wrong |
|---|---|---|---|---|---|---|---|
| 1 | Walking against a parked truck makes the server measure up to 27 studs/s while it stands still. With the door open, the load falls out and stars and pay are lost; loading is refused with "Stop the truck" | `VehicleSystem.getSpeed` returns 0 without a driver (one line) | Reproduced; 5 stars became 1, about $446 became $254 | Fewer unfair losses | None directly; keeps players | Small | A truck rolling without a driver counts as standing. The speed check of drivers must be tested again |
| 2 | No statistics about the shop | `ShopStatsSystem` (**built**) | Without it every later step is a guess | None, invisible | None directly | Done | More messages to Roblox, limited per player |
| 3 | A bought pass is not worn | Button "Put it all on" after the purchase and on the card of an owned pass | Both buyers complained | The purchase feels finished | Small: fewer regrets, others see it | Small | Replaces chosen looks, therefore a button and not automatic |
| 4 | "Get a tow" and "VIP pass" show no price | Robux sign and price | 4 and 6 did not know it costs money | More trust | Small, may cost a few presses | Small | None known |
| 5 | Standard logo shows an empty square, Figure "None" a blue bar | Draw the real thing | 1, 3, 5 and 6 saw it | Looks finished | Small | Small | None known |
| 6 | "Professional Mover" sounds like help | First line says looks only | 3 and 6 | Fewer wrong expectations | Small | Small: text in game and on Roblox | None known |

## Priority 2: after two weeks of numbers, needs changes on Roblox

| # | Now | Proposal | Reason | Expected reaction | Revenue | Work | What can go wrong |
|---|---|---|---|---|---|---|---|
| 7 | Fleet 399, Midnight Gold 149 | 249 and 99 | Six of six and three of six: too expensive | More people consider it | Needs 1.6 and 1.5 times the buyers | Small: you change the prices | Earlier buyers paid more; say nothing misleading about a "sale" |
| 8 | No goal on the Cash page | "City Van: $486 to go, about 1 job" | 1, 2 and 4 pressed "+" when short | Clear decision | Open: it also shows when buying is not needed | Small | Honest text may sell less |
| 9 | Passes are the third tab, two below the fold | Passes first, all four visible | 3 and 4 had to scroll (1 too, in the round that was not counted) | Found sooner | Up a little | Small | Shop looks more like selling |
| 10 | No set below 99 | First Company Set, 79 | 29 to 49 was "fair" for 1, 5 and 6 | An easy first purchase | Up a little | Medium: a product that gives several looks, in one receipt | Hide it from owners of a piece |
| 11 | Three XP boosts | One, 19 | Nobody bought, value 2 at most | Less clutter | About none | Small | Bought boosts must keep running |

## Priority 3: later, one at a time

| # | Now | Proposal | Reason | Expected reaction | Revenue | Work | What can go wrong |
|---|---|---|---|---|---|---|---|
| 12 | The paid tow goes to base only | Choose base or pickup | Strongest wish of player 3 | Used on long drives | Up a little, small price | Medium | Feels like paying to skip the game. Never make drives longer for it |
| 13 | No black and gold uniform | Midnight Set, 179 | Player 5 | Collectors | Small | Medium: new clothing pictures | Needs item 10 first |
| 14 | No look can be earned by level | One free look at levels 5, 10 and 15 (**built** 2027-01-01: Open Road name plate, Trophy Burst, Boss Chair) | 4 and 5 | Looks get a meaning | None directly; keeps players | Medium | Must not copy a sold look |
| 15 | Each look is tried alone | Try a whole pass on the stage | 1 and 5 | Easier choice | Up a little | Medium | Loading time on phones |

Order of work if you agree: 1, 3, 4, 5, 6, all tests, your check, then a live version with the statistics. Price changes only after that, so the numbers stay comparable.

## What stays untouched

Receipts, saving, `EconomySystem` as the only writer of money, trucks, jobs and everything already bought. No purchase window opens by itself.
