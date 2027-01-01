# 9. Shop statistics

**Built** in the working copy: `src/server/Systems/ShopStatsSystem.luau`, the remote `ShopReport`, tests in `tests/Cases/ShopStats_Test.luau`. Not live.
Studio sends nothing, so the first real numbers come after a live version, in Creator Hub under Analytics.

## Two sources, kept apart

| | Comes from | Used for |
|---|---|---|
| Interest | The player's device (`ShopReport`): shop opened, tab or look seen, price pressed | Counting only. The server accepts names of the catalog only and limits how many messages it takes |
| Sales | Receipt handled by `ShopSystem`, or Roblox's answer about a pass | "Goods delivered", "First purchase" |

A device cannot report a purchase: there is no such message. Real transactions and Robux stay in Roblox's own records.

## What you asked for

| Number | Where |
|---|---|
| Shop visits | Funnel "Shop", step 1 |
| Product impressions | Events "Shop tab seen" and "Shop look tried". A tab counts as seen for all its cards |
| Clicks and prompt openings | Event "Price pressed"; the press opens Roblox's window directly, so both are one number |
| Successful purchases | Event "Goods delivered", funnel step 3 |
| Cancelled purchases | Event "Purchase window closed". Roblox reports cancelling and errors the same way, so they cannot be told apart |
| Failed deliveries | Event "Goods not delivered" (Roblox sends the receipt again) |
| Revenue by product and category, per active and per paying user, repeat purchases | Already in Creator Hub, Monetization. Not sent a second time |
| First purchase | Event "First purchase" |
| Timing against progress | Every event carries groups: level (1, 2, 3-5, 6-10 ...) and finished jobs |

Each item counts once per shop visit, so trying one paint ten times is one.

Known limits: "First purchase" counts the looks, products and passes this game remembers (the latest 200 receipts). A pass bought on the website shows
up only in Roblox's numbers. A purchase that arrives after the shop was opened again is counted in the newer visit.

## Privacy

No names, ids, chat or places are in the events. Roblox links events to an account on its side as for every game; our code adds nothing personal.

## What to look at after two weeks

1. Visits to presses: low means the shop does not convince. 2. Presses to delivered: low means price or Robux balance. 3. Which tab opens first, and at which level.

## Checked

377 of 377 unit tests. In a test with two players and a recorder in place of Roblox: opening, tabs and a look through the real buttons; the price press, a repeated look, a made-up product
and a false "Bought" by sending the message directly; two test purchases and one receipt sent twice (paid and counted once). Not checked: real arrival in Creator Hub, pass purchases, closed windows.
