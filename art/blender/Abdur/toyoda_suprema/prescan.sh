#!/bin/bash
# prescan.sh : every check before an import, three at a time; short report in cache/prescan.txt
S(){ for p in "$@"; do echo "== $p"; ./bl.sh opensweep.py $p 2>&1 | grep SW; done; }
S Door_L Door_R > cache/sw1.log & S Hatch SteeringWheel > cache/sw2.log & ./fullscan_run.sh suprema_rig.blend > cache/fs.log 2>&1 & wait
./cab.sh suprema_rig.blend fin 3 640 drv pas bck roof con ft > cache/cb.log 2>&1 & (./bl.sh finalrig.py > cache/finalrig.log 2>&1; ~/.rokit/bin/lune run rigcheck.luau > cache/rc.log 2>&1; ./bl.sh fbxmax.py > cache/fm.log 2>&1; ./bl.sh zeron.py export/Suprema_RIG_split.fbx > cache/z.log 2>&1) & ./bl.sh pierce.py suprema_test.blend > cache/p.log 2>&1 & wait
./bl.sh nancheck.py suprema_rig.blend > cache/n.log 2>&1 & ./bl.sh insideout.py suprema_rig.blend > cache/io.log 2>&1 & wait
{ cat cache/sw1.log cache/sw2.log; grep NAN cache/n.log; grep "IO total" cache/io.log; grep "^FBX 86\|^FBX [0-9]* total" cache/fm.log | cut -c1-140; grep -c "bad normals 0 zero-area 0" cache/z.log; grep "ZN done" cache/z.log; echo "pierce lines $(wc -l < cache/p.log)"; awk '{gsub("mm","",$2); if($2+0>4.5)print}' cache/p.log | cut -c1-150; } > cache/prescan.txt; echo ready
