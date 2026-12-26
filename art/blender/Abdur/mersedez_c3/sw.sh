#!/bin/bash
./bl.sh rigsplit.py open 2>&1 | grep -E "PART total|Error|normals lost"
for g in Door_L Hatch SteeringWheel; do ./bl.sh opensweep.py $g | grep SW > cache/sw_$g.log & done; wait
for g in Door_L Hatch SteeringWheel; do cut -c1-${1:-330} cache/sw_$g.log; done
