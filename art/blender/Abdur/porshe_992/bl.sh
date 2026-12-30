#!/bin/bash
# ./bl.sh script.py args...   (work folder is always the first arg passed on)
D="$(cd "$(dirname "$0")" && pwd -W)"; s=$1; shift
"~/tools/blender-5.3.1-windows-x64/blender.exe" -b --factory-startup --python-exit-code 1 --python "$D/$s" -- "$D" "$@" 2>&1 | grep -vE "^(Blender 5|Read|Info: Saved|Saved:|Time:|$|Fra:)|quit|blend  .*Read|render .*Saved"
