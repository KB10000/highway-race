#!/bin/bash
# after rigsplit.py: black seam strips out of the cabin, dark strip behind the door gap
./bl.sh linercut.py c3_rig.blend cache/lc.blend </dev/null | grep -E "LC|Error|line " ; ./bl.sh gapstrip.py cache/lc.blend c3_rig.blend .010 </dev/null | grep -E "Error|line "
./bl.sh tagmap.py >/dev/null 2>&1; cp c3_rig.blend cache/before_clear.blend; ./bl.sh clearance.py cache/before_clear.blend c3_rig.blend </dev/null | grep -E "touching 0|Error"
