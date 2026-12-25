#!/bin/zsh
# Compiles the Quest Maker rules on the Mac and solves the sample levels.
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -O -o build/questtest Halcyon96/Games/QuestModel.swift Tools/questtest/main.swift 2>&1 | grep -E "error|warning" | head -20
./build/questtest
