#!/bin/bash
# usage: envbatch2.sh <id> [budget] [smallpx]   (Stage YX.1 conversion, own work dir; extra env vars go to glb_prep.py)
ID=$1; BUDGET=${2:-150000}; SMALLPX=${3:-512}
W=/home/claude/work; G=/tmp/claude-0/s/009921343445/scratchpad/tools/godot_x11
cd $W
L=$W/envout8/$ID.log
echo "start $(date +%T)" > $L
mkdir -p envproj2/$ID
rm -f envproj2/.import/$ID.glb-* envproj2/.import/$ID.glb.* 2>/dev/null   # a stale cached import would end the wait below before the new glb is imported
python3 /home/claude/oldui-go-v0.10/tools/glb_prep.py /mnt/user-data/uploads/$ID.glb envproj2/$ID/$ID.glb $BUDGET 8 1024 $SMALLPX >> $L 2>&1
echo "prep done $(date +%T)" >> $L
[ -f envproj2/$ID/$ID.glb ] || { echo "PREP FAILED (no glb written)" >> $L; exit 1; }
cd envproj2
xvfb-run -a $G --path . --editor >> $L 2>&1 &
EP=$!
T0=$(date +%s); LAST=-1; STABLE=0
while [ $(( $(date +%s) - T0 )) -lt 1800 ]; do
  F=$(ls .import/$ID.glb-*.scn 2>/dev/null | head -1)
  if [ -n "$F" ]; then
    SZ=$(stat -c %s "$F"); if [ "$SZ" = "$LAST" ]; then STABLE=$((STABLE+1)); else STABLE=0; fi; LAST=$SZ
    [ $STABLE -ge 4 ] && break
  fi
  sleep 5
done
pkill -f "godot_x11 --path . --editor"; sleep 2; pkill -9 -f "godot_x11 --path . --editor"
echo "import done $(date +%T) size $LAST" >> $L
timeout 900 xvfb-run -a $G --path . -s /home/claude/oldui-go-v0.10/tools/optimize_environment.gd -- res://$ID/$ID.glb $ID 1024 ${FAR:-5000} >> $L 2>&1
echo "optimize done $(date +%T)" >> $L
ls -la ~/.local/share/godot/app_userdata/envproj2/environments/ >> $L 2>&1
