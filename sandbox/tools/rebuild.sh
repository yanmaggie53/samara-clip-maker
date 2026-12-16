#!/bin/bash
# Rebuild the four sandbox falls. S = work folder holding the video measurements
# ($W/v4318_frames.csv, $W/v4322_frames.csv: frame,t,y,h,v from constd.py; W defaults to v3),
# the steadying shifts (v4318/, v4322/), out/lut.txt and bin/speedtrail720.
# The camera's time between frames is not in the photos (and is not even), so it comes
# from outside. TIMING=own (default): each drop's frames span its own video's fall time.
# TIMING=shared: one value for both drops, fitted to both videos' fall times (or DT=...).
set -e
S=${S:?set S to the work folder}
W=${W:-v3}
SB=$(cd "$(dirname "$0")/.." && pwd)
T=$(dirname "$0")
VMAX=${VMAX:-10}
HID_A=18,27,31        # files holding extra frames, drop A (Test 4)
HID_B=82,86,88,88     # drop B (Test 2); 88 holds three
# The extra frames are real exposures but come only a fraction of a photo interval after
# their file's first frame, so by default time is counted per photo file (HIDTIME=1 counts
# each extra frame as a full step instead).
HIDTIME=${HIDTIME:-0}
if [ "$HIDTIME" = 1 ]; then TH_A=$HID_A; TH_B=$HID_B; else TH_A=-; TH_B=-; fi
REL_A=10.5; LAND_A=32.5
# Test 2: photos 63-72 were taken while the seed was still being turned in the hand
# (IMG_4322 frames ~581-642), so the release is read between 72 and 73, not 62 and 63.
REL_B=72.5; LAND_B=92.5
python3 -c "import json; d=json.load(open('$S/out/ramp.json')); d['vmax']=$VMAX; json.dump(d, open('$S/$W/ramp.json','w'))"
for v in 4318 4322; do
  tail -1 $S/$W/v${v}_frames.csv | python3 -c "import sys,json; c=sys.stdin.read().split(','); json.dump({'y_floor': float(c[2])}, open('$S/$W/v${v}_info.json','w'))"
done
# Video trails (the seed found in every frame of the slow-motion video)
REF_4318=676; REF_4322=630; BAND_4318="260 460"; BAND_4322="330 520"
for v in 4318 4322; do
  eval REF=\$REF_$v; eval BAND=\$BAND_$v
  UW=720 UH=1280 SHIFTMUL=1 REF=$REF VMAX=$VMAX BEADS=0 BG=0 EDGE=0 EDGEDIFF=12 G1=0.9 G2=0.7 \
    SPRITES=$S/$W/video$v-seed.png $S/bin/speedtrail720 ~/Downloads/IMG_$v.MOV $S/v$v/s_shifts.csv \
    $S/$W/v${v}_frames.csv $S/out/lut.txt $S/$W/video$v $BAND 40 6 | tail -1
done
# Time between frames
TIMING=${TIMING:-own}
TA=$(tail -1 $S/$W/v4318_frames.csv | cut -d, -f2); TB=$(tail -1 $S/$W/v4322_frames.csv | cut -d, -f2)
NA=$(python3 -c "r=$REL_A;l=$LAND_A;h=[${TH_A#-}];print((l-r)+sum(1 for x in h if r<x<l))")
NB=$(python3 -c "r=$REL_B;l=$LAND_B;h=[${TH_B#-}];print((l-r)+sum(1 for x in h if r<x<l))")
DT=${DT:-$(python3 -c "print(round(($NA*$TA+$NB*$TB)/($NA**2+$NB**2),4))")}
if [ "$TIMING" = own ]; then
  DT_A=$(python3 -c "print(round($TA/$NA,5))"); DT_B=$(python3 -c "print(round($TB/$NB,5))")
else
  DT_A=$DT; DT_B=$DT
fi
echo "frames A $NA B $NB; video falls $TA s, $TB s; timing $TIMING: dt A $DT_A s, B $DT_B s"
XA=$(python3 -c "import json;print(json.load(open('$S/$W/video4318.json'))['frames'][0][1])")
XB=$(python3 -c "import json;print(json.load(open('$S/$W/video4322.json'))['frames'][0][1])")
python3 $T/imagesfall.py $S/$W/v4318_frames.csv $XA $REL_A $LAND_A $TH_A $DT_A $S/$W/p4
python3 $T/imagesfall.py $S/$W/v4322_frames.csv $XB $REL_B $LAND_B $TH_B $DT_B $S/$W/p2
# The seed's turn, read from the photos (see photospin.py)
python3 $T/photospin.py $S/$W/p4_frames.csv $REL_A $TH_A $DT_A 12 32 -85 63 63 $S/$W/p4_spin.csv
python3 $T/photospin.py $S/$W/p2_frames.csv $REL_B $TH_B $DT_B 73 93 92 -109 -109 $S/$W/p2_spin.csv
for p in "4 4318 $XA" "2 4322 $XB"; do
  set -- $p
  X0=$(python3 -c "print(int(round($3))-100)"); X1=$(python3 -c "print(int(round($3))+100)")
  eval REF=\$REF_$2
  UW=720 UH=1280 SHIFTMUL=1 REF=$REF VMAX=$VMAX LINEONLY=1 SYNTH=$S/$W/p$1_spin.csv SEEDR=22 SQUASH=0.4 \
    BEADS=0 BG=0 EDGE=0 G1=0.9 G2=0.7 SPRITES=$S/$W/photos$1-seed.png $S/bin/speedtrail720 ~/Downloads/IMG_$2.MOV \
    $S/v$2/s_shifts.csv $S/$W/p$1_frames.csv $S/out/lut.txt $S/$W/photos$1 $X0 $X1 40 6 | tail -1
done
# Page data
python3 $T/sandboxdata.py $S/$W/v4318_frames.csv $S/$W/video4318.json $S/$W/ramp.json "IMG_4318 video" $SB/drops/video4318.js video4318 room4318 video4318 none $S/$W/v4318_info.json
python3 $T/sandboxdata.py $S/$W/v4322_frames.csv $S/$W/video4322.json $S/$W/ramp.json "IMG_4322 video" $SB/drops/video4322.js video4322 room4322 video4322 none $S/$W/v4322_info.json
python3 $T/sandboxdata.py $S/$W/p4_frames.csv $S/$W/photos4.json $S/$W/ramp.json "Test 4 photos" $SB/drops/photos4.js photos4 room4318 photos4 test4:10:33:$REL_A:$DT_A:$TH_A $S/$W/p4_info.json
python3 $T/sandboxdata.py $S/$W/p2_frames.csv $S/$W/photos2.json $S/$W/ramp.json "Test 2 photos" $SB/drops/photos2.js photos2 room4322 photos2 test2:72:93:$REL_B:$DT_B:$TH_B $S/$W/p2_info.json
for k in video4318 video4322 photos4 photos2; do
  cp $S/$W/$k.png $SB/drops/$k-trail.png; cp $S/$W/$k-seed.png $SB/drops/$k-seed.png
done
for v in 4318 4322; do
  cp $S/$W/v${v}_frames.csv $T/data/video$v/real_frames.csv
  python3 -c "
import json
R=[list(map(float,l.split(','))) for l in open('$S/$W/v${v}_frames.csv')]
json.dump({'release_frame':int(R[0][0]),'landing_frame':int(R[-1][0]),'fall_s':round(R[-1][1],3),'H_m':round(R[0][3],2),
  'max_speed':round(max(r[4] for r in R),2),'y_release':R[0][2],'y_floor':R[-1][2],
  'note':'Release by eye, 4x slow motion (audio), height from the viewing angle with the seed at a constant distance from the phone (constd.py).'},
  open('$T/data/video$v/real_info.json','w'),indent=1)"
done
for p in "4 $HID_A" "2 $HID_B"; do set -- $p
  python3 -c "import json; f='$S/$W/p$1_info.json'; d=json.load(open(f)); d['extra_frames']=[$2]; d['extra_frames_take_time']=$HIDTIME==1; json.dump(d,open(f,'w'))"
done
for p in 4 2; do mkdir -p $T/data/photos$p; cp $S/$W/p${p}_frames.csv $T/data/photos$p/real_frames.csv; cp $S/$W/p${p}_info.json $T/data/photos$p/real_info.json; cp $S/$W/p${p}_spin.csv $T/data/photos$p/spin.csv; done
TIMING=$TIMING python3 $T/compare.py $SB
