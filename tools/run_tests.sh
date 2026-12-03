#!/usr/bin/env bash
# Runs the headless test suite. Requires `lune` (https://lune-org.github.io/docs) on PATH.
# Usage: tools/run_tests.sh            (fast, ~1 s)
#        tools/run_tests.sh --full     (includes real-time 30 s / 60 s claim/despawn test, ~61 s)
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "${1:-}" == "--full" ]]; then export SALVAGE_REALTIME_FULL=1; fi
lune run tests/run.luau
