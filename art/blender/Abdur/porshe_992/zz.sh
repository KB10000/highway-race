#!/bin/bash
# zz.sh out cols views... : build, then close-ups (needs a clean build)
o=$1; c=$2; shift 2
T=9 ./mk.sh > cache/mk.txt; cut -c1-300 cache/mk.txt; if grep -q "BUILD FAILED" cache/mk.txt; then exit 1; fi
HIDE=$H ./bl.sh zoom.py p992_test.blend $o $c "$@" | grep Error; exit 0
