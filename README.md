# MovingEmpire

A Roblox game built with [Rojo](https://rojo.space). Project conventions and validation commands are in
[CLAUDE.md](CLAUDE.md).

## Fresh-clone setup (Windows PowerShell)

Run every command from the repository root.

1. Install [Rokit](https://github.com/rojo-rbx/rokit) if it is not already installed
   (`rokit --version` should print a version).
2. Clone the repository and enter it:

   ```powershell
   git clone https://github.com/woodleyjoseph10/MovingEmpire.git
   ```

   ```powershell
   cd MovingEmpire
   ```

3. Install the pinned toolchain (Rojo, Selene, StyLua, luau-lsp, Wally) from `rokit.toml`. Rokit asks you
   to trust each tool the first time; accept the five tools listed in `rokit.toml`.

   ```powershell
   rokit install
   ```

4. Download the Roblox type definitions used by `luau-lsp analyze`. The URL is pinned to luau-lsp 1.71.0,
   the version in `rokit.toml`; change both together.

   ```powershell
   New-Item -ItemType Directory -Force .luau-lsp | Out-Null
   ```

   ```powershell
   curl.exe -sSL -o .luau-lsp/globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.71.0/scripts/globalTypes.d.luau
   ```

5. Install Wally packages (ProfileStore, used for saving player data):

   ```powershell
   wally install
   ```

6. In VS Code, install the recommended extensions when prompted (listed in `.vscode/extensions.json`):
   Luau Language Server, StyLua, Selene and Rojo. Restart VS Code after step 3 so the StyLua extension finds
   the pinned `stylua` that Rokit puts on your PATH.
7. Check that everything works:

   ```powershell
   rojo build default.project.json -o build.rbxl
   ```

   ```powershell
   stylua --check src tests
   ```

   ```powershell
   selene src tests
   ```

   ```powershell
   rojo sourcemap default.project.json -o sourcemap.json
   ```

   ```powershell
   luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json --definitions=@roblox=.luau-lsp/globalTypes.d.luau --settings=.vscode/settings.json src tests
   ```

   All five should finish without errors. `build.rbxl`, `sourcemap.json` and `.luau-lsp/` are gitignored.

8. To work live in Studio, run `rojo serve` and connect with the Rojo Studio plugin.

`MovingEmpire.rbxl` is never used as a build output, so the build cannot overwrite a place file you saved
from Studio.
