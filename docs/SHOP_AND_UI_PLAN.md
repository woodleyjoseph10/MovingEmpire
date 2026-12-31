# Shop and new screens: plan

**The look below was replaced on 2026-12-31** by "the open back of a moving truck" ("UI" in `STYLE_GUIDE.md`). Rules for purchases still hold.

Status 2026-12-26: approved by the owner. Steps 1 to 5 of the order of work are built and tested: purchases, cash packs,
XP boosts, tow and all screens. The 18 icons and 2 patterns are uploaded (ids in `assets/AssetManifest.json`, "ui"); the live game has no
access to them yet. Two-player test on 2026-12-26: purchases (same receipt again, three times at once, after a reload), XP boost, free and
bought tow, windows, buttons and keys pass. Found, fixed and replayed the same day: messages were hidden behind open windows, the job-done
screens showed the XP without the boost, the level-up banner lay under the messages, presses on a button's edge got lost. Changed after the
replay, seen in the preview only: no big "Job complete!" text (the message and job card say it), level-up banner lower on big screens.
Not done: a real Robux purchase, the products on Roblox (`productId = 0`), steps 5 and 6.
The pictures in `docs/ui/` are drawings of the look (a web page over a game picture), not the game.

## 1. The look

From the owner's three reference pictures: thick dark outlines, small square corners, strong colour steps, a pattern on
every surface, big outlined letters, cartoon icons that stick out of their frame. Made ours:

| In the references | In Moving Empire |
|---|---|
| Stud pattern | Stitched moving-blanket pattern on windows, cards and tiles |
| Studded title bar | Orange truck-side bar with slanted stripes |
| Shopping basket | Open moving box |
| Ribbons and "new" labels | Strips of packing tape |
| Sell / Base / Shop buttons | Jobs / Base on top, Shop as the first tile |

- Letters: Fredoka One with a dark outline for titles, buttons and numbers; Builder Sans for longer text.
- Colours: orange = main and shop, green = go and buy, blue = company, purple = crew and VIP, yellow = level, red = close.
- Phone rules stay: text 12 px or more, buttons 42 px or more, the thumb areas and Roblox's top bar stay free.
- No pop-ups that offer a purchase. The shop opens only when the player opens it.
- The look lives in `client/UI/Widgets.luau`; the screens keep their code and get the new parts from there.

Samples: `ui/pc-main.jpg`, `ui/pc-shop.jpg`, `ui/ph-main.jpg`, `ui/ph-shop.jpg`.

## 2. Icons: reference and description

Reference: `ui/icons-sheet.jpg`. The samples are our own renders (trucks, office and hand truck are the game's models).

Description for every icon, to give to an image tool together with the reference sheet:

> Simple 2D cartoon game icon of ONE object, slightly turned to the left and seen a little from above. Chunky rounded
> shapes, soft light from the top left, two or three colour steps, one even thick dark navy outline (#12162E) around the
> whole object. Bright colours: orange #FF8A14, blue #2670F0, yellow #FFC41E, green #34C846, cardboard #D69C5C. No text,
> no letters, no background, no ground shadow. Transparent PNG, 512 x 512, the object fills 88% of the picture and nothing
> important sits in the corners (Roblox cuts shop icons to a circle).

| Icon | What it shows | Used for |
|---|---|---|
| shop | Open cardboard box, tape down the front, gold star and two balls coming out | Shop tile, shop title |
| office | Our three-floor headquarters with the giant box on the roof | Company, base items |
| garage | White garage, blue roof with gold star, orange roller door | Base button, Bigger Garage pass |
| truck / van | Our orange and yellow box truck / van, seen from the front left | Trucks, Premium Fleet pass |
| cap | Blue cap, orange peak, white badge with a small box | Crew |
| clipboard | Clipboard with two green ticks and one orange line | Jobs |
| trophy | Gold cup with white star on a wooden foot | Goals |
| gear | Grey gear with orange centre | Settings |
| money | Three stacks of green bills with white bands, one gold coin | Cash, money display |
| crown | Gold crown, red balls, blue stone | VIP pass |
| vest | Blue overalls with orange star and hem | Uniforms, Professional Mover pass |
| roller | Paint roller with light blue paint running down | Truck paint |
| sign | Sign on two posts, purple board, gold star | Branding Pack, signs and logos |
| hook | Steel tow hook on a cable with an orange block | Tow |
| bolt | Gold lightning bolt on a purple star badge | XP boosts |
| boxes | Two taped boxes with a red "fragile" label | Job items, bundles |
| dolly | Red hand truck | Tools and tool skins |

Still to draw after approval: hats, rims, stickers, lamp, plant, name plate, title, confetti, four cash pack sizes, padlock,
map pin, star, tick.

## 3. What every item on the list needs

"Small" = the game already has the part it works on. "New part" = a feature has to be built first.

### Passes (bought once)

| Pass | R$ | Needs | Remark |
|---|---|---|---|
| Company VIP | 299 | New parts: uniform, name badge, base decorations | After those exist |
| Premium Fleet Access | 399 | New parts: paint finishes, rims, stickers | Looks only |
| Professional Mover | 149 | New parts: player uniforms, carry animations, tool skins | |
| Company Branding Pack | 99 | New part: choosing name, logo and colour. A basic choice stays free | Players can't name their company today |
| Expanded Garage | 199 | **Nothing to sell today**: five trucks exist and the yard upgrades already hold five | Makes sense once a player can own several of the same truck in different paint |

### Looks (bought once each, 29 to 299)

| Item | Needs |
|---|---|
| Truck paint | Small: all trucks take their colours from one small colour sheet, so a paint is one more sheet |
| Crew uniforms | Small: colours are already set per crew member |
| Delivery and money effects | Small |
| Name plate styles, player titles | Small new part above the player |
| Player uniforms, hats | New part: clothing pictures, a choice screen |
| Premium finishes, stickers, truck accessories | New part: pieces on the truck |
| Base decorations, signs, lighting | New part: decoration places on all six lots |
| Rims, truck interiors | New models: wheels and cab are one piece with the truck today |
| Carry animations, emotes, gloves, footwear | New animations and models: after launch |
| Premium office designs | Six lots with four steps each: after launch |

### Help (5 to 10) and repeatable products

| Item | R$ | Verdict |
|---|---|---|
| Company Funds small / medium / large / premium | 19 / 49 / 99 / 199 | Small. Proposal: $400 / $1,200 / $2,800 / $6,000 (first job $300, trucks $1,500 to $24,000) |
| XP Boost short / extended / premium | 19 / 29 / 49 | Small new part. Proposal: +25% XP for 15 / 30 / 60 minutes of play |
| Emergency Tow | 10 or 19 | Small. During a job there is no way to free a stuck truck today. A free tow with a waiting time comes with it |
| Vehicle Retrieval, Vehicle Recovery | 5 / 10 / 19 | Free today: "Return to base" does this at once. Selling it would take something away |
| Contract Refresh, Reroll, Board Refresh | 5 / 5 / 9 | Nothing to refresh: the board always shows every job |
| Equipment Restock | 5 | Nothing runs out |
| Company Dispatch | 5 | There is no wait to skip |
| Route Refresh | 10 | There is a marker, no route |
| Loading Assistance | 10 | Players carry, the server already places. Later, as a helper for one job |
| Convenience Bundle | 10 | Only when there are two help items |
| Vehicle Rental | 29 | After launch; only trucks whose level the player has reached |

The list names tow, board refresh and recovery twice with different prices. One item gets one price: the lower one is proposed.

Seasonal items come after launch. Subscription and random crates stay out.

## 4. Rules for the purchases

- One catalogue (`Shared.Config.Shop`) with id, what the player gets, icon and place in the shop. An item without its
  feature is not in it.
- Prices are read from Roblox, never written in our code: Roblox may show lower prices per region, and new items take part
  in that by default.
- A repeatable purchase is written into the profile together with its receipt number, and Roblox gets its "done" only
  after the profile is saved. A receipt that comes twice pays once.
- Money goes through `EconomySystem`, XP boosts through `CompanySystem`, looks into a new `cosmetics` part of the profile.
- Looks bought once are products saved in the profile, kept out of Roblox's own shop list so nobody buys one twice.
- Passes are asked from Roblox every time, never saved: a refund or a trial ends by itself.
- Roblox always shows a pass in its own shop menu, so a pass is created only when everything it promises works.
- Creating passes and products cannot be undone. Each batch needs the owner's yes, and starts off sale.

## 5. Order of work

1. **Purchases and the first items**: catalogue, receipts, passes, profile part, tests; cash packs, XP boosts, tow (free and paid).
2. **New screens**: `Widgets`, main screen, job board, company menu, shop, messages; the icons (one upload, its own yes).
3. **Truck and crew looks**: paint, uniforms, hats, name plates, titles, effects, with a try-before-you-buy view.
   Built 2026-12-26 with 21 looks (`Shared.Config.Looks`); pictures: `ui/pc-looks.jpg`, `ui/ph-looks.jpg`, `ui/looks-people.jpg`,
   `ui/looks-trucks.jpg`. Files uploaded the same day (ids in `AssetManifest.json`, `looks`). Two-player test on 2026-12-26: buying,
   switching, refused requests, crew and trucks, effects seen by the other player, save and reload, old receipts, respawn: all good. Changed
   afterwards, not yet in a play test as built (hats and effects were tried by script, the name tags not looked at): hats are bigger over hair, stronger fireworks, effect pictures load before
   they play, name tags of the crew sit higher. Open: once in that test a parked truck slid about 20 studs into a house while being unloaded
   by script; five repeats with its position recorded did not show it again.
4. **Company looks**: name, logo, colours, signs, base decorations.
   Built on 2026-12-26, two-player test passed the same day. The name is free (3 to 24 letters, Company window, page Overview);
   Roblox checks it when it is typed and again on every join, one try a minute. Shop tab "Company": 6 logos (sign and both sides of every truck),
   6 signs, 3 figures on the gate, 2 kinds of lights round it. Three logos and three signs are free for everybody. No uploads: logos are the
   uploaded icons, figures are models the game has. Pictures: `ui/pc-company.jpg`, `ui/company-gate.jpg`, `ui/company-truck.jpg`.
   Not built: decorations inside the office or on the ground of the lot.
5. **Passes**: VIP, Premium Fleet, Professional Mover, Branding Pack; Expanded Garage if it has something to give.
   Built on 2026-12-26 (`PassSystem`, shop tab "Passes"); the 11 pictures and the crown were uploaded the same day
   (ids in `AssetManifest.json`, `looks`). Two-player test on 2026-12-26, nothing to fix: looks are refused without their pass,
   getting and losing each pass, all 32 looks worn, seen by the other player, kept after a reload, a respawn and a truck switch, also on
   parked trucks, crew and rack; shop buttons; a whole job with the golden dolly and the gold shower, paid as usual. Not tried: a real
   purchase (the passes do not exist on Roblox yet), a real phone.
   A pass is a set of looks (`pass` in `Shared.Config.Looks`), nothing with an effect on jobs, money or XP:

   | Pass | What is in it |
   |---|---|
   | Company VIP | purple truck, suit, crown (hat), name plate with a crown badge, title "VIP Boss", crown effect, sign, giant crown and lights for the gate |
   | Premium Fleet | gold, silver, ruby and emerald paint with shine and matching rims; blue or pink light below the trucks; roof lights |
   | Professional Mover | 2 uniforms, golden and chrome dolly and hand truck, title "Pro Mover", gold shower effect |
   | Branding Pack | 4 logos, 4 signs, giant hand truck for the gate, ice lights |

   Pictures: `ui/pc-passes.jpg`, `ui/ph-passes.jpg`, `ui/passes-trucks.jpg`. Left out: Expanded Garage (nothing to sell yet), carry
   animations, rims on their own (they come with the paint), decorations inside the office or on the ground of the lot.
6. **Create on Roblox, two-player test, store page and questionnaire, publish.** Each needs the owner.
   The list with names, descriptions, prices and pictures is `SHOP_PRODUCTS.md`. All 44 were created on Roblox
   on 2026-12-26, off sale, and their numbers are in `Shared.Config`. Two-player test with the numbers on 2026-12-26: all 40
   products paid out through the receipt code, passes, loss of a pass, reload, tow, a whole job with boost. Roblox opens no purchase window for
   test players in a local file, so buying itself can only be tried in the live game. All 44 are on sale since 2026-12-26, the 40
   products unlisted.
   **Published on 2026-12-26, 3:01 PM, with the owner's yes: version 121**, from a byte-for-byte copy of `release-shop.rbxl` (commit
   `f59f492`, sha256 `d9a53247…`). Checked afterwards on Roblox: still private, max players 6, same devices; all 2,158 models, 21 sounds and 8
   animations load, and all 45 pictures that only scripts name are on the game's access list (Creator Hub > Permissions > Assets).
   Studio's log has 179 refused requests to `publish/v1/Scripts`, as with versions 117 and 118. Versions 119 and 120 were saved, never published.
   The way back is version 118. The owner joined the live game the same day: money, level and trucks are back and the shop shows real prices ("Yes, all good").
   **Version 122, the same day at 5:11 PM, with the owner's yes:** elevator music, the six menu buttons on the left on every screen and the arrows to a job, from a copy of
   `release-route.rbxl` (sha256 `8b2ba426…`, backup `backups/release-route-2026-12-26.rbxl`). Marked published, private, 6 players, all 131 scripts equal to the repo, the four songs load.
   No player test before it; the owner on the live game the same day: "All good". The way back is version 121.
   **Version 124, the same day at 6:06 PM, with the owner's yes:** truck door, falling items and rating, working crew, three starter jobs, no zoom, no prompts while
   driving (`M3_PROGRESSION.md`), from a copy of `release-door.rbxl` (sha256 `9b4cd521…`, backup `backups/release-door-2026-12-26.rbxl`). Marked published, private.
   340 unit tests pass, but it was never run in a game before it went live (owner's choice). The owner played one job afterwards: "Went well". Version 123 is only a save of the open live window. The way back is version 122.
   **Version 125, 2026-12-27 at 12:54 AM, with the owner's yes:** items no longer stick out of the closed truck (`cargo` in `Vehicles`, held by `TruckDoor_Test`), from a copy of
   `release-load.rbxl` (sha256 `8df544de…`, backup `backups/release-load-2026-12-27.rbxl`). Marked published, private. The way back is version 124.
   **Version 127, the same day at 1:28 AM, with the owner's yes:** finished jobs leave the Job Board and new ones with new names come after 3 to 5 minutes (`M3_PROGRESSION.md`), from a copy of
   `release-jobs.rbxl` (sha256 `a4479d54…`, backup `backups/release-jobs-2026-12-27.rbxl`). Marked published, private. 357 unit tests pass; never run in a game before it went live (owner's choice). Version 126 is only a save. The way back is version 125.
   **Version 128, the same day at 1:37 AM, with the owner's yes:** jobs above the player's level are not on the Job Board (`ContractSystem.buildView`), from a copy of `release-levels.rbxl`
   (sha256 `bc64a658…`, backup `backups/release-levels-2026-12-27.rbxl`). Marked published, private. The way back is version 127.
   **Version 129, the same day at 1:46 AM, with the owner's yes:** each training makes the crew walk 25% faster (`Employees.pace`), from a copy of `release-crew.rbxl`
   (sha256 `a0ade015…`, backup `backups/release-crew-2026-12-27.rbxl`). Marked published, private. The way back is version 128.
   **Version 130, the same day at 1:59 AM, with the owner's yes:** on phones every menu starts below Roblox's top bar (`Window.luau`), wider shop cards, from a copy of `release-menus.rbxl`
   (sha256 `3b7249e3…`, backup `backups/release-menus-2026-12-27.rbxl`). Marked published. 358 unit tests pass; seen only in the preview, not on a real phone. The way back is version 129.
   Roblox refuses to publish while the live place is open in another Studio window: close that one first and wait a minute.
   No real purchase will be made before launch (the owner has no Robux to spend, 2026-12-26): the first buyer is the test, so watch that sale.

Launch is possible after step 2 with cash packs, boosts and tow, or after step 6 with everything.
