#!/bin/bash
# swp.sh : build, split, all sweeps side by side (short report)
[ "$1" = nobuild ] || ./mk.sh | tail -1; ./bl.sh rigsplit.py open $R | grep -E "Error|line |PART total|lost"
for p in Door_L Door_R Hatch SteeringWheel; do ./bl.sh opensweep.py $p | grep -E "SW|Error" | cut -c1-420 > cache/sw_$p.log & done; wait; for p in Door_L Hatch SteeringWheel; do head -${N:-10} cache/sw_$p.log; done; echo "R side lines $(wc -l < cache/sw_Door_R.log)"
