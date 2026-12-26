#!/bin/bash
# ./spots.sh prefix blendA blendB cameras.. : the same close-ups of two files, side by side
P=$1; A=$2; B=$3; shift 3; ./bl.sh spot.py $A compare/${P}a 700 "$@" >/dev/null 2>&1 & ./bl.sh spot.py $B compare/${P}b 700 "$@" >/dev/null 2>&1 & wait; L=""; for q in "$@"; do n=${q%%:*}; L="$L compare/${P}a_$n.jpg compare/${P}b_$n.jpg"; done; ./bl.sh sheet.py compare/${P}_sheet.jpg 2 700 $L; rm -f $L
