# M8: a real downtown and a larger map

Status: **plan approved by the owner on 2026-12-22**, starting with one finished stretch of Broadway to judge the style.
Part of `M8_CITY_PLAN.md`; its rules (no two buildings alike, trucks never meet a step, 30 fps on a phone) still hold.

![Map](m8_downtown_map.png)

**2026-12-22:** the owner's environment brief replaces the cartoon look of the first Broadway block. The map and the plan below stay; the
look is now "City look" in `STYLE_GUIDE.md`.

## Why

The owner sent three pictures of cartoon cities (dense brick and purple streets, a pale skyline, puffy clouds) and wants a larger
map with a downtown like them, reworking existing buildings where needed. Today's Downtown has eight job buildings standing apart on grass:
blank side walls and gaps, where the pictures show closed street fronts with towers behind.

## Goals

- New land south of South Avenue: Broadway down the middle, First and Second Street across, Skyline Drive round it.
- About 64 new buildings, all different designs: some 50 on the new land, 14 that close gaps in the old Downtown.
- 8 new Downtown job places (16 in all). The unlock (level 6 and the permit) stays.
- The far side ends at a river and promenade with a pale skyline, scenery only.
- The old Downtown and the shops get brick walls and richer roof edges.

Not in it: changes to the homes, new trucks, new job types, places to enter. It fails if it looks like the old Downtown with more boxes, if
two buildings look alike, or if a phone cannot run it.

## Approaches

1. **Grow south from City Square (chosen).** Flat roads, close to the depot, today's City Square becomes the way in.
2. Only fill in the old Downtown. Less work, but the map does not grow.
3. An island behind a bridge. The best view, but trucks stop at any step and the trips get long.

## Roads

| Road | Class | Route | Bend |
| --- | --- | --- | --- |
| Broadway | Avenue | (250,480) → (250,960) | – |
| Skyline Drive | Street | (50,480) → (50,960) → (510,960) → (510,480) | 70 |
| First Street | Street | (50,640) → (510,640) | – |
| Second Street | Street | (50,800) → (510,800) | – |

Traffic lights at (250,640) and (250,800). Blocks are paved to the walls: 128 or 188 wide, 88 or 96 deep.

New job places, each in front of a building that stands in `BLOCKS` (positions in `CityLayout.SITES`): Department Store (250,545, at
Broadway Store), Empire Offices (250,697), Skyline Hotel (250,857), Brick Lofts (146,640), Radio House (403,640), Art Studios (145,800),
Daily Paper (364,800), Riverside Club (359,960). The sidewalk goes down at the bay as at every site; a strip along the front
(`STEP`) and the feet of the hotel's canopy (`POSTS` in `DressCity.luau`) stay up.

## The look

- Buildings stand wall to wall, 40 to 130 studs high, taller towards Broadway. Fronts in brick red, orange, purple, teal, sand and gold with cream
  trim; deep roof edges on brackets, fire escapes, awnings, water tanks, roof gardens, a few playful round shapes and balloons.
- Brick is Roblox's own `Brick` material on the wall mesh, which is already separate from the trim. No textures to upload.
- Sidewalks in warm orange with lilac kerbs; round trees in big pots instead of trees on grass.
- Clouds: a few large white meshes over the whole city. Skyline: pale blue-lilac towers without windows.
- At most about 9,000 triangles for a building (the first twelve have 72,000 together); walls that nobody can see get no detail.

## Order of work

1. **Broadway from South Avenue to First Street, both sides (12 new buildings, Loft and Tech Hub stay), trees, clouds, skyline.** Shown to the
   owner as a local preview before any upload.
   *Built and shown on 2026-12-22; the owner approved the style.* `assets/blender/city/downtown.py` makes the models, `BLOCKS` and
   `PAVED` in `tools/city/DressCity.luau` place them. Uploaded on 2026-12-22 with the owner's yes.
2. **The other four blocks (27 new buildings) and the promenade on the river.** The owner approved the new look on 2026-12-22 and asked for these.
   *Built and uploaded on 2026-12-22; edit-mode checks only, not played yet.* Models: `assets/blender/city/downtown_south.py` (pack `DowntownSouth`). With roof and spire they are 37 to 158 studs high, the tallest at Broadway. The block corners at the
   bends of Skyline Drive are round paving (`ROUNDED`), the promenade is `QUAY` in `DressCity.luau`. `Pedestrians.M8_RUNS` now covers
   the whole district. Its job places wait for step 4.
3. The gaps in the old Downtown; brick and roof edges on the existing buildings there and on the shops.
4. Job places and pay rates. Uploads, pedestrians and windows that glow at dusk are done.
   *Built on 2026-12-23. Two-player test passed the same day:* one office job, Department Store to Daily Paper, all 16 pieces walked and the truck
   driven on the roads all the way from the depot; paid once ($1,919), no errors, the second player saw it and was refused at the truck. The other six
   new places have only edit-mode checks. A full office job (16 pieces) fits at all 16 Downtown places. The new
   office rate is in `M8_CITY_PLAN.md` and goes live with the map.
5. All checks, a two-player test, and a phone run.
