# MovingEmpire

Roblox game built with Rojo. Source lives in `src/` and is mapped by `default.project.json`:

| Folder        | DataModel location                              |
| ------------- | ----------------------------------------------- |
| `src/shared`  | `ReplicatedStorage.Shared`                      |
| `src/server`  | `ServerScriptService.Server`                    |
| `src/client`  | `StarterPlayer.StarterPlayerScripts.Client`     |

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
stylua --check src
selene src
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json --definitions=@roblox=.luau-lsp/globalTypes.d.luau --settings=.vscode/settings.json src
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

`wally.toml` has no dependencies yet, so `Packages/` is not mapped in `default.project.json`.
When adding the first package:

1. Add it under `[dependencies]` (shared) or `[server-dependencies]`.
2. Run `wally install`. Commit `wally.lock`; `Packages/` is gitignored.
3. Add `"Packages": { "$path": "Packages" }` under `ReplicatedStorage` (and `ServerPackages` under
   `ServerScriptService` if used) in `default.project.json`.

## Scope rules

- Do not touch the BunkerBoss or Reel Rift projects from this repo.
- Do not commit or push without the owner's review.
