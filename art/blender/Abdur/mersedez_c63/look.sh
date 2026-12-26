#!/bin/bash
# ./look.sh blend prefix cols width clay|col views... : one picture per view (side by side processes), then a sheet
B=$1; P=$2; C=$3; W=$4; M=$5; shift 5; L=""; for v in "$@"; do ./bl.sh views.py $B compare/$P $v $M w=$W & L="$L compare/${P}_$v.jpg"; done; wait; ./bl.sh sheet.py compare/${P}_sheet.jpg $C $W $L; rm -f $L
