#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEV="$ROOT/.dev"
CHROME="$ROOT/src/quickshell/shell/chrome"

qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$CHROME/haze.frag.qsb" "$CHROME/haze.frag"
mkdir -p "$DEV/shaders"
rm -f "$DEV"/shaders/haze-*.qsb
out="$DEV/shaders/haze-$(date +%s%N).qsb"
cp "$CHROME/haze.frag.qsb" "$out"
echo "$out" > "$DEV/haze-current"
echo "haze shader reloaded"
