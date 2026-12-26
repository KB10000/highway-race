#!/bin/bash
# ./go.sh "jobs.." : rebuild jobs side by side, then assemble. '=x' only refits sheet x
for j in $1; do ./bl.sh build.py $j > cache/b_$j.log 2>&1 & done; wait; for j in $1; do cut -c1-300 cache/b_$j.log; done | grep -vE "Deprec|use_nodes"; ./bl.sh asm.py $2 2>&1 | grep -vE "Deprec|use_nodes"
