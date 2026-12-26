#!/bin/bash
# after rigsplit.py: black seam strips out of the cabin, dark strip behind the door gap
./bl.sh linercut.py m44_rig.blend cache/lc.blend </dev/null | grep -E "LC|Error|line " ; cp cache/lc.blend m44_rig.blend      # no door-edge strip on this car: the jamb closes the gap and the strip hit it
./bl.sh tagmap.py >/dev/null 2>&1; cp m44_rig.blend cache/before_clear.blend; ./bl.sh clearance.py cache/before_clear.blend m44_rig.blend </dev/null | grep -E "touching 0|Error"
