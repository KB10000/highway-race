#!/bin/bash
# after rigsplit.py: black seam strips out of the cabin, dark strip behind the door gap
./bl.sh linercut.py c63_rig.blend cache/lc.blend </dev/null | grep -E "LC|Error|line " ; ./bl.sh gapstrip.py cache/lc.blend c63_rig.blend .010 </dev/null | grep -E "Error|line "
./bl.sh fixup.py c63_rig.blend c63_rig.blend C </dev/null | grep -E "Error"
