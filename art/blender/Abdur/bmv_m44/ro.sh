#!/bin/bash
# ro.sh out views.. : reference | old | new side by side, same cameras (4 processes at a time)
O=$1; shift; L=""; i=0
for x in "$@"; do for p in ref:reference/ref_whole.blend old:old/k63_r2.blend ${NEW:+new:$NEW}; do n=${p%%:*}; ./bl.sh views.py ${p#*:} compare/$n $x w=900 hide=Icos >cache/v_$n.log 2>&1 & i=$((i+1)); L="$L compare/${n}_$x.jpg"; [ $((i%5)) = 0 ] && wait; done; done; wait
./bl.sh sheet.py compare/$O.jpg ${C:-4} ${PW:-640} $L; rm -f $L
