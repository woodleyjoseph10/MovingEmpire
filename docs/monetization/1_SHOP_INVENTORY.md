# 1. Shop inventory (baseline)

Taken from the code and `tools/shop/game.json` at commit `129253c` (live version 140), before any change. 44 items: 4 passes, 8 repeatable
products, 32 looks bought once. No bundle that mixes kinds, no discount, no subscription, no random item.

## Where a player meets Robux

| Place | When | What it does |
|---|---|---|
| "Shop" tile, main screen | Always, from the first second | Opens the shop at the last tab, first time "Looks" > Paint |
| Green "+" beside the money | Always, from the first second | Opens the tab "Cash" |
| "Get a tow" in the job window | During a job, only while the free tow is waiting | Opens the tab "Help" |
| Looks that come with a pass, in every slot | Inside the shop | Says "VIP pass" and so on without a price; the button goes to "Passes" |
| Roblox's own Shop menu | Outside the game | Lists the 4 passes only |

Nothing opens by itself, and no message mentions Robux. Trucks, equipment, crew, districts and the base cost game money only.

## How a purchase works

- Products: the client opens Roblox's window; `ShopSystem` handles the receipt on the server, writes goods and receipt number in one step, and tells
  Roblox "granted" only after the save. The same receipt twice pays once.
- Passes: `PassSystem` asks Roblox on every join and never saves the answer.
- Clients have no remote that grants anything. Nothing about this needs fixing for the shop changes.
- Not measured today: shop visits, product views, presses on a price, closed purchase windows, game money coming in and going out.
  `AnalyticsSystem` only follows the first two jobs.

## Everything for sale

| Shop tab | Slot | Name | Id | Robux | What you get | Type |
|---|---|---|---|---|---|---|
| Cash | - | Small Funds | FundsSmall | 19 | $400 game money | Product, repeatable |
| Cash | - | Medium Funds | FundsMedium | 49 | $1,200 game money | Product, repeatable |
| Cash | - | Large Funds | FundsLarge | 99 | $2,800 game money | Product, repeatable |
| Cash | - | Premium Funds | FundsPremium | 199 | $6,000 game money | Product, repeatable |
| Boosts | - | Short XP Boost | BoostShort | 19 | +25% job XP, 15 min of play | Product, repeatable |
| Boosts | - | Long XP Boost | BoostExtended | 29 | +25% job XP, 30 min of play | Product, repeatable |
| Boosts | - | Mega XP Boost | BoostPremium | 49 | +25% job XP, 60 min of play | Product, repeatable |
| Help | - | Emergency Tow | Tow | 10 | One tow without the 5 minute wait | Product, repeatable |
| Passes | - | Company VIP | VIP | 299 | 9 looks: truck paint, suit, crown, name plate, title, effect, sign, gate figure, lights | Pass, once |
| Passes | - | Premium Fleet | Fleet | 399 | 7 looks: 4 shiny paints, 2 glows, roof lights | Pass, once |
| Passes | - | Professional Mover | Pro | 149 | 6 looks: 2 uniforms, 2 tool skins, title, effect | Pass, once |
| Passes | - | Branding Pack | Branding | 99 | 10 looks: 4 logos, 4 signs, gate figure, lights | Pass, once |
| Looks | Paint | Ocean Blue | PaintOcean | 49 | Paints every truck you own | Product, once |
| Looks | Paint | Forest Green | PaintForest | 49 | Paints every truck you own | Product, once |
| Looks | Paint | Cherry Red | PaintCherry | 49 | Paints every truck you own | Product, once |
| Looks | Paint | Bubblegum | PaintBubblegum | 79 | Paints every truck you own | Product, once |
| Looks | Paint | Midnight Gold | PaintMidnight | 149 | Paints every truck you own | Product, once |
| Looks | Uniform | Bright Vest | UniformSafety | 49 | Clothes for you and your crew | Product, once |
| Looks | Uniform | Red Stripes | UniformStripes | 79 | Clothes for you and your crew | Product, once |
| Looks | Uniform | Royal Movers | UniformRoyal | 99 | Clothes for you and your crew | Product, once |
| Looks | Hat | Hard Hat | HardHat | 29 | Hat for you and your crew | Product, once |
| Looks | Hat | Beanie | Beanie | 29 | Hat for you and your crew | Product, once |
| Looks | Hat | Cowboy Hat | CowboyHat | 49 | Hat for you and your crew | Product, once |
| Looks | Hat | Box Hat | BoxHat | 49 | Hat for you and your crew | Product, once |
| Looks | Plate | Packing Tape | PlateTape | 49 | Coloured name plate over your head | Product, once |
| Looks | Plate | Truck Orange | PlateOrange | 49 | Coloured name plate over your head | Product, once |
| Looks | Plate | Gold | PlateGold | 99 | Coloured name plate over your head | Product, once |
| Looks | Title | Box Boss | TitleBoxBoss | 49 | Title under your name | Product, once |
| Looks | Title | Sofa Hero | TitleSofaHero | 49 | Title under your name | Product, once |
| Looks | Title | Road Legend | TitleRoadLegend | 49 | Title under your name | Product, once |
| Looks | Effect | Box Burst | EffectBoxes | 49 | Effect around you when a job is done | Product, once |
| Looks | Effect | Money Rain | EffectMoney | 79 | Effect around you when a job is done | Product, once |
| Looks | Effect | Fireworks | EffectFireworks | 99 | Effect around you when a job is done | Product, once |
| Company | Logo | Trophy | LogoTrophy | 49 | Logo on your gate sign and trucks | Product, once |
| Company | Logo | Lightning | LogoBolt | 49 | Logo on your gate sign and trucks | Product, once |
| Company | Logo | Crown | LogoCrown | 79 | Logo on your gate sign and trucks | Product, once |
| Company | Sign | Bubblegum | SignBubblegum | 49 | Colours of the sign over your gate | Product, once |
| Company | Sign | Midnight Gold | SignMidnight | 79 | Colours of the sign over your gate | Product, once |
| Company | Sign | Gold | SignGold | 99 | Colours of the sign over your gate | Product, once |
| Company | Figure | Giant Box | FigureBox | 49 | Big figure on top of your gate | Product, once |
| Company | Figure | Giant Sofa | FigureSofa | 79 | Big figure on top of your gate | Product, once |
| Company | Figure | Golden Truck | FigureTruck | 149 | Big figure on top of your gate | Product, once |
| Company | Lights | Warm Lights | LightsWarm | 49 | Lights around your gate | Product, once |
| Company | Lights | Party Lights | LightsParty | 79 | Lights around your gate | Product, once |

Prices: one item at 10, two at 19, three at 29, nineteen at 49, seven at 79, six at 99, three at 149, then 199, 299 and 399.

## What the numbers in the code say (calculated, not observed)

- **Cash loses its worth fast.** 19 Robux buy $400. The first job with its goals pays $650. At level 6 one Office Relocation pays about $1,755 and more, so the
  199 Robux pack ($6,000) is worth three to four jobs. The amounts never grow with the level.
- **XP boosts are small at the start.** The jobs of levels 1 and 2 pay 25 to 45 XP, so +25% adds 6 to 11 XP per job; level 3 needs 150 XP more than level 2.
- **The tow competes with itself.** A free one is ready every 5 minutes.
- **Only one item costs 10 Robux or less**, and it is that tow. The cheapest look costs 29.
