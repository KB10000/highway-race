#!/bin/bash
# ./mk.sh [asm options] : build, short report; fails loudly
./bl.sh asm.py "$@" > cache/asm.log 2>&1; if grep -qE "Error" cache/asm.log; then echo BUILD FAILED; grep -vE "Deprec|use_nodes" cache/asm.log | tail -${T:-9}; exit 1; fi; grep -E "^weld|TOTAL|seams after|smoothn|repaired|\|" cache/asm.log; exit 0
