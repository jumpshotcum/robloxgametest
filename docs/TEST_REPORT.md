# TEST REPORT — M1 Prototype v0.1

Date: 2026-12-03. Environment: remote Linux cloud container (NOT owner PC). Runtime: Lune 0.11.2 (Luau).
Logs: `tests/logs/test_run_fast.log`, `tests/logs/test_run_realtime_full.log` (raw output, unedited).

## Summary

| Layer | Result |
|---|---|
| Headless unit + integration (fake clock, seeded RNG) | **PASS** 68/68 (`lune run tests/run.luau`, ~1 s) |
| Real-time timing, scaled (0.3 s / 0.6 s, real `os.clock` + real waits) | **PASS** (released 0.303 s, despawned 0.607 s) |
| Real-time timing, FULL Bible values (30 s / 60 s) | **PASS** (see log: released ≈30.04 s, despawned ≈60.08 s) |
| Luau compile (syntax) of every `.luau` incl. Roblox glue | **PASS** (included in the 68) |
| selene lint, `src/server/Core` (std luau) | **PASS** 0 errors / 0 warnings (after fixing 3 unused-variable warnings) |
| selene lint, Roblox glue (std roblox) | **NOT RUN** — Roblox API dump download blocked by sandbox network |
| Luau type check (`--!strict`) | **NOT RUN** — no luau-analyze/luau-lsp available; Studio Script Analysis will show it |
| Rojo build of place file | **PASS** `places/TheSalvage_M1.rbxlx` (Rojo 7.7.1) |
| Studio Play (server + 1 client) | **NOT RUN** — no Studio in this environment |
| Studio 2-client test, mobile emulation, screenshots | **NOT RUN** |
| Real device test | **NOT RUN** |

**Headless tests do not replace the Studio integration playtest** (Bible §16 M1 #6).

## Statistical check (seed 2026, 200 000 Zone 1 loot draws, tolerance ±5σ binomial)

| Outcome | Observed | Expected |
|---|---:|---:|
| common | 110 118 | 110 000 |
| uncommon | 60 229 | 60 000 |
| rare | 25 702 | 26 000 |
| epic | 3 951 | 4 000 |
| legendary | 0 | 0 |
| qty 1 / 2 / 3 / 4 | 60 049 / 59 843 / 50 087 / 30 021 | 60 000 / 60 000 / 50 000 / 30 000 |
| scrap_iron / copper | 54 989 / 55 129 | 55 000 / 55 000 |

Urchin drops (seed 99, 20 000 kills): mean within ±0.03 of analytic 1.97; min 1, max ≤ 5. Not a release-grade
1M simulation (that is M6).

## M1 acceptance scenarios (Bible §16) — status

| # | Scenario | Headless (Core) | Studio |
|---|---|---|---|
| 1 | R6 spawn, land/swim transition, ascend/descend, controls after death; cap 10 | Core: config validator enforces 10 + R6; respawn restores vitals and actions | NOT RUN (code: R6 StarterCharacter, MaxPlayers warning) |
| 2 | 5 hidden IDs server-only; detector intensity + grant; other client cannot see type/marker | PASS (intensity monotonic, marker ≤3 studs, no item/rarity/node ID in detect result; owned node invisible to B; public config sanitized) | NOT RUN |
| 3 | Reject too far / wrong zone / wrong tool / cooldown spam / forged token; reveal grows; exactly-once completion | PASS (incl. bad payload, dead, equip swap, LOS, token expiry; simultaneous final hits → 1 reward) | NOT RUN |
| 4 | Contention; 30 s reclaim; 60 s despawn → different valid point; disconnect/death; fake clock AND real time | PASS fake clock; PASS real time (scaled and full 30/60 s) | NOT RUN |
| 5 | Server inventory/CR; sale; full-bag pending; no duplicate on repeat; urchin contact; knife; O2 refill/death | PASS (idempotent request ID, NaN/∞/negative qty rejected, rate limit 2/s, pending blocks next final hit, contact cooldown, O2 drain/refill/death) | NOT RUN |
| 6 | PC + mobile emulation, 2-player Studio session, console log/screenshot | — | NOT RUN |

## Failures found and fixed during this run

1. `dig validation` test used `{ zoneId = nil }` which does not override a field in Luau → test bug, changed to `"zone_2"`.
2. `contention`: B's pre-claim token was rejected as `STALE_TOKEN` (revision guard) instead of being revoked.
   Not exploitable, but Digging now explicitly revokes other players' tokens on claim → `BAD_TOKEN`. Rerun: PASS.
3. selene: 3 unused-variable warnings in Core → fixed. Rerun: 0 warnings.

## How to reproduce

```bash
tools/run_tests.sh
```

```bash
tools/run_tests.sh --full
```
