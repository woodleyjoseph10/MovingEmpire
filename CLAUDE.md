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

- The district layout (`Workspace.District`: depot, properties, destinations) is built in the place file,
  not in Rojo. `*.rbxl` is gitignored, so `MovingEmpire.rbxl` is its only copy: back it up. Code reads it
  only through `src/server/World/District.luau`, which documents the expected names.
- `ContractSystem` owns contracts. Clients can only accept an offer or abandon; every later state is
  derived on the server (`Shared.Logic.ContractLogic`), and payment happens once (`paid` flag) through
  `EconomySystem`. XP and stats go through `CompanySystem`.
- `FurnitureSystem` (items, carrying welds), `CargoSystem` (truck slots), `VehicleSystem` (trucks, seat
  access, network ownership, speed sanity checks), `PropertySystem` and `DeliverySystem` are driven by
  `InteractionSystem`, the single `FurnitureAction` handler. Clients send ids and slot numbers only,
  never positions.
- New furniture types: one entry in `Shared.Config.Furniture` plus a template in `assets/Templates`.

### Company progression (M2)

- `company.totalXp` is lifetime XP; the level is always derived from it with `Shared.Logic.Progression`
  (curve in `Shared.Config.Progression`). Never store or increment a level on its own.
- `CompanySystem` is the only writer of company XP, level and stats; it fires `LevelUp` once per award.
- Schema changes that rename or move fields need a step in `Data/Migrations.luau`; `Migrations.apply`
  migrates a copy and only replaces the profile if every step succeeds.

## Tests

Unit tests are ModuleScripts in `tests/Cases/` (`<Module>_Test.luau`). Run them in Studio during Play,
on the server: `require(game.ServerStorage.UnitTest.RunUnitTest)()`; results print to Output.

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
