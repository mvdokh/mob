#!/bin/bash
# Builds the Mac, Windows and Linux downloads into build/. Needs Godot's export templates.
set -e
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
rm -rf build .godot/exported  # Godot keeps converted scenes, even when a scene inside them changed.
mkdir -p build/windows build/linux
touch build/.gdignore
"$GODOT" --headless --path . --import >/dev/null 2>&1
"$GODOT" --headless --path . -s tools/licenses.gd -- "$PWD/build/licenses.txt" >/dev/null
"$GODOT" --headless --path . --export-release Mac build/Mob-mac.zip
"$GODOT" --headless --path . --export-release Windows build/windows/Mob.exe
"$GODOT" --headless --path . --export-release Linux build/linux/Mob.x86_64
chmod +x build/linux/Mob.x86_64
cp build/licenses.txt build/windows/
cp build/licenses.txt build/linux/
(cd build && zip -q Mob-mac.zip licenses.txt)
(cd build/windows && zip -q ../Mob-windows.zip Mob.exe licenses.txt)
(cd build/linux && zip -q ../Mob-linux.zip Mob.x86_64 licenses.txt)
(cd build && shasum -a 256 Mob-*.zip | tee checksums.txt)
