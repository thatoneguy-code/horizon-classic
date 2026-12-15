#!/bin/bash
# Stage YX.1 FINAL conversion: meshoptimizer, UV seams locked (weight 8), prune on, 1 cm error limit (raised to 2.5 cm only
# where that is needed to fit the cap). Cap 240k, or none for the five that cannot get near it without tearing textures.
W=$HOME/work
cd $W
O=~/.local/share/godot/app_userdata/envproj2/environments
export UV_WEIGHT=8 ERR_ABS=0.01
conv() { id=$1; shift; rm -f $O/$id.scn; rm -rf $W/envproj2/$id; env "$@" $W/tools/envbatch2.sh $id ${B:-150000} ${SP:-512}; cp -f $O/$id.scn $W/envout6/$id.scn 2>/dev/null; cp -f $W/envout2/$id.log $W/envout6/$id.log; echo "$id finished $(date +%T) $(grep -E '^triangles in|error limit used|^triangles out' $W/envout2/$id.log | tr '\n' ' ')" >> $W/envout6/queue.log; }
for id in quest-dome space-station winter-lodge cascadia crystal-atrium mogu-hall; do conv $id TRI_CAP=240000; done
conv futurescape TRI_CAP=260000
conv cyber-city TRI_CAP=999999999
conv polar-village TRI_CAP=999999999
SP=256 conv storybook TRI_CAP=999999999 SMALLKEEP=0.1 SPAWN_R=6 SPAWN_Y0=-0.15 SPAWN_Y1=0.12
B=185000 SP=256 conv oceanarium TRI_CAP=999999999 DROP_MAT=VAT SMALLKEEP=0.3 SPAWN_R=6 SPAWN_Y0=-0.15 SPAWN_Y1=0.12
conv blue-hill-gold-mine TRI_CAP=999999999
echo ALLDONE >> $W/envout6/queue.log
