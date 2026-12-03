#!/usr/bin/env bash
# Rebuilds the reproducible place snapshot from source. Requires `rojo` 7.x on PATH.
set -euo pipefail
cd "$(dirname "$0")/.."
rojo build default.project.json -o places/TheSalvage_M1.rbxlx
