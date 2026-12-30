#!/bin/bash
# ./cyc.sh : build, split, clean, then sweeps + pierce side by side (short report)
T=6 ./mk.sh | tail -1; timeout 100 ./bl.sh rigsplit.py open | grep -E "total|Error|line |normals lost"; timeout 110 ./postrig.sh | grep -E "Error|touching" | head -5
for p in Door_L Hatch SteeringWheel; do timeout 100 ./bl.sh opensweep.py $p 2>&1 | grep -E "SW|Error" | cut -c1-220 > cache/sw_$p.log & done; timeout 100 ./bl.sh pierce.py p992_test.blend > cache/p.log 2>&1 & wait
for p in Door_L Hatch SteeringWheel; do head -${N:-8} cache/sw_$p.log; done; wc -l < cache/p.log; awk '{q=$2;gsub("mm","",q); if(q+0>'${M:-5.5}')print}' cache/p.log | cut -c1-175 | sed 's/triangle//' | head -${L:-30}
