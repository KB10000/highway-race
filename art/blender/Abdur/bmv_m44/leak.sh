#!/bin/bash
# leak.sh blend : three parallel thirds of leak.py
for h in 0 1 2; do ./bl.sh leak.py "$1" $h | grep -E "LEAK|rays" & done; wait
