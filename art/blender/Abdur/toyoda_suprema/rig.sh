#!/bin/bash
# rig.sh : build, split; then the open pictures "open" sheet
T=16 ./mk.sh | grep -E "FAIL|Err|line|TOTAL"; [ ${PIPESTATUS[0]} = 0 ] && ./bl.sh rigsplit.py open "$@" > cache/rig.log 2>&1; grep -E "Error|line |total|MIR|lost" cache/rig.log; grep PART cache/rig.log | awk '{printf "%s %s | ",$2,$3}'; echo
./bl.sh fixup.py suprema_rig.blend suprema_rig.blend S | grep -E "Error|chip"
