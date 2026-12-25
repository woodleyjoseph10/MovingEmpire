# City life (2026-12-23)

Owner's brief: study how the best Roblox games make a map feel alive (movement, sound, light, particles, details that react to
players), use the same techniques here without hurting performance, and leave steps that a swarm of Sonnet agents can follow.

Everything here is client-side, runs only on the M8 map, and is in `citytest-sounds.rbxl` (without the bells, horns and children: `citytest-cartoon.rbxl`; with the look before the cartoon one: `citytest-life2.rbxl`; without the second layer: `citytest-jobs2.rbxl`). **The live game still shows the old map.**

## What the research says

| Technique | Where it comes from | In Moving Empire |
| --- | --- | --- |
| Nothing stands completely still: trees, doors and boxes move, by tweens and light scripts | Roblox, [Develop a moving world](https://create.roblox.com/docs/resources/the-mystery-of-duvall-drive/develop-a-moving-world) | New: `WindController` |
| A quiet tonal bed plus sounds of the place, changing with area and time of day; not one mixed loop everywhere | Roblox, [Design dark soundscapes](https://create.roblox.com/docs/resources/the-mystery-of-duvall-drive/design-dark-soundscapes); [environmental audio tutorial](https://devforum.roblox.com/t/ambientsorcery%E2%80%99s-tutorial-1-creating-compelling-environmental-audio/3507022); [audio tutorial](https://devforum.roblox.com/t/ruskis-tutorial-4-how-to-immersify-your-experience-with-audio/3278500) | New: eight beds, and bells and horns now and then (`SoundEventController`) |
| Pollen, fireflies, leaves and smoke fill empty air | [Lived-in map thread](https://devforum.roblox.com/t/how-can-i-make-my-map-feel-more-lived-in/3570003) | New: `AirController`; leaves were there |
| Weather that everyone sees at once is an event | [Jailbreak](https://jailbreak.fandom.com/wiki/File:Weather.jpg), [Grow a Garden](https://beebom.com/grow-a-garden-weather-events), [Fisch](https://beebom.com/fisch-weather-and-admin-events) | New: showers (`Weather`) |
| A day that moves changes light, lamps and mood | Fisch, Grow a Garden | Was there (`DayController`); rain now blends over it |
| Plants give way to the player, but only near ones: drawing is the main cost | [SkinnedGrass](https://devforum.roblox.com/t/skinnedgrass-performant-interactive-foliage/3364812), [BaseGrass](https://devforum.roblox.com/t/basegrass-custom-performant-grass-system-devlog/2412333) | New: grass, reeds and bushes bend |
| Few, small, short-lived particles; no shadows on moving things; caps per device | Roblox, [design](https://create.roblox.com/docs/performance-optimization/design) and [improve](https://create.roblox.com/docs/performance-optimization/improve) performance, [particle emitters](https://create.roblox.com/docs/effects/particle-emitters) | Caps below |

Limits of the research: the big studios publish little about this. The rows on Jailbreak, Fisch and Grow a Garden come from wikis and game
sites, not from their developers; nothing solid was found on Adopt Me or Bloxburg.

## What is built

| Module | What it does | Cap: desktop / touch |
| --- | --- | --- |
| `Config/CityLife` | Every number: plants, effect spots, areas, pigeon places, showers | |
| `Logic/Breeze`, `Weather`, `Areas` | Pure: wind and bending, showers from the server clock, neighbourhood weights | |
| `LifeController` | Halves the caps after 4 s under 28 fps, gives them back after 20 s over 32 fps, never under a quarter | |
| `WindController` | Trees, bushes, grass and boats sway; plants bend away from people and trucks. "Reduced motion" keeps only the bending | 48 / 18 pieces, 30 times a second |
| `AirController` | Factory smoke, grills, manhole steam, fountain spray, fire pits at dusk, pollen by day, fireflies at dusk, rain | 8 / 4 fixed emitters; 260 / 90 drops a second |
| `SoundscapeController` | Suburb, city, industry, water, leaves, crickets, rain, children at the playground (dry days only); faded by place, quieter under a roof | a loop loads when first needed |
| `SoundEventController` | Every 12 to 35 s a chance of a church bell or horn (city) or a bicycle bell (city and homes, not in rain). Silent under a roof | one at a time |
| `PigeonController` | One flock near you; flies up from people (13 studs) and trucks (26) | 7 / 4 birds |
| `PedestrianController` | A walker who sees you within 11 studs waves, once in 40 s. In rain new walks are up to 1.35 times faster, and every second walker without a dog opens an umbrella | 4 / 2 umbrellas |
| `FootstepController` | Your own steps: soft on grass, brighter on wood, louder on wet hard ground (`Logic/Footsteps`) | |
| `TruckAirController` | From 18 studs per second a truck stirs up leaves, or spray in rain | 2 trucks; 24 / 10 a second |
| `DogController` | A dog turns its head to you within 14 studs and wags faster | |
| `TrafficController` | Headlights also come on in rain. A car honks at whoever blocks it for 4 s (person, truck, furniture), never at a red light | one honk in 20 s |
| `AirController`, moths | Round every fourth street lamp, at dusk when it is dry | inside the 8 / 4 |
| `DayController` | Blends the rain look and cloud cover over the time of day | |

A shower is 150 s in every 1,100 s. Everyone gets it at the same moment and nothing is sent.

## Checks (Edit mode, 2026-12-23)

- Unit tests 283 of 283, 11 of them new. Truck lanes 10,854 spots, 0 blocked; pedestrian runs unchanged; home jobs 550 pieces, the same 11 notes.
- `start()` of the six new or changed controllers together at City Square: no errors, 53.2 fps before and 51.8 after. Wind script: 0.03–0.26 ms a step.
  Rain at 340 drops a second: 58.6 → 55.9 fps, so it was lowered to 260.
- A tuft beside a visitor leaned 33° and went back to 3° within three seconds. All eight sounds load (seven beds and the pigeons).
- **Two-player Local Server test (2026-12-23):** a Starter Move and a Family Move (10 pieces, bought Box Truck) finished and paid once each;
  no server errors or invariant violations. Grass bent 42° under a player and stood up again, pigeons flew from a player and from a truck, a
  walker waved, the shower and its sound were the same in both windows. Frame rate on one PC with three game windows: 39–45 dry, 40–43 in rain.
  It showed one fault: two stutters left the caps at a quarter for good (1 pigeon instead of 7). `LifeController` now needs two bad windows in a
  row and gives the caps back over 32 fps. Seen in play after a restart: 7 pigeons after a 1.5 s stutter, 3 after 5 s, and 7 again later. A Studio
  window in the background drops to a flat 15 fps and loses effects too: judge effects in the window you play in.
- The owner listened to the sounds in play on 2026-12-23 and approved them.
- Phone run on 2026-12-23 in dry weather: 60 fps on average in all 12 views (numbers in `M8_CITY_PLAN.md`).
- **Second layer (Edit mode, 2026-12-23):** 288 unit tests pass; truck lanes, 152 pedestrian runs and home jobs unchanged. New effects switched on and
  off in turn at one view in rain: 59.1 and 58.9 fps (Studio stops at 60). No errors from the eight controllers that run without a player.
- **City sounds (2026-12-24, Edit mode):** the owner chose the church bell, car horn, bicycle bell and children. 291 unit tests pass, all four load and play, no errors.
  Volumes were set by measured level, not by ear.
  Two-player test the same day: a car honked once, 4.4 s after a player stopped it, and gave way after 14 s; the children play at the playground, loop, and fade out within
  70 studs; bell, horn and bicycle came one at a time downtown; none in 50 s inside a home. No errors or invariant violations, 58 to 60 fps in both windows.
  The owner listened and approved them the same day. **Not checked:** the honk at a red light in play (unit test only), and a phone.
- **Not checked:** the second layer in play (footsteps, headlights, a dog looking at you, umbrellas on people who walk), rain on a phone, and a low-end phone.

---

# Swarm steps

State on 2026-12-23: tasks 2, 3, 5, 6 and 7 and the headlights of task 4 are built. The horn (task 4) and task 1 were built on 2026-12-24 with the
sounds the owner chose (first choices; no far horn, wind chimes or ice cream truck). The code is the truth where the steps below differ. Task 8 is not started. All new tests are in `tests/Cases/CityLife_Test.luau`.

Sounds offered (all Pro Sound Effects, free, they load). Its library has no garden bird, dog or fountain that fits; the suburb and water beds have birds and water.

| Sound | First choice | Second choice |
| --- | --- | --- |
| Church bell, city | `9113804175` Church Bell Single Hits Double At Head 2, 8.6 s | `9113804401` Church Bell Soft Clanking Hits 2, 4.2 s |
| Car horn, city and traffic | `9113013987` 1998 Ford Expedition V8 Suv Horn Honks 1, 0.7 s | `9113019260` 2007 Dodge Charger Horn Honking 5, 1.3 s |
| Far horn, industry | `9120249760` Train Horn 3, 7.7 s | `9120287545` Tugboat Horn 2, 3.1 s |
| Bicycle bell, city and suburb | `9125390528` Bicycle Bell Ringing Single Double, 3.4 s | `9125390321`, same title, 4 s |
| Suburb | `9120749869` Wind Chimes 1, 7.5 s | `9114861011` Ice Cream Truck Bell 2, 6.6 s |
| Children, playground | `9114295857` Elementary School Playground 1, 34.8 s | `9112842611` |

**Goal:** the second layer of city life: random sounds, footsteps, and people, cars, dogs and trucks that react to rain and players.

## Before you start (owner or coordinator)

- [ ] M8 is not committed. A git worktree would start without it, so all agents work **in `C:\dev\MovingEmpire` itself**, or the owner commits first.
- [x] Two-player test of what is built above comes first: do not stack a second layer on something nobody has played.

## Rules for every agent

- Read `CLAUDE.md`, this file and the module you copy the pattern from. Touch **only the files your task lists**.
- Never commit, push, publish, upload, start Play mode, or open the live place. Only task 9 uses Studio.
- Client-side only: no remotes, no server code, no saved data. Gate on `District:GetAttribute("Layout") == CityLayout.ID`.
- Pure decisions go in a function that a test can call without a player. New files start with `--!strict`.
- Every count goes through `LifeController.cap`, with a smaller number when `UserInputService.TouchEnabled`. No new lights, no shadows, no
  `CanCollide`, `CanQuery` or `CanTouch` on what you create. Nothing allocates per frame for things that are not on screen.
- One emitter needs its own part near its place: an emitter on a far-away part is not drawn.
- Check with your own output names, so agents do not overwrite each other (`<n>` is your task):

```powershell
stylua --check src tests
selene src tests
rojo build default.project.json -o "$env:TEMP\life<n>.rbxl"
rojo sourcemap default.project.json -o "$env:TEMP\life<n>.json"
luau-lsp analyze --platform=roblox --sourcemap="$env:TEMP\life<n>.json" --definitions=@roblox=.luau-lsp/globalTypes.d.luau --settings=.vscode/settings.json src tests
```

- Report: files changed, check output, what you could not verify. "Done" means zero errors in *your* files.

## Order

| Wave | Tasks | Why |
| --- | --- | --- |
| 1 | 0 alone | Puts all shared numbers in place, so nobody else edits shared files |
| 2 | 1 to 7 at the same time | No two share a file |
| 3 | 9 alone | One Studio, one tester |
| Apart | 8 | New models; ends at an upload that needs the owner's yes |

### Task 0: shared values
**Files:** `src/shared/Config/CityLife.luau`, `src/shared/Config/Sounds.luau`
- [ ] Add to `CityLife`: `EVENT_GAP = { 12, 35 }`, `EVENT_GAP_TOUCH = { 20, 50 }`, `HURRY = 1.35`, `HONK_AFTER = 4`, `HONK_PAUSE = 12`, `DOG_NOTICE = 14`,
  `WAKE_SPEED = 18`, `WAKE_RATE = 24`, `WAKE_RATE_TOUCH = 10`; preset `"Moths"` in the `Preset` type.
- [ ] Find free sounds by ProSoundEffects or Roblox: songbird, dog bark, car horn, church bell, ship or train horn, children playing (candidate
  `9112842611`), fountain. Give the owner two candidates each **to listen to**; put only the chosen ones in `Sounds`, with title and length as the others have.
  A sound the owner has not chosen stays out, and its task skips it.

### Task 1: sounds that happen now and then
**Files:** create `src/shared/Logic/SoundEvents.luau`, `src/client/Controllers/SoundEventController.luau`, `tests/Cases/SoundEvents_Test.luau`
**Copy the pattern from:** `SoundscapeController`
- [ ] `SoundEvents.pick(x: number, z: number, dusk: boolean, rain: number, roll: number): string?` returns the name of a sound, weighted with `Areas`.
- [ ] Tests: no birds when `rain > 0` or at dusk; bells and car sounds only where `Areas.near(CITY, …) > 0`; `roll` 0 and 0.999 never error; same input, same answer.
- [ ] The controller waits a random time within `EVENT_GAP`, then plays one through `Sfx` at level 0.3 to 0.8. Never two at once. Silent while `AirController.covered()`.

### Task 2: footsteps by ground
**Files:** create `src/shared/Logic/Footsteps.luau`, `src/client/Controllers/FootstepController.luau`, `tests/Cases/Footsteps_Test.luau`
- [ ] `Footsteps.tone(material: Enum.Material, rain: number): (number, number)` returns playback speed (0.8 to 1.25) and volume share (0.5 to 1.2).
- [ ] Tests: grass is softer and lower than concrete; wood is higher than concrete; rain makes hard ground louder; an unknown material gives `1, 1`.
- [ ] The controller changes the default running sound of the local character from `Humanoid.FloorMaterial`, only when the material changes, and again after a
  respawn. First check which class that sound has today; if the engine no longer creates one, stop and report. Do not write your own step sounds.

### Task 3: people in the rain
**Files:** `src/client/Controllers/PedestrianController.luau`, `tests/Cases/Pedestrians_Test.luau` (create if missing)
- [ ] `PedestrianController.pace(rain: number): number` returns 1 when dry and `CityLife.HURRY` in full rain. New walks use it for the tween time; the walk
  animation speed scales with it. A running tween is left alone.
- [ ] Every second walker opens an umbrella: two plain parts welded to the right hand, massless, one of four muted colours. Built once and hidden when dry.
- [ ] Tests: `pace(0) == 1`, `pace(1) == HURRY`, never decreasing in between.
- [ ] Keep `sees`, `greet` and `yieldToTrucks` as they are.

### Task 4: drivers who react
**Files:** `src/client/Controllers/TrafficController.luau`, `src/shared/Logic/TrafficLogic.luau`, `tests/Cases/TrafficLogic_Test.luau`
- [ ] `TrafficLogic.honks(stoppedFor: number, sinceHonk: number, byPlayer: boolean): boolean`: only for a player or their truck, after `HONK_AFTER`, with `HONK_PAUSE` between. Never at a red light.
- [ ] Headlights also come on in rain: today they follow `Lighting:GetAttribute("LampsOn")` alone; add `Weather.rain(now) > 0.3`.
- [ ] Tests: each rule above, true and false. Existing traffic tests stay green. No horn sound chosen in task 0: do the headlights only.

### Task 5: dogs that notice you
**Files:** `src/client/Controllers/DogController.luau`, `tests/Cases/Dog_Test.luau` (create if missing)
- [ ] `DogController.gaze(dog: CFrame, player: Vector3): number` returns the head turn in radians, at most 1.1 either way, and 0 beyond `DOG_NOTICE` or behind the dog.
- [ ] Turn the head smoothly and wag the tail twice as fast while the gaze is not 0. `frames` keeps its present result when the gaze is 0.
- [ ] Tests: left and right have opposite signs; far away and behind give 0.

### Task 6: air behind a truck
**Files:** create `src/client/Controllers/TruckAirController.luau`, `tests/Cases/TruckAir_Test.luau`
- [ ] `TruckAirController.rates(speed: number, rain: number, most: number): (number, number)` returns leaves and spray: both 0 under `WAKE_SPEED`; leaves only when dry, spray only in rain.
- [ ] Two emitters on a small part behind the rear axle of the **two** nearest trucks within 150 studs of the camera, updated five times a second. Colours: leaves from
  `AmbientController`, spray as `SPLASH` in `AirController`.
- [ ] Tests: the four cases above; the result never exceeds `most`; no error for a truck without wheels.

### Task 7: moths and warm lamps
**Files:** `src/client/Controllers/AirController.luau`, `tests/Cases/Air_Test.luau` (create)
- [ ] Preset `Moths` (sparkle texture, rate 3, size 0.12, life 2 to 3 s) at one in four `ME_StreetLamp_Glow`, at dusk only and not in rain. Replace the special case
  for `Fire` with a small table of presets that need dusk. Report the `SPOTS` row for `CityLife`; task 9 adds it.
- [ ] Tests: `chosen` picks between a fifth and a third of 200 grid places for `every = 4`, and the same ones each time.
- [ ] The cap of 8 / 4 fixed emitters does not change.

### Task 8: pieces that need new models (separate, slower)
**Files:** create `assets/blender/city/moving.py`; exports to `assets/blender/export/m7/city/`
- [ ] Meshes that move must be separate from their building, with the origin at the hinge: 3 flags, 4 different hanging shop signs, a swing seat, a weather vane. At most 300 triangles each.
- [ ] Follow "City look" in `docs/STYLE_GUIDE.md`; render previews and stop. **Upload needs the owner's yes, naming the pack and the Studio window.** Placing and moving them is a later task.

### Task 9: put together and test (one agent, the only one in Studio)
- [ ] Read every report and the whole diff; run all checks above. Add the row from task 7.
- [ ] Build to a **new** file (`rojo build tools/city/copy.project.json -o citytest-life2.rbxl`), open that, run `BuildCityRoads`, save. Never overwrite `citytest.rbxl`.
- [ ] Run `RunUnitTest`, `CheckCityRoads` (0 problems), `ScanPedestrianRuns` (147), `CheckHomeJobs` (550 pieces, 11 notes).
- [ ] In a scratch copy of that file run every changed controller's `start()` together in Edit, except those that need a `LocalPlayer`, for a minute. Pass: no errors, and at most
  3 fps lost against the same view before. Over that: lower the cap of the newest effect, do not raise the limit.
- [ ] Take pictures of City Square, the lake, a home street and a factory: dry, rain, dusk. Update the tables in this file and `CLAUDE.md`.
- [ ] Hand to the owner: the pictures, the numbers, the sounds to listen to, and the two-player test to run.
