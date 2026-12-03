# CHANGELOG

## world-blockout-0.4 — 2026-12-03 (branch `m1-prototype`)
- Open ocean extended 2048 studs beyond the play area on every side (D-019); heightmap region X ±2752,
  Z −4112 … +2912. New exports `Seabed_OuterOcean_Tiles` and `World_PlayBoundary_InvisibleWalls`.
- New render `world_ocean_extent.png`; import guide updated (Terrain Replace Air → Water, invisible walls).

## world-blockout-0.3 — 2026-12-03 (branch `m1-prototype`)
- Hub rebuilt as an original village (D-018): larger island, districts, river/lake/waterfall, bridges, farm,
  orchard, forest, paths, lighthouse; wider sea around the hub (seabed X ±640, Z to +800).
- Vendored Kenney Fantasy Town Kit 2.0 (CC0) + extra Nature Kit pieces + Pirate `flag-high`; new
  `tools/blender/townkit.py` modular house assembler; `thirdparty.py` fixes shared `colormap` name clashes.
- Building facing fixed (doors face their street/plaza).
- 266 objects, ≈516k tris, max mesh 8,068; export re-import check 20/20 PASS. New renders `hub_town_square.png`,
  `hub_farm_river.png`; all renders refreshed.

## world-blockout-0.2 — 2026-12-03 (branch `m1-prototype`)
- Vendored 5 CC0 packs (only used files + original licenses) in `assets/thirdparty/` with source/SHA-256 README.
- New `tools/blender/thirdparty.py`: library loader, ground placement, chunk merge (≤8k tris), per-zone tint.
- `build_world.py`: Kenney palms/rocks/greenery/harbor boats+buoys+cargo on the hub; Quaternius rocks and sea
  plants in Zones 1–2; boat wrecks with cargo in Zone 1; statue ruin sites in Zone 2; Kenney shipwrecks, cargo
  debris and sunken-kingdom statues in Zone 3; Kenney wreck as Dreadjaw arena giant wreck; render-only fish.
- FBX export now embeds textures (`path_mode=COPY`). New `assets/manifest/thirdparty_usage.json`.
- 191 objects, ≈361k tris, max mesh 8,068; export re-import check 20/20 PASS. Renders refreshed.

## world-blockout-0.1 — 2026-12-03 (branch `m1-prototype`)
- Added `tools/blender/build_world.py` + `verify_exports.py` (bpy 5.3, headless) generating the full world
  blockout: Main Island hub, Zone 1 Sunlight Coast, Zone 2 Coral Garden, Zone 3 Shipwreck Graveyard, Dreadjaw arena.
- Outputs: `assets/blend/the_salvage_world.blend`, `assets/exports/world/*.fbx|*.glb`, seabed heightmap,
  `assets/manifest/world_layout.json`, `world_objects.json`, `export_verification.json`, 7 renders in `docs/renders/`.
- 161 objects, ≈185k tris; export re-import check 20/20 PASS. Studio import not verified (see `docs/WORLD_BLOCKOUT.md`).

## m1-0.1.0 — 2026-12-03 (branch `m1-prototype`)

M0
- Recorded environment (remote cloud, no Studio/MCP/Blender) in `docs/SETUP.md`.
- Stored Bible, master prompt and handover README unchanged in `docs/` (SHA-256 identical to uploads).
- Rojo chosen as single script writer (`default.project.json`); `CLAUDE.md`, DECISIONS, TEST_REPORT created.

M1 Prototype v0.1 (source + headless tests; Studio integration NOT RUN)
- `src/server/Core/`: ServerConfig (centralized, stable IDs), ConfigValidator, Rng/Clock adapters (seeded/fake),
  LootTable, NodeWorld (hidden node lifecycle, density budget, 30 s release, 60 s despawn, replacement 5–10 s at a
  different valid point), Detection (5-step intensity, marker ≤3 studs, 15 s token), Digging (validated hits,
  first-hit claim, private progressive reveal, atomic bag/pending reward, exactly-once), Inventory (stacks/slots),
  Economy (server prices, idempotent sale, death penalty), Combat (urchin contact, knife hit, contribution drops,
  respawn), Vitals (O2/HP, station refill), RateLimiter, Validate, PublicConfig (sanitized), ProfileStore
  (in-memory, test only), GameCore (composition + remote handlers).
- `src/server/World.luau` + `Main.server.luau`: runtime blockout (terrain sand + water, station island, dock,
  boundaries, rocks), R6 StarterCharacter, Finn R6 NPC with ProximityPrompt, Sea Urchin, primitive detector/shovel/knife
  tools, remotes, 10 Hz tick, HP mirroring, death/respawn.
- `src/client/`: HUD (HP/O2/CR/bag/zone/signal/dig/toasts/pending/inventory/Finn), touch buttons, Ctrl/C descend,
  detector polling + beep, hold-to-dig/attack, local reveal visuals, others' dig FX.
- `tests/`: 68 tests incl. 200k-draw loot frequency check and real-time claim/despawn timing.
- `places/TheSalvage_M1.rbxlx`: Rojo-built snapshot.
