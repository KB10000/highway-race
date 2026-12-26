#!/bin/bash
# ./go1.sh out cols "tile".. : build, then the sheet (only if the build is fine)
T=${T:-12} ./mk.sh | grep -E "FAIL|Err|line|TOTAL"; [ ${PIPESTATUS[0]} = 0 ] && ./bl.sh zoom.py suprema_test.blend "$@" | grep Error
