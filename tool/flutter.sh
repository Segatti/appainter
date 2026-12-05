#!/usr/bin/env bash
set -euo pipefail

appainter_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$appainter_dir"

if [[ -n "${APPAINTER_FLUTTER:-}" ]]; then
  exec "$APPAINTER_FLUTTER" "$@"
fi
exec fvm spawn 3.38.10 "$@"
