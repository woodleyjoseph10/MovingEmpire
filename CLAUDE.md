# MovingEmpire

Roblox game built with Rojo. Source lives in `src/` and is mapped by `default.project.json`:

| Folder        | DataModel location                              |
| ------------- | ----------------------------------------------- |
| `src/shared`  | `ReplicatedStorage.Shared`                      |
| `src/server`  | `ServerScriptService.Server`                    |
| `src/client`  | `StarterPlayer.StarterPlayerScripts.Client`     |
| `tests`       | `ServerStorage.UnitTest`                        |
| `assets/Templates` | `ServerStorage.Templates` (furniture and vehicle models, `.model.json`) |
| `ServerPackages` (Wally) | `ServerScriptService.ServerPackages` |

`Players.CharacterAutoLoads` is `false` in the project file: characters spawn only after the player's
profile has loaded (`SpawnSystem`).

## Architecture

- One server `Script` (`src/server/init.server.luau`) and one client `LocalScript`
  (`src/client/init.client.luau`). Everything else is a ModuleScript.
- The bootstraps load every module in `src/server/Systems/` and `src/client/Controllers/` in two phases:
  `init()` (synchronous wiring, for all modules) then `start()` (each in its own thread).
- Remotes are defined once in `src/shared/Net/` (names, definitions, argument parsers) and created only by
  `src/server/Net/ServerNet.luau`. Every client -> server handler goes through `ServerNet.onEvent`, which
  checks the argument count, rate-limits, and parses with `Shared.Net.Schemas` before the handler runs.
- Persistence goes through `src/server/Data/ProfileRepository.luau` only (wraps ProfileStore).
  Profile shape, defaults and repair: `Data/Schema.luau`; versioned migrations: `Data/Migrations.luau`.
- `EconomySystem` is the only code that changes money (it holds the single money writer from
  `PlayerDataSystem`). There is no client remote that grants or spends money.
- Studio-only test hooks: `ServerStorage.MovingEmpireDebug` (see `src/server/Debug/DebugHooks.luau`).

### Gameplay loop (M1)

- The district layout (`Workspace.District`: company lots, properties, destinations) is built in the place file,
  not in Rojo. `*.rbxl` is gitignored, so `MovingEmpire.rbxl` is its only copy: back it up. Code reads it
  only through `src/server/World/District.luau`, which documents the expected names.
- Truck door, falling items, rating and what each of the crew does at a job (`CrewSystem`, `SpillSystem`): `docs/M3_PROGRESSION.md`. The door is drawn by
  `Shared.Util.TruckDoor` from `door` in `Vehicles` (measured from the body mesh) and rolled by each client; loading needs it open.
  Movers put things down where `Server.Logic.DropSpots` says: own ground, nearest to the truck. Crew walk on the server's path (`Walk` attribute); `CrewController` moves them smoothly on each client.
- `ContractSystem` owns contracts. Clients can only accept an offer or abandon; every later state is
  derived on the server (`Shared.Logic.ContractLogic`), and payment happens once (`paid` flag) through
  `EconomySystem`. A fifth of it comes while loading (`LOADING_PERCENT`), noted on the job's place on the board (`JobBoard.Offer.advance`): an abandoned job never pays for loading twice. XP and stats go through `CompanySystem`.
- `FurnitureSystem` (items, carrying welds), `CargoSystem` (truck cargo), `VehicleSystem` (trucks, seat
  access, network ownership, speed sanity checks), `PropertySystem` and `DeliverySystem` are driven by
  `InteractionSystem`, the single `FurnitureAction` handler. Clients send ids only, never
  positions or places in the truck.
- New furniture types: one entry in `Shared.Config.Furniture` (built from `dimensions` plus an `AssetLibrary` mesh;
  a template in `assets/Templates` is optional).

### Company base

- Design and order of work: `docs/COMPANY_BASE.md`. `FleetSystem` owns the one truck each player has out: it spawns when the profile is ready, outlives jobs and leaves
  with the player. `ContractSystem` borrows it (`VehicleSystem.setContract`); never spawn or delete a truck for a job. Trucks are switched at the base only.
- The base is the player's own lot: `CityLayout.LOTS`, built by `buildCompanyLot` in `tools/city/BuildCityRoads.luau`, handed out by `LotSystem.get(player)`. Never look up a bay or spawn point without the player.
- An upgrade unpacks itself from a giant moving box (`UI/Unpack.luau`, `BaseController`, `Reveal.build`; "The building unpacks itself" in `docs/COMPANY_BASE.md`).
  Clients know it from the lot's `Built` attribute; the next buildings for the blueprint page are in `PlayerGui.BasePlans`.
- Life on the lot only shows what the profile says: `FleetSystem.park` puts the other owned trucks in the bays, `LotLifeSystem` the crew (`Shared.Logic.CrewPlaces`) and the equipment on the rack.
- Upgrades: steps in `Shared.Config.Base`, saved as `base`, bought through `BusinessSystem` (`UpgradeBase`). What a step looks like is `ServerStorage.CompanyLots.<lot>.<Office|Yard><n>`,
  made by `BuildCityRoads` from the models of `assets/blender/base/` (`lots.py` checks, renders and exports, one design per lot in `lot1.py` to `lot6.py`, made with the home kit); `LotSystem` puts the owner's steps on the lot. `CheckCityRoads` returns `(count, problems)`: read both.

### Shop and screens

- Plan, rules for purchases and order of work: `docs/SHOP_AND_UI_PLAN.md`; the look: "UI" in `docs/STYLE_GUIDE.md`.
- What is for sale: `Shared.Config.Shop`. A product with `productId = 0` does not exist on Roblox yet: players never see it. Studio also shows what is off sale, with `plannedPrice`. Prices come from Roblox; the numbers of the looks are `PRODUCT_IDS` in `Looks`.
- `ShopSystem` is the only receipt handler: it writes the goods and the receipt number into the profile together (`purchases`) and tells Roblox "done" only after a save.
  Test without Robux: `MovingEmpireDebug:Invoke("buy", userId, productName, purchaseId)`.
- What each pass and product is called on Roblox, with description, price and picture: `docs/SHOP_PRODUCTS.md`, written by `tools/shop/list.js`
  from `tools/shop/game.json` (print it again with `dump.luau` after a change to what the shop sells); `pictures.js` draws the pictures.
- Looks (paint, uniforms, hats, name plates, titles, job effects): list in `Shared.Config.Looks`, saved as `cosmetics`, each one a product of the shop.
  `Shared.Util.Dress` puts them on trucks, players, crew and the try-on stage (`LooksController`); `LooksSystem` decides who wears what. Files: `assets/blender/looks/looks.py`.
- Company looks (logo, sign, gate figure, lights) are looks too, slots with `group = "Company"`; `Shared.Util.Brand` puts them on lots
  (`LotSystem`) and trucks (`FleetSystem`; the place of the logo is `logo` in `Vehicles`, measured from the Blender model). A look with price 0
  is everybody's and no product: ask `Looks.owns`, never `cosmetics.owned` alone.
- Looks with a `level` (5, 10, 15) are earned, never sold or saved: ownership follows the level (`Looks.allOwned`), and a new one goes on by itself where nothing is worn (`LooksSystem`).
- Passes are sets of looks (`pass` in `Shared.Config.Looks`; `Shop` category "Passes"). `PassSystem` asks Roblox on every join and never saves the answer: for what a player may wear use
  `PassSystem.ownedLooks`. Test: `MovingEmpireDebug:Invoke("pass", userId, passId, true)`.
- `WearLook` with the id of a pass puts on all of it (`Looks.putOn`): the "Put it all on" button. Every button that leads to a purchase shows its price (`ShopController.price`).
- The company's name goes through `CompanySystem.rename` (Roblox's text filter). Show others only `CompanySystem.getName`, never `company.name` from the profile.
- `ShopStatsSystem` tells Creator Hub how the shop is used. The client's `ShopReport` is only counted; sales come from `ShopSystem.Answered` and `PassSystem.Bought`.
  Study with six simulated players, plan and limits: `docs/monetization/10_EXECUTIVE_REPORT.md`.
- An XP boost counts down only while its owner plays (`BoostEndsAt` on the player is for the display). The tow (`ContractAction` "Tow") is free every 5 minutes; a bought one skips the wait.
- Windows are the open back of a moving truck, made with `client/UI/Window.luau` (one open at a time, pages through `addTab`); cards are paper with dark ink, progress is `Widgets.road`; icons by name from `Shared.Config.Icons`, drawn by `assets/blender/ui/icons.py`.
  Main screen: `UI/Hud.luau`; job card and Job Board window: `UI/ContractPanel.luau`; Goals and Settings are pages of the company window.

### Languages

- How it works and what the owner sets on Roblox: `docs/LANGUAGES.md`. Roblox translates a text on the screen when the whole of it is in the game's online list;
  values are `{1}`, `{2}`. After changing texts run `node tools/language/list.js` (catalog texts first: `tools/language/dump.luau`) and upload `tools/language/texts.csv`.
- Write a sentence as one text, with both forms (`1 item`, `3 items`) written out. Lines joined from several texts go through `Language.join` or `Language.text` (`client/UI/Language.luau`).
  Names of players, companies and employees get `AutoLocalize = false`. One-line labels in a fixed box need `Widgets.fit`: other languages are longer.

### City and imported assets

- Blender sources: `assets/blender/` (shared kit `lib/me_kit.py`; one script folder per model group). Exports
  (GLB, manifest, previews) go to `assets/blender/export/`, the folder approved for Open Cloud uploads.
  Uploaded asset IDs and each model's status are in `assets/AssetManifest.json`.
- Imported meshes live only in the place file, in `ServerStorage.AssetLibrary.<Group>.<ME_Name>` (not Rojo).
  They import facing +Z. `VehicleSystem` welds `AssetLibrary.VehicleBodies.<body>` onto trucks as a massless,
  non-colliding body (see `Shared.Config.Vehicles`); the template parts stay as the physics body and are
  hidden. If the mesh is missing the template stays visible.
- `Workspace.City` (road grid, buildings, props) is generated by the Studio scripts in `tools/city/` and is
  decoration only; gameplay still reads `Workspace.District`. Sidewalks of the old map are flush with the road (top 0.1):
  the truck's frictionless chassis stops dead at any lip. Ground plates sit at 0.03 so decorative lawns and pads
  show above them; invisible `Grid.GroundCollision` floors (and `Roads.DepotYardApron`) give every plate and sidewalk gap
  a collision surface at road height. Keep any new drivable surface at 0.1.

### Company progression (M2)

- `company.totalXp` is lifetime XP; the level is always derived from it with `Shared.Logic.Progression`
  (curve in `Shared.Config.Progression`). Never store or increment a level on its own.
- `CompanySystem` is the only writer of company XP, level and stats; it fires `LevelUp` once per award.
- Schema changes that rename or move fields need a step in `Data/Migrations.luau`; `Migrations.apply`
  migrates a copy and only replaces the profile if every step succeeds.

### Business progression (M3)

- Design, balance tables and limitations: `docs/M3_PROGRESSION.md`.
- Catalogs (trucks, equipment, roles, districts, job templates, goals) live in `Shared/Config/` only;
  purchase and unlock rules in `Shared.Logic.Business`, bonuses in `Shared.Logic.Bonuses`.
- `BusinessSystem` owns the `CompanyAction` remote and every purchase (spend via `EconomySystem.trySpend`,
  then write; refund on a failed write). `ObjectiveSystem` pays goal rewards once. `PerksSystem` sets carry
  WalkSpeed. `JobSiteSystem` builds the non-residential job sites from source at startup.
- Special orders (rush, fragile: one tagged job on the board from level 3, a tip on top): numbers in `Shared.Config.SpecialOrders`, rules in `Shared.Logic.SpecialOrder`, the tag in `JobBoard.tag`,
  crashes in `CrashSystem`; "Special orders" in `docs/M3_PROGRESSION.md`. Losing one costs the tip, never pay. The record of a rush order is the time left (`stats.bestRush`), never the time taken.
- New job type: one template in `Shared.Config.Contracts` (district, level, items); sites come from the district. Its other names and loads are in
  `VERSIONS` there: a finished job leaves the board and the next version comes after 3 to 5 minutes (`Server.Logic.JobBoard`). Run `CheckHomeJobs` after a change.
- Solo Play in Studio uses the owner's real account and profile: run gameplay tests on Local Server players.

### Visual identity and NPCs (M5)

- Look and budgets: `docs/STYLE_GUIDE.md`. UI colours, fonts and components come from `client/UI/Widgets.luau` only.
- `LightingSystem` sets the lighting at server start; the looks are in `Shared.Config.TimeOfDay`. On the M8 map `DayController` moves morning,
  afternoon and dusk on each client from the server clock (`Shared.Logic.DayCycle`). It lights parts by name: `ME_*_Exterior_Glass`, `ME_StreetLamp_Glow`
  and `ME_*_Lit` (panes cut from the exported packs by `assets/blender/city/lit.py`: rerun it after a building changes). Keep them out of SLIM models.
- `JobNpcSystem` casts each job's customer and up to three crew from the owner's real roster (`World/Npc.luau`
  rigs: anchored, non-colliding, no queries). Lines come from `Shared.Logic.Dialogue`; talk is the T prompt (E is
  for items). It also builds `ReplicatedStorage.PedestrianRigs`, which `PedestrianController` clones client-side
  (at most `Shared.Config.Pedestrians.MAX`) onto the sidewalk runs in that config (`RUNS` for the old map).
- `SpotController` seats people at city pieces by name (`Pedestrians.SPOTS`: benches, bus stops, cafe and picnic tables, playground);
  `DogController` gives two of the walkers a dog. Both are client-only, like the walkers.
- Fleet trucks use their own `AssetLibrary.VehicleBodies` mesh with `bodyScale`; boxes weld a mesh from
  `AssetLibrary.Equipment` over their template, which is then hidden (`Furniture` config `mesh`).
- The new trucks (`assets/blender/vehicles/Fleet.py` with `ME_STYLE=m7`), furniture and boxes keep the sizes of the old ones: cargo, wheels and
  homes depend on them. `BuildHome` puts the city surfaces on their library copies, so spawned items and trucks carry them.
- House_01–06 are built by `tools/city/BuildJobHouses.luau` + `FurnishInteriors.luau`; the starter houses keep their
  original Zone and Driveway parts (`keep`).

### Furniture moving (M6)

- Truck cargo is a floor of 1-stud cells per truck (`Vehicles` `cargo`), packed by the pure `Shared.Logic.CargoLayout`;
  the same packer decides whether a job may be accepted. Boxes stack, furniture does not. The floor must stay in front of the closed door and inside the side walls (`TruckDoor_Test`). `cargo.maxStack` is the
  measured roof height: re-measure it when a body or `scale` changes.
- Loading and unloading happen only at the `Tailgate` attachment; the server picks where each item sits.
- `Shared.Logic.Handling` decides how an item is held (place, both hands, lean; by the item's `grip`) and how fast you walk (Dolly and Hand Truck); `Shared.Util.CarryPose` puts the
  hands there on every client, for players and crew. Rules and sources: "Carrying" in `docs/STYLE_GUIDE.md`.
- A truck without a driver stands: `VehicleSystem.getSpeed` says 0 then, because its physics number jumps when somebody walks against it.
- The speed check of trucks saves up distance while a phone's connection stutters (`Server.Logic.MoveBudget`): never compare one step with the speed limit, that threw drivers back.
- `PropertySystem` hides the matching house decor (`ClaimedBy` attribute) and spawns the job's item in its place;
  `release` shows it again.
- A carried item hangs on a `Weld` named `CarryWeld`; each client sways it through `C0` (`MotionController`, `Handling.sway`), so the server's place for it never moves.
- NPC and pedestrian rigs are in the `JobNpcs` collision group: a Humanoid turns `CanCollide` back on by itself.

### First minutes, celebrations, drivers on their own

- Why and how: `docs/RETENTION.md`. Big moments are scenes in `UI/Reveal.luau` on a 3D stage (`UI/Stage.luau`: it borrows camera, lighting and screens, and `Stage.close` gives them back), played by `RevealController` from confirmed state only; never add a text banner for a level or purchase.
  Their look (crowned box, truck door, badges, tags, job slip): "Big moments" in `docs/STYLE_GUIDE.md`; pictures from `assets/blender/ui/brand.py`, ids in `Icons.PICTURES`.
- The daily roll (`Shared.Logic.DailyGift`): the server throws the two dice, saves and pays on `OpenGift`; the scene only shows them. Never sell rolls or let anyone stake something (`docs/RETENTION.md`).
- How long players wait until they can move, and who leaves before: `AnalyticsSystem` with `Shared.Logic.LoadTime` ("How long players wait" in `docs/RETENTION.md`).
- `DispatchSystem` sends drivers with a spare truck on jobs (rules: `Shared.Logic.Dispatch`). For who and what is here now ask `Dispatch.present` and `Dispatch.isTruckOut`, not `employees` or `fleet.owned` alone.
- Lots without a player show a company of the city (`NEIGHBORS` in `LotSystem`). `PhoneController` holds what phones leave out.
- The five trucks are separate designs with their own colour sheet (`assets/blender/vehicles/Trucks.py`, sizes in `Specs.py`); the attribute `OwnColors` keeps `CityLook` off them.

### Look test (M7)

- `tools/looktest/` builds one street corner in the new style in its own place (`looktest.rbxl`); see its README. It is
  a prototype: nothing in `src/` uses it.
- Every house and building must be a different design, never a recolour (owner's rule; see "Look from M7" in
  `docs/STYLE_GUIDE.md`).
- `ME_STYLE=m7` switches the Blender kit to rounded edges, smooth shading and `palette_m7.png`, and exports to
  `assets/blender/export/m7/`. Without it the scripts make the models the live city uses.

### City plan (M8)

- Approved design and order of work: `docs/M8_CITY_PLAN.md`. Roads, lots and sites are data in `Shared.Config.CityLayout`.
- `tools/city/BuildCityRoads.luau` builds them in a separate copy (`rojo build tools/city/copy.project.json -o citytest.rbxl`);
  `CheckCityRoads.luau` slides the biggest truck along every lane, `CheckHomeJobs.luau` checks that every job piece can be reached.
  The live game has used this city since 2026-12-24 (version 117, `docs/M8_LIVE_SWITCH.md`) and the company bases since 2026-12-25 (version 118), the shop and the new screens since 2026-12-26 (version 121), the music and the job arrows since the same day (version 122), the truck door, rating and working crew too (version 124), the load that stays inside the closed truck since 2026-12-27 (version 125), the Job Board with new jobs after finished ones since the same day (version 127), without jobs above the player's level since version 128, trained crew that walk faster since version 129, phone menus below Roblox's top bar since version 130, the update of `docs/RETENTION.md` since 2026-12-30 (version 134), the brand scenes and the short walks of the movers since 2026-12-31 (version 135); the 3D scenes and the title font since the same day (version 136); the daily roll with two dice since the same day (version 137); its button on the main screen since the same day (version 138); the menus in the look of an open truck, the carrying poses, the unpacking buildings and the speed check that forgives stutters since the same day (version 139), the shorter first drive and the start beside the boxes since the same day (version 140), the parked trucks that keep their load, clearer shop buttons and shop statistics since 2027-01-01 (version 141), the free looks of levels 5, 10 and 15 since the same day (version 144), fewer screens after the first job since the same day (version 146), the preparation for other languages since the same day (version 148), the pay while loading since the same day (version 150), three text fixes since the same day (version 152), the loading-time statistics since the same day (version 154), the special orders since the same day (version 156), 30 seconds more for rush orders since the same day (version 158), the best times of rush orders since 2027-01-02 (version 160); version 159 is the way back (it is 158 again: Roblox saves the place by itself after it was opened in Studio) (131 to 133 were only saved from an open Studio window, never live).
- Homes: `assets/blender/homes/homes.py`, `lake.py`, `estates.py` (one function per lot; run `homes.py` with `ME_STYLE=m7`) writes the meshes and `tools/city/homes/<lot>.json`;
  `tools/city/BuildHome.luau` places them. A lot without a home is a garden and never a job place.
- Work sites, depot and streets: `tools/city/DressCity.luau` (called by `BuildCityRoads`) places one building per site (eight Downtown sites use one that stands in `BLOCKS`), lights, trees, parked cars and street furniture;
  `DressPark.luau` adds the park and the hills that close off the map (models: `assets/blender/city/park.py`); `DressYards.luau` what lies between
  the buildings: yards, garages, paving, City Square, medians, the lake (`assets/blender/city/yards.py`, `docs/M8_ENVIRONMENT_UPGRADE.md`). The
  32 M8 designs are in `assets/blender/city/city.py`, which also writes `tools/city/CityBuildings.luau`; each design stands once.
- The new downtown south of South Avenue: `docs/M8_DOWNTOWN.md`. Models: `assets/blender/city/downtown.py` and `downtown_south.py` (each writes its `tools/city/Downtown*Buildings.luau`);
  they stand wall to wall at the positions in `BLOCKS` in `DressCity.luau`, on paving level with the sidewalks.
- Sidewalks are raised to `CityLayout.SIDEWALK_TOP` by `tools/city/BuildSidewalks.luau`: solid for players, not for trucks
  (`Server.World.CollisionGroups`). Anything that stands on one goes at that height; a new way in for trucks needs a gap in `drops`.
- All city surfaces, wall colours and plant choices are in `tools/city/CityLook.luau` ("City look" in `docs/STYLE_GUIDE.md`); every building needs a row in its `WALLS`.
  The colour sheet of all models is `assets/blender/palette_m7.png` (`VIVID` in `me_kit.py`): one image to upload, its id goes in `CityLook`.
  Wall details (`assets/blender/city/details.py`) and roof rows (`assets/blender/homes/rows.py`) are cut from the exported packs: rerun them after a building or home changes. `DressLawns.luau` puts tufts on open lawns.
  Trees, planting and street furniture: `assets/blender/city/nature.py`. Homes keep the old plant names; `CityLook.plant` swaps them.
- Roofs of shops and work sites are thin covers cut from the exported packs by `assets/blender/city/roofs.py` (rerun it after a building changes);
  `BuildHome.roofs` gives each kind its colour.
- Pedestrians use `Pedestrians.M8_RUNS` on this map: after a change to it, run `ScanPedestrianRuns` in the copy and paste its rows.
- Moving cars (`TrafficController`, client-side like the pedestrians) drive the one-way lanes that `Shared.Logic.TrafficLogic` derives from `CityLayout`
  (`LANES`, `SIGNALS`); alleys and dead ends get none. They never collide with a truck. The model is `ReplicatedStorage.TrafficCar`, made by `DressCity`.
- The arrows to a job (`UI/RouteTrail.luau`, client only) follow `Shared.Logic.Route`: the fastest way over all `CityLayout` roads, alleys and dead ends too.
- City life (`docs/CITY_LIFE.md`, numbers in `Shared.Config.CityLife`): wind, air effects, sound beds, pigeons and showers, all client-side. Weather and wind come from the
  server clock (`Logic/Weather`, `Logic/Breeze`), so nothing is sent. New ambient effects take their count from `LifeController.cap`. An emitter needs its own part near its place.
- A map built from the plan has `Layout = "M8"` on `Workspace.District`; `JobSiteSystem` then skips its old-grid sites.
- A place with a `Marker` under `District.Properties` is a pickup and a drop-off. `Server.Logic.HouseReservations` gives each
  player a free place they have never seen, or else one of the two longest unseen (`recentPlaces` in the profile, the latest last).

## Tests

Unit tests are ModuleScripts in `tests/Cases/` (`<Module>_Test.luau`). Run them in Studio during Play,
on the server: `require(game.ServerStorage.UnitTest.RunUnitTest)()`; results print to Output.

Multiplayer checks (Studio Test → Clients and Servers): `MovingEmpireDebug:Invoke("snapshot")` returns the live job
state and the `Logic/WorldInvariants` violations (empty when consistent). `tools/mptest/ClientDriver.luau` drives a
test client through the real remotes and prompts only.

## Toolchain

All tools are pinned in `rokit.toml` and installed with `rokit install`.

| Tool     | Purpose                     | Config                           |
| -------- | --------------------------- | -------------------------------- |
| rojo     | Sync / build                | `default.project.json`           |
| selene   | Linting                     | `selene.toml`                    |
| stylua   | Formatting                  | `stylua.toml`, `.styluaignore`   |
| luau-lsp | Editor support, type checks | `.luaurc`, `.vscode/settings.json` |
| wally    | Packages                    | `wally.toml`                     |

## Validation commands

Run from the repo root. Each command is one line, so it works in PowerShell and Bash:

```powershell
rojo build default.project.json -o build.rbxl
stylua --check src tests
selene src tests
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json --definitions=@roblox=.luau-lsp/globalTypes.d.luau --settings=.vscode/settings.json src tests
```

- The build goes to `build.rbxl` (gitignored) so it never overwrites `MovingEmpire.rbxl`, which may hold Studio work.
- `stylua src` fixes formatting instead of checking it.
- `luau-lsp analyze` exits non-zero only on type errors; read its lint warnings too.

`.luau-lsp/globalTypes.d.luau` is gitignored. Fresh-clone setup, including downloading it, is in `README.md`.
The download URL is pinned to the luau-lsp tag that matches `rokit.toml`; when you bump luau-lsp, change the
tag in the URL and download it again.

## Luau conventions

- **Every `.luau` file starts with `--!strict`.** `.luaurc` also sets `languageMode: strict` as the default.
  Do not use `--!nonstrict` or `--!nocheck` without a comment explaining why.
- Annotate function parameters and return types on anything a module exports.
- Define shared types in the module that owns them and `export type` them; never use `any` to silence an
  error. Narrow `Instance?` results (`FindFirstChild`, `WaitForChild` with timeout) before use.
- Each ModuleScript returns exactly one value (usually a table).
- Use `game:GetService("X")`, never `game.X`.
- No `_G` / `shared`; share code through ModuleScripts in `src/shared`.
- The server is authoritative: validate every RemoteEvent/RemoteFunction argument on the server.
- Code must pass `stylua --check`, `selene` and `luau-lsp analyze` with no errors before it is committed.

## Wally

Server dependencies: `ProfileStore` (`lm-loleris/profilestore`), mapped as `ServerScriptService.ServerPackages`.
Run `wally install` after cloning or changing `wally.toml`; commit `wally.lock`. `Packages/` and
`ServerPackages/` are gitignored.

When adding the first shared package, add `"Packages": { "$path": "Packages" }` under `ReplicatedStorage`
in `default.project.json`.

## Scope rules

- Do not touch the BunkerBoss or Reel Rift projects from this repo.
- Do not commit or push without the owner's review.
