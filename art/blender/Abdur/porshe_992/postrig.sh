#!/bin/bash
# after rigsplit.py: black seam strips out of the cabin, dark strip behind the door gap
./bl.sh linercut.py p992_rig.blend cache/lc.blend </dev/null | grep -E "LC|Error|line " ; cp cache/lc.blend p992_rig.blend      # no door-edge strip on this car: the jamb closes the gap and the strip hit it
./bl.sh tagmap.py >/dev/null 2>&1; cp p992_rig.blend cache/before_clear.blend; ./bl.sh clearance.py cache/before_clear.blend p992_rig.blend </dev/null | grep -E "touching 0|Error"
