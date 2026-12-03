# World Blockout (Blender) — THE SALVAGE

Status: **BLOCKOUT / PLACEHOLDER ART**, produced headless with Blender 5.3.0 (`bpy` module) in a cloud
container. Not imported into Roblox Studio yet (no Studio in that environment). Purpose: let the owner review
the overall map scale, flow and landmarks before final art (Bible §3, §15: blockout before final assets).

## Source of truth

- Generator: `tools/blender/build_world.py` — deterministic (seed `20261203`). Edit the script and re-run to change
  the world; do not hand-edit exports. Hand edits in Blender are fine for exploration, but save them as a separate
  `.blend` so the generator output stays reproducible.
- Output `.blend`: `assets/blend/the_salvage_world.blend` (collections per zone; `98_RenderOnly_NoExport`,
  `99_Reference_NoExport` are not exported).
- Exports: `assets/exports/world/*.fbx` and `*.glb` (same content, two formats).
- Terrain heightmap: `assets/exports/terrain/seabed_heightmap_16bit.png` + `seabed_heightmap.json`.
- Gameplay layout (Roblox coordinates): `assets/manifest/world_layout.json` (spawn, NPC spots, stations, zone boxes,
  zone gates, dig volumes, quest markers, Dreadjaw arena).
- Object list with triangle counts: `assets/manifest/world_objects.json`; re-import check: `export_verification.json`.
- Preview renders: `docs/renders/*.png`.

Rebuild:

```bash
python tools/blender/build_world.py --root .
```

```bash
python tools/blender/verify_exports.py --root .
```

(`python` must have `bpy==5.3.0`, e.g. a venv with `pip install bpy==5.3.0`, or run the script inside Blender 5.x
via Scripting → Run Script after setting `ROOT` at the top.)

## Third-party CC0 models

Vendored in `assets/thirdparty/` (sources, licenses and zip SHA-256 in `assets/thirdparty/README.md`), loaded by
`tools/blender/thirdparty.py`, merged into chunk meshes ≤ 8 000 tris, and tinted per zone (Zone 3 darker).
Per-model usage counts: `assets/manifest/thirdparty_usage.json`. Fish (Quaternius) appear only in the renders
(`RENDER_FishSchools`); in game they will be spawned at runtime from the rigged FBX.

| Pack | Used for |
|---|---|
| Kenney Pirate Kit | palms, shore rocks, moored rowboats, cargo (barrels/crates/chests/cannons/masts), Zone 3 shipwrecks, arena giant wreck |
| Kenney Watercraft | fishing/sail boats, harbor buoys, Zone 1 sunken fishing boat |
| Kenney Nature Kit | island trees (forest/orchard/avenue), bushes/flowers, wooden bridges, fences, crops, lilies, signposts, statue ruins (Zone 2 ruin sites, Zone 3 sunken-kingdom statues) |
| Kenney Fantasy Town Kit | modular hub village buildings (walls/doors/windows/roofs/chimneys/banners, windmill, fountain, lanterns, benches) assembled by `tools/blender/townkit.py` |
| Quaternius Stylized Nature MegaKit | seabed rocks, sea plants (Zone 1–2) |
| Quaternius Animated Fish | render-only fish schools (Fish1–3, Manta ray, Dolphin; Shark/Whale not used) |

## Layout (Roblox coordinates, studs, water surface Y = 0, deeper zones toward −Z)

| Area | Roblox Z range | Seabed Y | Contents |
|---|---|---|---|
| Main Island hub (village) | +360 … −105 (island ≈ 510 × 470 studs, centre Z +130) | island top ≈ +18, hill ≈ +44 | see *Hub village districts* below |
| Zone 1 Sunlight Coast | −150 … −705 | −22 … −45 | bright sand ripples, rocks, seagrass, 5 quest fragment cairns, small boat wreck, Station Z1 buoy |
| Zone 2 Coral Garden | −705 … −1325 | −50 … −120 | reef ridge entry (gap at X −60…60), coral, kelp, canyon, 4 rock arches/caves, 3 ruin sites, Station Z2 buoy |
| Zone 3 Shipwreck Graveyard | −1325 … −1960 | −140 … −235 | drop-off, 6 shipwrecks, rock pillars, debris, whale ribcage, 3 sunken-kingdom sites, 3 Neptune altars, Station Z3 diving bell (underwater) |
| Dreadjaw arena (Z3) | centre (0, −245, −1730), r = 105 | −245 | basin, rim spires with entrance gap, giant wreck |

### Hub village districts (original layout, farming-sim genre feel)

All buildings face the street/plaza they belong to (front door toward the target, fixed in 0.3). Roblox X/Z:

| District | Centre (X, Z) | Contents |
|---|---|---|
| Town square / spawn | (0, +60) | cobble plaza, fountain, lanterns, benches, quest board; spawn at (0, +74); Bram forge (−74, +74), Marina shop (+74, +74), Prof. Reed museum (0, +140) |
| Harbor | (0, −40) | Captain Morgan harbor office (−44, −4), Finn stall (+44, −8), docks, main diving pier Z −70 … −190 |
| Forest | (−138, +70) | dense round-tree forest, Silas cabin (−182, +40), trails |
| Lake & hill | (−150, +150) | west hill with waterfall into a lake; river flows east to the sea, crossed by wooden bridges |
| Farm | (−55, +254) | fenced crop field, barn (−116, +252), windmill (−8, +290) |
| Orchard | (+160, +126) | orchard rows next to the storage barn (+92, +130) |
| Lookout | (+62, +318) | lighthouse on the south headland |

Dirt and cobble paths link every district (boulevard, harbor front, west/east streets, farm road, forest/lake
trails, lookout trail), with lanterns, flowers and signposts. The sea around the hub stays much larger than the
island (seabed region X −640 … 640).

### Play boundary and open ocean (0.4)

- **Play boundary** (Roblox X −700 … 700, Z −2060 … +860): invisible walls `World_PlayBoundary_InvisibleWalls`
  from Y −270 to +80. In Studio set `Transparency = 1`, `CanCollide = true`, `Anchored = true`.
- **Open ocean** continues **2048 studs** beyond the boundary on every side (X −2752 … 2752, Z −4112 … +2912):
  shallow sand floor (≈ −38) under water, so a player standing at the boundary never sees the end of the world
  (Roblox default `StreamingTargetRadius` is 1024 studs). Included in the heightmap and, as a mesh alternative, in
  `Seabed_OuterOcean_Tiles`. Render: `docs/renders/world_ocean_extent.png` (red line = play boundary).
- Optional in Studio: `Lighting → Atmosphere` (Density ≈ 0.3, Haze ≈ 1) softens the far horizon further.

Zone gates are marked by surface buoy lines at Z = −705 and −1325 (visual only; access is enforced by server
code in a later milestone). Depth labels are fictional game scale.

## Importing into Roblox Studio (owner, local) — NOT VERIFIED

1. **Scale check first.** Import `assets/exports/world/REF_R6_Mannequin_5studs.fbx` with the 3D Importer
   (Home → Import 3D). Compare with a default R6 character: it should be ≈5.2 studs tall (legs 2 + torso 2 +
   head 1.2). If not, change the importer's scale/unit setting until it matches, then use the same setting for all
   files. Record the setting in `docs/DECISIONS.md`.
2. Import the prop groups (`MainIsland_Hub_Props`, `Zone1_Props`, `Zone2_Props`, `Zone3_Props`,
   `Zone3_DreadjawArena`, `MainIsland_Terrain`, `World_PlayBoundary_InvisibleWalls`). Keep "Anchored" on. World position is baked in the file, so
   objects land in place relative to origin.
3. **Seabed:** recommended path is Roblox **Terrain** (gives native water/swimming and cheap collision): Terrain
   Editor → Import → heightmap `seabed_heightmap_16bit.png`, region from `seabed_heightmap.json`
   (min `[-2752,-260,-4112]`, max `[2752,40,2912]` → Position `(0, -110, -600)`, Size `(5504, 300, 7024)`),
   material Sand; then Terrain Editor → Replace **Air → Water** over the same region up to Y 0 (only empty space
   becomes water). If the importer refuses the image size (1376 × 1756 px), the heightmap can be split into tiles. The `Seabed_Zone*_Tiles` meshes are an alternative/visual reference only.
4. Collision: rocks/wrecks/buildings → default; seagrass/kelp/coral clusters → set `CanCollide = false` for swim
   comfort (playtest).
5. Do not publish. Save the place locally.

## Budgets (internal targets, Bible §15)

Every exported mesh ≤ 10 000 triangles (largest ≈ 8 000). Scatter props are merged into chunks to keep the
asset count low. Total ≈ 516 000 triangles (266 objects, largest mesh ≈ 8.1k) for the whole world including seabed tiles.
The hub village (modular buildings, trees, fences, crops) is the bulk of the increase since 0.2; stream/LOD settings in Studio should be checked in playtest.

## Known limitations

- Mixed quality: hub buildings are CC0 modular kit pieces; coral, kelp, arches, pillars, altars, ribcage and stations are original procedural
  blockout; palms, shore/reef rocks, sea plants, boats, wrecks, cargo debris and statue ruins are CC0 kit models.
- No interiors. Kenney models use a shared `colormap.png` texture (embedded in FBX/GLB).
- No mobs, no Dreadjaw model, no NPC rigs (those are separate assets; NPC positions are in `world_layout.json`).
- Importer scale, vertex/material colour import, and collision fidelity are NOT verified in Studio.
- M1 gameplay still uses the small runtime blockout in `src/server/World.luau`; the Blender world is not wired into
  game code yet (needs owner approval of layout and a later milestone).
