# Asset manifest (M1)

No Blender assets were produced in M1. All visuals are runtime-created Roblox primitives (placeholders),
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
