#!/bin/bash
# ./fullscan_run.sh blend : the full rescan before an import (4 sheets in compare/scan_*.jpg)
for s in sideF sideR ends top; do ./bl.sh fullscan.py ${1:-suprema_test.blend} $s | grep -E "SCANNED|Error" & done; wait
