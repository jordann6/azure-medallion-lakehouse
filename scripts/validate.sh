#!/usr/bin/env bash
# Thin wrapper so validation matches the other projects' entrypoint.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck disable=SC1091
source .venv/bin/activate
python3 scripts/validate.py
