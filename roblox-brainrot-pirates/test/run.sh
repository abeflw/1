#!/bin/sh
# Headless bug test: fake Roblox runtime + the real server script + gameplay checks.
# Needs the `luau` CLI (https://github.com/luau-lang/luau/releases) on PATH or in $LUAU.
set -e
cd "$(dirname "$0")"
out="${TMPDIR:-/tmp}/brainrot-pirates-test.luau"
{ cat mock.luau; echo "function GAME()"; cat ../BrainrotPirates.server.lua; echo "end"; cat game.test.luau; } > "$out"
"${LUAU:-luau}" "$out"
