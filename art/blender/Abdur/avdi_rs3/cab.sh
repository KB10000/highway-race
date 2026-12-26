#!/bin/bash
# ./cab.sh blend prefix cols width views.. : cabin pictures, three processes at once, then a sheet
B=$1; P=$2; C=$3; W=$4; shift 4; a=("$@"); L=""; for v in "$@"; do L="$L compare/${P}_$v.jpg"; done
for k in 0 1 2; do s=""; for ((i=k;i<${#a[@]};i+=3)); do s="$s ${a[$i]}"; done; [ -n "$s" ] && ./bl.sh cabpic.py $B compare/$P $W $s >cache/cab_$k.log 2>&1 & done; wait; ./bl.sh sheet.py compare/${P}_sheet.jpg $C $W $L; rm -f $L
