#!/bin/bash
# build the car; exits with an error (and says so) when the build failed
./bl.sh asm.py > cache/asm.log 2>&1; if grep -qE "Error" cache/asm.log; then echo BUILD FAILED; grep -E "Error|line [0-9]" cache/asm.log; exit 1; fi; grep TOTAL cache/asm.log
