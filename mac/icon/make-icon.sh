#!/bin/zsh
# Draws AppIcon.icns again. Only needed after changing icon.swift.
set -eu
cd "${0:A:h}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/AppIcon.iconset"
swiftc -o "$work/icon" icon.swift
"$work/icon" "$work/AppIcon.iconset"
iconutil -c icns "$work/AppIcon.iconset" -o AppIcon.icns
echo "Drew $PWD/AppIcon.icns"
