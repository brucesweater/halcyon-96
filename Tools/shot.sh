#!/bin/zsh
# Saves a downscaled simulator screenshot to Tools/out/<name>.png
SIM=${SIM:-26F62EB3-2D46-4EF2-A826-E9E8F81E13F4}
cd "$(dirname "$0")"; mkdir -p out
xcrun simctl io "$SIM" screenshot "out/$1-full.png" >/dev/null 2>&1 && sips -Z ${2:-900} "out/$1-full.png" --out "out/$1.png" >/dev/null && rm "out/$1-full.png" && echo "out/$1.png"
