#!/bin/bash
# ./fit.sh "jobs.." : rebuild jobs side by side and print the summary
for j in $1; do ./bl.sh build.py $j > cache/b_$j.log 2>&1 & done; wait; for j in $1; do cut -c1-300 cache/b_$j.log; done | grep -vE "Deprec|use_nodes"
