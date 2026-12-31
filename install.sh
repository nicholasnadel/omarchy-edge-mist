#!/bin/bash
# Restore a local checkout without touching the user's keybindings.
set -euo pipefail
cd "$(dirname "$0")"
id=io.github.nicholasnadel.edge-mist
destination="$HOME/.config/omarchy/plugins/$id"
if [[ ${1:-} != --check && ( -e $destination/.git || -L $destination ) ]]; then
    echo "This plugin is already managed elsewhere. Update its checkout instead." >&2
    exit 1
fi
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
stage="$tmp/$id"
mkdir "$stage"
cp -pr manifest.json ui-0.4.0 i18n mist.frag \
    bridge build listener.cpp test.cpp verify bindings.py natural.lua float-up.lua README.md LICENSE edge-mist "$stage/"
mkdir "$stage/carry"
cp -pr carry/{build,carry.cpp,Scroll.hpp,gesture.lua,session.py,test.lua,test_scroll.cpp,README.md,i18n} "$stage/carry/"
omarchy plugin validate "$stage"
if [[ ${1:-} == --check ]]; then exit 0; fi
mkdir -p "$HOME/.local/bin" "$destination"
cp -pr "$stage/." "$destination/"
install -m755 edge-mist "$HOME/.local/bin/edge-mist"
omarchy-shell shell rescanPlugins
omarchy plugin enable "$id" --section right
