#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p docs
godot --headless --path game --import
godot --headless --path game --script ../Tools/sim_test.gd
godot --headless --path game --export-release Web ../docs/index.html
cp game/art/reef.webp docs/
touch docs/.nojekyll
