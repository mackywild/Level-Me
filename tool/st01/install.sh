#!/usr/bin/env bash
# Called from the repository root after flutter create.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if [[ -z "${GODOT:-}" ]]; then
  asset=Godot_v4.5.1-stable_linux.x86_64.zip
  curl -fsSL --retry 3 "https://github.com/godotengine/godot-builds/releases/download/4.5.1-stable/$asset" -o "$tmp/$asset"
  echo "5bccbed65a94b82c7c319fdb15719ee8113a6e503976cc54e16f1c61fe95f3d74e5e40b8449b5bb89ff7f424574c20af01a4f5ef08b389e4dc338b245185b0b9  $tmp/$asset" | sha512sum -c -
  unzip -q "$tmp/$asset" -d "$tmp"
  GODOT="$tmp/${asset%.zip}"
fi
[[ $("$GODOT" --version) == 4.5.1.stable.* ]]
mkdir "$tmp/game"
cp prototypes/level-me-3d/{*.gd,*.tscn,*.glb,*.glb.import,*.gd.uid,project.godot,export_presets.cfg} "$tmp/game/"
"$GODOT" --headless --path "$tmp/game" --editor --import --quit 2>&1 | tee "$tmp/import.log"
"$GODOT" --headless --path "$tmp/game" --export-pack ST01 "$tmp/st01.pck" 2>&1 | tee "$tmp/export.log"
if grep -E 'SCRIPT ERROR|^ERROR:' "$tmp"/*.log; then exit 1; fi
test -s "$tmp/st01.pck"
main=android/app/src/main
mkdir -p "$main/assets" "$main/kotlin/com/mackywild/level_me"
cp "$tmp/st01.pck" "$main/assets/"
cp tool/st01/*.kt "$main/kotlin/com/mackywild/level_me/"
cp tool/st01/godot.pro android/app/
python3 tool/st01/configure.py
