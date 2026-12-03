# SETUP — M0 environment record and how to run M1

## M0 environment table (recorded 2026-12-03)

| Item | Result | Evidence / note |
|---|---|---|
| Where Claude ran | **REMOTE cloud container** (Linux, Ubuntu 24.04.5, x86_64). **Not** the owner's PC. | `uname -a`, `/etc/os-release`; working dir `/home/user/robloxgametest` |
| Owner PC / active Studio / Blender | **NOT ACCESSIBLE** from this session | no attached machine; Studio does not run on Linux |
| Repository | `github.com/jumpshotcum/robloxgametest`, cloned fresh; contained only `README.md` (1 commit "Initial commit") | `git log` |
| git | 2.43.0 | `git --version` |
| Claude Code | running (this session, cloud) | — |
| Roblox Studio | **NOT AVAILABLE** (no Windows/macOS here) | — |
| Roblox Studio MCP | **NOT CONNECTED / NOT RUN** — requires local Studio | official doc: https://create.roblox.com/docs/studio/mcp |
| Blender | **NOT AVAILABLE**; not needed for M1 (primitives) | — |
| Lune (Luau runtime for tests) | 0.11.2, built from crates.io into a session scratch folder (not committed, not installed on owner machine) | `lune --version` |
| Rojo | 7.7.1, built from crates.io into session scratch folder | `rojo --version` |
| Sync strategy | **Rojo is the single writer for `src/**`** (`default.project.json`). Studio owns only non-synced scene instances (none required in M1: world is built by code at runtime). Studio MCP must NOT edit Rojo-synced scripts. | see DECISIONS D-002 |
| Studio target place | none touched. Deliverable is `places/TheSalvage_M1.rbxlx` built by Rojo from source | — |
| Test mode | headless Lune unit + integration tests (fake clock and real clock); Studio playtest **NOT RUN** | `docs/TEST_REPORT.md` |
| Git checkpoint | branch `m1-prototype` (see CHANGELOG for commit) | — |

Network note: the cloud sandbox blocks the GitHub API for third-party repos, so Lune/Rojo/selene were built from crates.io
source (package registries are allowed). Nothing was installed on the owner's machine.

## How to run M1 on your PC (minimal path, no extra tools)

1. Pull branch `m1-prototype` (or download the repo ZIP from GitHub for that branch).
2. Open `places/TheSalvage_M1.rbxlx` in Roblox Studio (File → Open from File). It contains all scripts;
   the map is generated at runtime when you press Play.
3. **Owner settings (cannot be set by script):** File → Game Settings (requires saving/publishing the place to a
   private experience first, do NOT make it public):
   - Avatar → Avatar Type = **R6** (the server also forces an R6 `StarterCharacter` and warns if a non-R6 rig spawns).
   - Places → this place → **Max Players = 10** (the server prints a warning in Output if `Players.MaxPlayers ~= 10`).
   If you only test locally without publishing, skip this; Studio local tests ignore server size.
4. Press **Play** (solo) or **Test → Clients and Servers → 2 Players → Start** for the two-client test.
5. Check Output: `[Salvage] StarterCharacter R6 rig installed`, `[Salvage] spawn points: N`, `[Salvage] M1 server ready`.

## Optional: live script sync with Rojo (recommended for development)

Install tools only with your approval. Suggested: [Rokit](https://github.com/rojo-rbx/rokit) or the Rojo docs:
https://rojo.space/docs/v7/getting-started/installation/ . Then:

```bash
rojo serve default.project.json
```

In Studio install the Rojo plugin, open an **empty/dedicated** place and click Connect. Rojo becomes the only writer
for the scripts. To rebuild the snapshot: `tools/build_place.sh`.

## Optional: Studio MCP (for Claude Code running LOCALLY on your PC)

Per https://create.roblox.com/docs/studio/mcp : Studio → Assistant → Settings → MCP Servers → Quick connect → Claude Code.
Run Claude Code locally in this repo folder, then ask it to do a read-only probe (place name + DataModel summary)
before any edit. A cloud session (like this one) cannot reach your Studio.

## Running tests

```bash
tools/run_tests.sh
```

```bash
tools/run_tests.sh --full
```

Requires `lune` on PATH (https://lune-org.github.io/docs/getting-started/1-installation).

## Controls (M1)

| Action | PC | Mobile |
|---|---|---|
| Move / swim | WASD + camera | thumbstick |
| Swim up | Space (hold) | jump button or UP |
| Swim down | Ctrl or C (hold) | DOWN |
| Equip tools | 1 Detector, 2 Shovel, 3 Diving Knife | tap tool icons |
| Use tool | hold Left Mouse | hold ACTION |
| Talk to Finn / sell | E near Finn | tap prompt |
| Inventory | B | BAG |
