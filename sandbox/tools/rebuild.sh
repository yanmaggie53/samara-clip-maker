#!/bin/bash
# Rebuild the sandbox. S = work folder holding the video measurements
# ($W/v4318_frames.csv, $W/v4322_frames.csv: frame,t,y,h,v from constd.py; W defaults to v3),
# the steadying shifts (v4318/, v4322/), out/lut.txt, bin/speedtrail720, and the video spin
# logs (wf/video-spin/, wf3/video-hold/).
# The photos-only side (photosonly.py, photospath.py, photostrail.swift) reads only
# tools/photos_only.json (measured from the photos alone), its own outputs, and the colour scale
# it shares with the video pages (tools/data/ramp.json, lut.txt, VMAX), which carries no
# measurement; nothing measured from the videos goes into it.
set -e
S=${S:?set S to the work folder}
W=${W:-v3}
SB=$(cd "$(dirname "$0")/.." && pwd)
T=$(dirname "$0")
VMAX=${VMAX:-10}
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
# Page data (videos)
python3 $T/sandboxdata.py $S/$W/v4318_frames.csv $S/$W/video4318.json $S/$W/ramp.json "IMG_4318 video" $SB/drops/video4318.js video4318 room4318 video4318 none $S/$W/v4318_info.json
python3 $T/sandboxdata.py $S/$W/v4322_frames.csv $S/$W/video4322.json $S/$W/ramp.json "IMG_4322 video" $SB/drops/video4322.js video4322 room4322 video4322 none $S/$W/v4322_info.json
for k in video4318 video4322; do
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
# Photos only: rotation and timing, from the photos' own measurements
python3 $T/photosonly.py $SB
# Photos only: the fall drawn the way the site draws a video's (height and path from the photos,
# speed worked out from height and fall time), trail and seed pictures by photostrail.swift
VMAX=$VMAX python3 $T/photospath.py $SB
[ $S/bin/photostrail -nt $T/photostrail.swift ] || swiftc -O -o $S/bin/photostrail $T/photostrail.swift
for n in 4 2; do VMAX=$VMAX $S/bin/photostrail $T/data/photos$n/path.csv $T/data/lut.txt $SB/drops/photospath$n; done
# The videos' own spin, for the comparison only
python3 $T/videospin.py $S $SB
python3 $T/compare.py $SB
