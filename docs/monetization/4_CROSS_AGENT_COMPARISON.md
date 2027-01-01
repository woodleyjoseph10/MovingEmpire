# 4. Comparison of the six players

Numbers come from `dataset.json` (table per offer: `dataset.csv`). Six simulated players are a way to find problems and ideas. They are not a sample of
real players, and no percentage here predicts one.

| Player | Spent | Left | % | Bought | Considered of reported | Shop opened at | First purchase | Jobs |
|---|---|---|---|---|---|---|---|---|
| 1 Value-conscious | 0 | 500 | 0 | nothing | 4 of 11 | 632 s | - | 3 |
| 2 Progression-focused | 49 | 451 | 9.8 | FundsMedium 49 | 6 of 9 | 465 s | 777 s | 4 |
| 3 Convenience-focused | 0 | 500 | 0 | nothing | 3 of 10 | 648 s | - | 4 |
| 4 Competitive, higher spending | 299 | 201 | 59.8 | VIP 299 | 7 of 10 | 799 s | 877 s | 2 |
| 5 Social and cosmetic | 299 | 201 | 59.8 | VIP 299 | 4 of 11 | 465 s | 465 s | 3 |
| 6 Reluctant non-spender | 0 | 500 | 0 | nothing | 11 of 11 | 677 s | - | 2 |

| Kind of offer | Saw it | Considered | Bought | Robux | Value 1-5 (best) | Necessity 1-5 |
|---|---|---|---|---|---|---|
| Pass: VIP | 6 | 4 | 2 | 598 | 3 (5) | 1 |
| Pass: Fleet | 6 | 4 | 0 | 0 | 2.2 (4) | 1 |
| Pass: Pro | 6 | 5 | 0 | 0 | 2.5 (4) | 1 |
| Pass: Branding | 6 | 4 | 0 | 0 | 2.3 (4) | 1 |
| Cash | 6 | 5 | 1 | 49 | 2.3 (4) | 1.2 |
| XP boost | 6 | 4 | 0 | 0 | 1.9 (2) | 1 |
| Tow | 6 | 4 | 0 | 0 | 1.7 (2) | 1 |
| Truck paint | 6 | 4 | 0 | 0 | 2.2 (4) | 1 |
| Company looks | 6 | 1 | 0 | 0 | 1.8 (3) | 1 |
| Personal looks | 6 | 1 | 0 | 0 | 1.9 (3) | 1 |

"Considered of reported" counts the lines in a player's report; some lines hold several products. The list of offers in the
dataset repeats such a line once per kind, so it has more rows than the 62 here. The value and need are averages of what the
players said (1 low, 5 high).

## Totals (simulated)

| Measure | Result |
|---|---|
| Robux handed out / spent / left | 3,000 / 647 (21.6%) / 2,353 |
| Players who bought something | 3 of 6 |
| Purchases | 3: VIP twice, Medium Funds once |
| Average purchase | 216 R$ (two of 299, one of 49) |
| Offers reported / considered / bought | 62 / 35 / 3 (8.6% of the considered ones) |
| Wanted to buy but did not complete | none; the test wallet delivered every purchase that was asked for |
| First shop visit | 465 to 799 s, middle 640 s |
| First purchase | 465, 777 and 877 s |

Each player was asked to look through the whole shop after two or three jobs. So "saw it: 6 of 6" and the visit itself say nothing about how
many real players would open the shop.

## Observed (server log and screen)

- No purchase for 32 of the 32 single looks, the 3 XP boosts, the tow, and the passes Fleet, Pro and Branding.
- Nobody saw a Robux price before opening the shop. Two players met the "Get a tow" button first and it showed no price.
- After VIP was bought, nothing of it was worn. Both buyers had to press Use slot by slot.
- The one cash purchase came seconds after a big purchase, with $117 left and a clear next goal (the $800 Mover).

## What the players said (opinion)

- **No pressure**, six of six. "Everything here is optional" was quoted as a good thing by players 1, 2, 3, 5 and 6.
- **Cash and boosts are "a shortcut"**, six of six for cash. They compared 19 R$ = $400 with one job (about $430 to $530) or one dice roll ($90 to $720).
- **Fleet at 399 is too expensive**, six of six (player 4: mildly). VIP at 299 is fair for 4 and 5, too expensive for 1, 3 and 6.
- **Midnight Gold at 149** is too expensive for 1, 4 and 6, fair for 5.
- **Pro and Branding** are "good bundles, later" for player 1. For 3 and 6 the name Professional Mover promises help it does not give.

## Why purchases failed

| Reason | Players | Offers |
|---|---|---|
| The game gives the same for free, soon | 1, 2, 3, 4, 6 | Cash, tow, boosts |
| Only looks, and not attached to the company yet | 1, 2, 3, 6 | Looks, passes |
| Price against what it changes | all | Fleet, Midnight Gold, VIP (1, 3, 6) |
| What I want is not for sale | 3 (less driving), 2 (a lasting time-saver), 5 (black and gold uniform) | none |
| Unclear | 4, 6 (tow without price), 3, 6 (Pro), 1, 3, 5, 6 (empty logo preview) | Tow, Pro, logos |

## Six questions of the brief, in short

1. **Appeals to several kinds of player:** VIP only (4 and 5 bought it).
2. **Works for one kind only:** Medium Funds (2), Midnight Gold (5), Branding and Pro as a later wish (1).
3. **Wanted by nobody:** XP boosts (best value 2 of 5), paid tow, Large and Premium Funds.
4. **Maybe too cheap:** no evidence. VIP was called fair by its buyers, so a higher price was never tested.
5. **Too expensive:** Fleet, Midnight Gold; Golden Truck for player 6.
6. **Strong interest, weak result:** Midnight Gold, Branding, Pro. The other four questions are answered in `5_REVENUE_OPPORTUNITIES.md`.

## Limits

- Six language models played roles. They know what the test is about, cannot feel boredom or envy, and do not pay with their own money.
- A helper tool walked, carried and drove for them, faster than a person. It made the first job of players 4 and 6 get stuck, which colours what they said about the tow.
- One session of 12 to 17 minutes each. Second-day wishes, friends and other players' reactions were not seen.
- Players 1 and 2 played twice. In the first round a real bug took away their load and pay (`8_ROADMAP.md`, item 1), so that round is kept in
  `dataset.json` under `first_round_not_counted`. The result was the same: player 1 bought nothing, player 2 bought Medium Funds.
- Times written by the players are approximate; where the log has the time, the log is used.
