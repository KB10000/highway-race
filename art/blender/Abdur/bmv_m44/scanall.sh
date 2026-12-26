#!/bin/bash
# all charts, longest first, five at a time
printf "%s\n" ${1:-side over top nose front rear trunk fr0 re0} | xargs -P5 -I{} sh -c './bl.sh scan.py {} 2>&1 | tail -3'
