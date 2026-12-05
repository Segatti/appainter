#!/usr/bin/env bash
set -euo pipefail

appainter_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
output="${1:-$appainter_dir/build/embedded}"
mkdir -p -- "$output"
output="$(cd -- "$output" && pwd)"
base_href="${APPAINTER_BASE_HREF:-/}"
allowed_origins="${APPAINTER_ALLOWED_PARENT_ORIGINS:-}"

flutter="$appainter_dir/tool/flutter.sh"
bash "$flutter" pub get --enforce-lockfile
bash "$flutter" pub run build_runner build
bash "$flutter" build web --release --no-pub --no-tree-shake-icons \
  --no-wasm-dry-run --no-web-resources-cdn --pwa-strategy=none \
  "--base-href=$base_href" --dart-define=APPAINTER_EMBEDDED=true \
  "--dart-define=APPAINTER_ALLOWED_PARENT_ORIGINS=$allowed_origins" \
  --target=lib/embedded.dart "--output=$output"
