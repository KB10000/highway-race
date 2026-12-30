#!/bin/bash
# ./look.sh : build, then one sheet of close-ups (stops if the build fails)
./mk.sh | tail -1 || exit 1; grep "Error" cache/asm.log && exit 1
NC=3 ./bl.sh vs.py cmpB 700 460 "${F:-p992_test.blend}" "$@" | tail -2
