#!/usr/bin/env bash
# One-time: local venv with the pure-Python TDS driver (no ODBC/sqlcmd needed).
set -euo pipefail
cd "$(dirname "$0")/.."

python3 -m venv .venv
# shellcheck disable=SC1091
source .venv/bin/activate
pip install --quiet --upgrade pip
# pyOpenSSL is what pytds uses to satisfy Synapse's mandatory TLS.
pip install --quiet "python-tds>=1.15" certifi pyOpenSSL
echo "pytds installed."
