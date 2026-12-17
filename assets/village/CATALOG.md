# Village art catalog (Kenney "RTS medieval")

Use `scripts/village/village_art.gd`: `texture(role, owner=0)`, `tile_region(name)`, `faction_tint(owner)`. `preview.png` shows every role.

## Sheet
`tiles/medieval_tilesheet_corrected.png`, 1760x704, 18 cols x 7 rows, tile 64x64, margin 32, spacing 32.
Tile (c,r) rect = `(32 + 96c, 32 + 96r, 64, 64)`. Cols 0-3 are opaque ground tiles; cols 4+ in rows 3-6 are transparent object sprites centred in the cell; cols 4-8 rows 0-2 are dirt-path autotiles on grass (cols 9-12 same on transparent); cols 13-16 rows 0-2 are building sprites (duplicates of structures/).

## Units (128x128 PNG, drawn centred, body ~40x50 px, feet near y=88, so origin about (64, 88); front-facing, no directional frames)
Four colour sets are in the pack: blue (01-05, 01b), red (06-11), green (12-17), grey (18-23), plus 24 (blue female). `texture(role, owner)` picks owner 0 blue, 1 red, 2 green, 3 grey. For more factions use `modulate = faction_tint(owner)`.

| Role | blue / red / green / grey |
|---|---|
| worker (bare-chested male) | 01 / 07 / 13 / 19 |
| gatherer (female, apron; legacy berry gatherer) | 01b / 06 / 12 / 18 |
| healer (hooded, staff) | 02 / 08 / 14 / 20 |
| swordsman (hood, blade) | 03 / 09 / 15 / 21 |
| axeman (shield, axe) | 04 / 10 / 16 / 22 |
| priest (crowned, white robe) | 05 / 11 / 17 / 23 |
| archer **PLACEHOLDER** (no bow sprite) | reuse swordsman |
| rider **PLACEHOLDER** (no horse sprite) | reuse axeman, scale up |

Legacy mapping: worker1=01, gatherer1=01b, fighter1=03, berry_icon=02, worker2=07, house_simple=structure 17.

## Structures (128x128 PNG; sprites are laid out for a tile grid, so vertical placement inside the frame varies: castle fills y 0-76, watchtower y 56-128. Anchor the whole 128 frame, not the art bbox; the bottom edge is not a common baseline)
| Role | File |
|---|---|
| town_centre | 06 (big castle) |
| house | 17 (green roof, leaf) ; 18 plain variant |
| hut | 10 (small green tent) |
| farm | 19 (granary, yellow/red) ; windmill blades 13-15 are animation frames |
| lumber_camp | 16 (open green shed) |
| watchtower | 23 (green tower with round window; 01 red tent as alt) |
| outpost | 02 (red twin-tower gatehouse) |
| war_camp / barracks | 05 (grey keep, orange banner) |
| mine | 08 |
| stables | 21 |
| shrine / temple | 04 (cross) |
| forge / workshop | 20 (chimney); 03 alt |
| market | 22 ; 07 alt |
| longhouse | 09 |
| statue | 12 |
| wall **PLACEHOLDER** | 02 gatehouse; real walls need tinted/stone tiles |

## Terrain and resources (tile coordinates, see `TILES` in village_art.gd)
- grass (0,0)/(1,0); sand (2,0)/(3,0); dirt (0,1)/(1,1); stone ground (2,1)/(3,1); water (0,2)/(1,2) (no shore autotiles); snow (2,2)/(3,2).
- Forest tiles (0-3,3) round trees, (0-3,4) pines, increasing density, on grass. Single trees (transparent): (4..7,3). Stump (8,3), log (9,3).
- Rocks (4..7,4); stone ore (8,4); gold ore (9,4); plain bush (10,4). Brown clay rocks (4..7,5); copper ore (8,5), copper+gold (9,5).
- Berry bush (10,5), opaque with grass behind it. Fields: (0-3,6) crates/hay; sprouts (0-3,5).
- Campfire (17,6).
- mountain **PLACEHOLDER**: stone ground tile + rock sprites. flowers **PLACEHOLDER**: sprouts (2,5); the pack has no flowers.

## Fonts
`fonts/Kenney Pixel.ttf`, `fonts/Kenney_Future_Narrow.ttf`.
