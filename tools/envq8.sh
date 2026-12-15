#!/bin/bash
# reconversion with the far-geometry limit raised (the 5000 limit deleted sky domes and backdrops)
W=/home/claude/work
export UV_WEIGHT=8 ERR_ABS=0.01 FAR=60000
O=~/.local/share/godot/app_userdata/envproj2/environments
conv() { id=$1; shift; export LADDER_X; rm -f $O/$id.scn; rm -rf $W/envproj2/$id; env "$@" $W/tools/envbatch4.sh $id ${B:-150000} ${SP:-512}; cp -f $O/$id.scn $W/envout8/$id.scn 2>/dev/null; echo "$id finished $(date +%T) $(grep -E '^triangles in|^error limit|STATS' $W/envout8/$id.log | tr '\n' ' ')" >> $W/envout8/queue.log; }
for id in "$@"; do
  case $id in
    cascadia) conv cascadia TRI_CAP=240000;;
    oceanarium) LADDER_X=1,2.5,6,15,30 B=185000 SP=256 conv oceanarium TRI_CAP=260000 DROP_MAT=VAT SMALLKEEP=0.06 SPAWN_R=6 SPAWN_Y0=-0.15 SPAWN_Y1=0.12;;
    polar-village) conv polar-village TRI_CAP=999999999;;
    storybook) LADDER_X=1,2.5,6,15,30 SP=256 conv storybook TRI_CAP=260000 SMALLKEEP=0.1 SPAWN_R=6 SPAWN_Y0=-0.15 SPAWN_Y1=0.12;;
  esac
done
echo ALLDONE >> $W/envout8/queue.log
