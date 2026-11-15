#!/usr/bin/env bash
# Download ElevenLabs takes listed in audio-raw/elevenlabs/v2/ledger.txt.
# sigs.txt holds "<generation_id> <signature> [expires]" lines (signatures come from creative_get_generations).
# A take is fetched to <FAMILY>/<layer>.mp3 whenever its generation id has a signature and the
# file is missing or came from another generation (redo takes replace the original).
set -u
cd "$(dirname "$0")/../../audio-raw/elevenlabs/v2" || exit 1
BASE="https://elevenlabsusercontent.com/database/workspace/fb529630de1e4c749f9bda78c3942924/content_generation"
QS_KEY="KeyName=assets-cdn-key-1&Signature="
touch sigs.txt fetched.txt
grep -v '^#' ledger.txt | while read -r fam layer path; do
  [ -z "$path" ] && continue
  gen="${path#*/}"
  line=$(awk -v g="$gen" '$1==g {print $2" "($3==""?1794736800:$3)}' sigs.txt | tail -1); sig=${line% *}; exp=${line#* }
  [ -z "$sig" ] && continue
  out="$fam/$layer.mp3"
  if [ -f "$out" ] && grep -q "^$out $gen$" fetched.txt; then continue; fi
  mkdir -p "$fam"
  if curl -sSf -o "$out.tmp" "$BASE/$path/content.mp3?Expires=$exp&$QS_KEY$sig"; then
    mv "$out.tmp" "$out"
    sed -i "\#^$out #d" fetched.txt
    echo "$out $gen" >> fetched.txt
    echo "got $out"
  else
    rm -f "$out.tmp"; echo "FAIL $out ($path)"
  fi
done
