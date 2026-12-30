#!/bin/bash
# ./vp.sh out W H "file" view.. : like vs.py, but views rendered side by side in 3 processes (NC=3), one sheet
D="$(cd "$(dirname "$0")" && pwd -W)"; cd "$(dirname "$0")"; o=$1 w=$2 h=$3 f=$4; shift 4; i=0; a=()
while [ $# -gt 0 ]; do NC=3 ./bl.sh vs.py "_${o}$i" $w $h "$f" "${@:1:3}" >/dev/null 2>&1 & a+=("compare/_${o}$i.jpg"); i=$((i+1)); shift $(( $#<3?$#:3 )); done; wait
./bl.sh stack.py "compare/$o.jpg" "${a[@]}"; rm -f "${a[@]}"
