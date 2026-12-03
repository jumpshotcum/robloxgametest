# Asset manifest

World blockout (Blender) assets are documented in `docs/WORLD_BLOCKOUT.md`; third-party CC0 models used there are
listed below. In-game M1 visuals are still the runtime primitives in the table at the end.

## Third-party models (CC0 1.0)

| Pack | Author | License | Files in repo | Per-model usage |
|---|---|---|---|---|
| Pirate Kit 2.1 | Kenney | CC0 | `assets/thirdparty/kenney_pirate_kit/` | `assets/manifest/thirdparty_usage.json` |
| Watercraft Pack 2.0 | Kenney | CC0 | `assets/thirdparty/kenney_watercraft_kit/` | same |
| Nature Kit 2.1 | Kenney | CC0 | `assets/thirdparty/kenney_nature_kit/` | same |
| Stylized Nature MegaKit (Standard) | Quaternius | CC0 | `assets/thirdparty/quaternius_stylized_nature_megakit/` | same |
| Fantasy Town Kit 2.0 | Kenney | CC0 | `assets/thirdparty/kenney_fantasy_town_kit/` | same (hub buildings via `tools/blender/townkit.py`) |
| Animated Fish Pack | Quaternius | CC0 | `assets/thirdparty/quaternius_animated_fish/` | render only |

Sources and zip SHA-256: `assets/thirdparty/README.md`. Credit line for the game: "3D models: Kenney (kenney.nl), Quaternius (quaternius.com) — CC0".

## M1 runtime placeholders

No Blender assets are used by M1 game code. All visuals are runtime-created Roblox primitives (placeholders),
defined in code so they are original and reproducible.

| ID | Source | Export | Tris | Collision | Status |
|---|---|---|---|---|---|
| station_island / dock / sign | `src/server/World.luau` (Parts) | n/a | primitive | Part | PLACEHOLDER |
| seabed_zone1 | Terrain Sand + Water `FillBlock` | n/a | terrain | terrain | PLACEHOLDER |
| rock_landmark x3 | `World.luau` Ball parts | n/a | primitive | Part | PLACEHOLDER |
| detector_starter (rod + round coil) | `Main.server.luau` `giveTools` | n/a | primitive | none (Massless) | PLACEHOLDER |
| shovel_basic (handle + blade) | `Main.server.luau` | n/a | primitive | none | PLACEHOLDER |
| diving_knife | `Main.server.luau` | n/a | primitive | none | PLACEHOLDER |
| sea_urchin | `World.makeUrchin` | n/a | primitive | query only | PLACEHOLDER |
| npc_finn (R6) | `Players:CreateHumanoidModelFromDescription(..., R6)` | n/a | default R6 | R6 | PLACEHOLDER |
| dig marker / mound / reveal object | `src/client/Effects.luau` (local only) | n/a | primitive | none | PLACEHOLDER |
| detector beep | `rbxasset://sounds/electronicpingshort.wav` (built-in content path) | n/a | — | — | NOT VERIFIED |
