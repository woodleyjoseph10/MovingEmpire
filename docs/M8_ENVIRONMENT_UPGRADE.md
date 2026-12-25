# City environment upgrade (2026-12-22)

Owner's brief: turn the city into a premium, detailed, stylised environment without rebuilding it. Roads, building places, neighbourhoods and
the edge of the map stay as they are. Built in `citytest.rbxl` from the uploaded models (the city before it: `citytest_before_upgrade.rbxl`); **the live game
still shows the old map**.

## Audit of the M8 city, and what was done

| Found | Done |
| --- | --- |
| Homes stood on open lawn: no side or back boundary, few garages, nothing in the yard | 30 yards that grow into the free land beside each home, with board fence or hedge; sheds, patios, swings, vegetable beds, path lights; 9 garages, each its own design |
| The old Downtown stood on grass; City Square was empty | Paving from street to street, 36 raised gardens with trees, hedges and benches, car parks; a square with a fountain, market stalls, kiosks and cafe tables |
| Work sites were single buildings on a lawn | Paved yards with steel fence, gate booth, containers, trailers, pallets, tanks and floodlights |
| Avenues had a flat green strip and no approach marks | 36 planted median beds, stop lines, lane arrows, parking places marked at every bay, mended asphalt |
| The inside of Lake Loop was a wood | A lake with dock, boats, reeds and willows |
| One grass tone; steep hills with ball-shaped bushes; the land ended in an edge | Lighter lawns, lower hills with leafy trees, 34 low mounds, pale mountains behind the hills, woods without round soil discs |
| Strips of verge lay on the City Square ring road | Fixed in `BuildSidewalks` |

Already there, so not redone: kerbs, traffic lights, street lights, stop and name signs, drains, bus stops, hydrants, bins, window frames, roof equipment
and the materials of the facades. The facades of homes and buildings were not changed.

## Where it is

- Models: `assets/blender/city/yards.py` (`Yards.glb`), lower hills in `park.py` (`Park.glb`), a lighter bookshelf in `furniture.py` (`Furniture.glb`).
  Uploaded with the owner's yes on 2026-12-22 (moderation Approved); ids in `BuildHome.PACKS` and `assets/AssetManifest.json`.
- Placement: `tools/city/DressYards.luau`, called by `DressCity` before the bins, hedges and trees, so those keep clear of it.

## Checks (Edit mode, 2026-12-22)

- Biggest truck along every lane: 10,854 spots, none blocked. Medians stay open at the mouth of an alley.
- 550 job pieces reachable, with the same 11 tight boxes as before. Pedestrian runs unchanged (147). 272 of 272 unit tests.
- Triangles in the heaviest direction (102 degrees wide, 400 studs, interiors counted, distance models not):

| Place | Before | After |
| --- | --- | --- |
| Homes | 369k | 397k |
| Shops | 340k | 370k |
| Park Loop | 328k | 352k |
| Lake | 326k | 339k |
| Depot | 403k | 404k |
| Estates | 550k | 546k |
| Downtown | 248k | 272k |
| East side | 198k | 264k |
| New downtown (south) | 218k | 234k |
| Works | 152k | 162k |

The aim is 360k. The estates and the depot were over it before this work; the homes and shops are now too. Only a phone run can tell whether that
matters. Later (2026-12-23): two-player test passed, and 60 fps in all 12 views on the test phone, up to 601k triangles.
