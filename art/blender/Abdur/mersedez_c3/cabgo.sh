#!/bin/bash
# ./cabgo.sh prefix views.. : rebuild body+cabin only (13 s) and render cabin views
P=$1; shift; ./bl.sh asm.py nofront norear noside nowheels nounweave 2>&1 | grep -vE "Deprec|use_nodes" | grep -E "Error|line|TOTAL|touch" ; cp s5_test.blend cache/cab_test.blend; ./cab.sh cache/cab_test.blend $P 2 760 "$@"; cat cache/cab_?.log | grep -i error
