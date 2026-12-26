#!/bin/bash
# full.sh : build, split, tidy
./mk.sh | tail -1; ./bl.sh unsliver.py 2>&1 | grep -E "UNSLIVER|Error"; ./bl.sh rigsplit.py open > cache/rs.log 2>&1; grep -E "Error|SPECK|PART total" cache/rs.log; ./postrig.sh | grep -v "touching 0"
