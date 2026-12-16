#!/bin/bash
# Rebuild the four sandbox falls. S = work folder holding the video measurements
# (v2/v4318_frames.csv, v2/v4322_frames.csv: frame,t,y,h,v from the video timing check),
# the steadying shifts (v4318/, v4322/), out/lut.txt and bin/speedtrail720.
# DT = the camera's time between frames, one value for both drops. Until the
# firmware gives it, it is fitted to both videos' fall times at once.
set -e
S=${S:?set S to the work folder}
SB=$(cd "$(dirname "$0")/.." && pwd)
T=$(dirname "$0")
VMAX=${VMAX:-10}
HID_A=18,27,31        # files holding extra frames, drop A (Test 4)
HID_B=82,86,88,88     # drop B (Test 2); 88 holds three
REL_A=10.5; LAND_A=32.5
REL_B=62.5; LAND_B=92.5
python3 -c "import json; d=json.load(open('$S/out/ramp.json')); d['vmax']=$VMAX; json.dump(d, open('$S/v2/ramp.json','w'))"
for v in 4318 4322; do
  tail -1 $S/v2/v${v}_frames.csv | python3 -c "import sys,json; c=sys.stdin.read().split(','); json.dump({'y_floor': float(c[2])}, open('$S/v2/v${v}_info.json','w'))"
done
# Video trails (the seed found in every frame of the slow-motion video)
REF_4318=676; REF_4322=630; BAND_4318="260 460"; BAND_4322="330 520"
for v in 4318 4322; do
  eval REF=\$REF_$v; eval BAND=\$BAND_$v
  UW=720 UH=1280 SHIFTMUL=1 REF=$REF VMAX=$VMAX BEADS=0 BG=0 EDGE=0 EDGEDIFF=12 G1=0.9 G2=0.7 \
    SPRITES=$S/v2/video$v-seed.png $S/bin/speedtrail720 ~/Downloads/IMG_$v.MOV $S/v$v/s_shifts.csv \
    $S/v2/v${v}_frames.csv $S/out/lut.txt $S/v2/video$v $BAND 40 6 | tail -1
done
# One shared time between frames, fitted to both videos' fall times
TA=$(tail -1 $S/v2/v4318_frames.csv | cut -d, -f2); TB=$(tail -1 $S/v2/v4322_frames.csv | cut -d, -f2)
NA=$(python3 -c "r=$REL_A;l=$LAND_A;h=[$HID_A];print((l-r)+sum(1 for x in h if r<x<l))")
NB=$(python3 -c "r=$REL_B;l=$LAND_B;h=[$HID_B];print((l-r)+sum(1 for x in h if r<x<l))")
DT=${DT:-$(python3 -c "print(round(($NA*$TA+$NB*$TB)/($NA**2+$NB**2),4))")}
echo "frames A $NA B $NB; video falls $TA s, $TB s; dt $DT s"
XA=$(python3 -c "import json;print(json.load(open('$S/v2/video4318.json'))['frames'][0][1])")
XB=$(python3 -c "import json;print(json.load(open('$S/v2/video4322.json'))['frames'][0][1])")
python3 $T/imagesfall.py $S/v2/v4318_frames.csv $XA $REL_A $LAND_A $HID_A $DT $S/v2/p4
python3 $T/imagesfall.py $S/v2/v4322_frames.csv $XB $REL_B $LAND_B $HID_B $DT $S/v2/p2
# The seed's turn, read from the photos (see photospin.py)
python3 $T/photospin.py $S/v2/p4_frames.csv $REL_A $HID_A $DT 12 32 -85 63 63 $S/v2/p4_spin.csv
python3 $T/photospin.py $S/v2/p2_frames.csv $REL_B $HID_B $DT 70 93 64 -110 -124 $S/v2/p2_spin.csv
for p in "4 4318 $XA" "2 4322 $XB"; do
  set -- $p
  X0=$(python3 -c "print(int(round($3))-100)"); X1=$(python3 -c "print(int(round($3))+100)")
  eval REF=\$REF_$2
  UW=720 UH=1280 SHIFTMUL=1 REF=$REF VMAX=$VMAX LINEONLY=1 SYNTH=$S/v2/p$1_spin.csv SEEDR=22 SQUASH=0.4 \
    BEADS=0 BG=0 EDGE=0 G1=0.9 G2=0.7 SPRITES=$S/v2/photos$1-seed.png $S/bin/speedtrail720 ~/Downloads/IMG_$2.MOV \
    $S/v$2/s_shifts.csv $S/v2/p$1_frames.csv $S/out/lut.txt $S/v2/photos$1 $X0 $X1 40 6 | tail -1
done
# Page data
python3 $T/sandboxdata.py $S/v2/v4318_frames.csv $S/v2/video4318.json $S/v2/ramp.json "IMG_4318 video" $SB/drops/video4318.js video4318 room4318 video4318 none $S/v2/v4318_info.json
python3 $T/sandboxdata.py $S/v2/v4322_frames.csv $S/v2/video4322.json $S/v2/ramp.json "IMG_4322 video" $SB/drops/video4322.js video4322 room4322 video4322 none $S/v2/v4322_info.json
python3 $T/sandboxdata.py $S/v2/p4_frames.csv $S/v2/photos4.json $S/v2/ramp.json "Test 4 photos" $SB/drops/photos4.js photos4 room4318 photos4 test4:10:33:$REL_A:$DT:$HID_A $S/v2/p4_info.json
python3 $T/sandboxdata.py $S/v2/p2_frames.csv $S/v2/photos2.json $S/v2/ramp.json "Test 2 photos" $SB/drops/photos2.js photos2 room4322 photos2 test2:62:93:$REL_B:$DT:$HID_B $S/v2/p2_info.json
for k in video4318 video4322 photos4 photos2; do
  cp $S/v2/$k.png $SB/drops/$k-trail.png; cp $S/v2/$k-seed.png $SB/drops/$k-seed.png
done
for v in 4318 4322; do
  cp $S/v2/v${v}_frames.csv $T/data/video$v/real_frames.csv
  python3 -c "
import json
R=[list(map(float,l.split(','))) for l in open('$S/v2/v${v}_frames.csv')]
json.dump({'release_frame':int(R[0][0]),'landing_frame':int(R[-1][0]),'fall_s':round(R[-1][1],3),'H_m':round(R[0][3],2),
  'max_speed':round(max(r[4] for r in R),2),'y_release':R[0][2],'y_floor':R[-1][2],
  'note':'From the video timing check: release by eye, 4x slow motion, scale from brick courses with a camera model.'},
  open('$T/data/video$v/real_info.json','w'),indent=1)"
done
for p in 4 2; do mkdir -p $T/data/photos$p; cp $S/v2/p${p}_frames.csv $T/data/photos$p/real_frames.csv; cp $S/v2/p${p}_info.json $T/data/photos$p/real_info.json; cp $S/v2/p${p}_spin.csv $T/data/photos$p/spin.csv; done
python3 $T/compare.py $SB
