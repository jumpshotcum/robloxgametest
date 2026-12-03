# THE SALVAGE — persistent project rules

- **Source of truth:** `docs/THE_SALVAGE_FINAL_BIBLE.md` (never edit silently; propose changes in `docs/DECISIONS.md`).
  Workflow contract: `docs/MASTER_PROMPT_CLAUDE_CODE.md`. Owner = Game Director; respond to the owner in Indonesian.
- **Stage:** M0 + M1 (Prototype v0.1) authorized only. Stop at the M1 review gate. No M2+ scope, no publishing,
  no developer products, no live DataStore, no paid actions.
- **LOCKED:** R6 only; 10 players/server; 3 zones at launch, boss only in Zone 3 (Dreadjaw, 30 min after defeat);
  classic round-coil detector + spade shovel; progressive private reveal on shared server nodes; no PvP,
  trading, rebirth, auto-farm, paid luck/damage/CR. Original assets only.
- **Architecture:** gameplay rules in `src/server/Core/` (pure Luau, no Roblox APIs, `--!strict`, injected
  clock/RNG). Roblox glue in `src/server/Main.server.luau`, `src/server/World.luau`, `src/client/`.
  Server is authoritative; client sends intents. Every remote validates type/finite/rate/range/ownership.
  Hidden node data never leaves server memory. All balance numbers live in `Core/ServerConfig.luau`.
- **Sync:** Rojo is the single writer for everything under `src/` (see `default.project.json`). Do not edit
  those scripts in Studio or via Studio MCP; scene-only edits are allowed in Studio for non-synced instances.
- **Tests:** `lune run tests/run.luau` from repo root (or `tools/run_tests.sh`). Full real-time 30 s/60 s test:
  `SALVAGE_REALTIME_FULL=1 lune run tests/run.luau`. Record results honestly in `docs/TEST_REPORT.md`.
- **Persistence:** M1 uses `Core/ProfileStore.luau` in-memory adapter (test only, not release-grade).
- Record decisions in `docs/DECISIONS.md`, changes in `docs/CHANGELOG.md`. Never claim unrun tests.
