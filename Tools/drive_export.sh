#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p docs/drift
godot --headless --path drift --import
godot --headless --path drift --script ../Tools/drive_test.gd
godot --headless --path drift --export-release Web ../docs/drift/index.html
