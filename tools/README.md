# Turning a side-view video into a drop for the page

**The drops on the page now** (15 Dec, IMG_4318 onward) were measured with the slow-motion pipeline in `sandbox/tools/` (see `sandbox/README.md`, "Video only"): `seedcand.swift` and `pick.py` find the seed, `constd.py` gives height and speed, `speedtrail720.swift` draws the trail, seed shapes and room at 720 × 1280. Each drop's results go in `tools/data/drop<n>/` (`frames.csv`: frame,t,y,h,v; `trail.json`: speedtrail720's per-frame output; `drop.json`: name, video, ground or floor, and where its camera photos go) with its pictures in `drops/` as `drop<n>-trail.png`, `drop<n>-seed.png` and `drop<n>-room.jpg`. Then `python3 tools/dropdata.py <n>` writes `drops/drop<n>.js`, and adding `n` to `DROPS` in `index.html` puts it on the menu.

The steps below are the first pipeline, for a normal-speed 1080 × 1920 video (the 2 Dec test drop, now in the git history).

These run on a Mac with the Xcode command line tools (Swift, AVFoundation); Python 3 with no extra packages. Film the drop from the side with the phone held still, the whole fall in frame, and something of known size in the shot (tape every metre on a wall works). Work in a scratch folder, not in the site.

1. Build the two Swift tools once:
   `swiftc -O -o track tools/track.swift` and `swiftc -O -o speedtrail tools/speedtrail.swift`
2. Track the fall. The x band is a strip of the frame the seed falls through:
   `./track drop.mov out/drop 28 1 440 640`
   Open `out/drop_kymo.png`. The fall is a line running down and to the right; note the column (frame) and row where it starts and ends. Rows are quarter-scale pixels.
3. Trace it: `python3 tools/viterbi.py out/drop_kymo.csv <f0> <r0> <f1> <r1> 8 > out/drop_path.csv`
   (8 is the most rows it may move per frame; raise it for faster falls.)
4. Heights and speeds: `python3 tools/speeds.py out/drop_path.csv <release frame> <y_a> <px_per_m_a> <y_floor> <px_per_m_floor> > out/drop_frames.csv`
   The scale is pixels per metre at one height in the frame and at the floor, read off the tape marks. Drop 01 used `600 135 1432 155`.
5. The colour scale, once: `python3 tools/ramp.py out`
6. Draw the trail, the seed shapes and the room:
   `BEADS=0 BG=0 EDGE=0 EDGEDIFF=12 G1=0.9 G2=0.7 SPRITES=out/drop02-seed.png SCENE=drops/drop02-scene.jpg SCENEBOX=0,300,1080,1500 ./speedtrail drop.mov out/drop_blobs.csv out/drop_frames.csv out/lut.txt out/drop02-full`
   then crop the trail to the fall: `sips -c 940 280 --cropOffset 560 400 out/drop02-full.png --out drops/drop02-trail.png` (height, width, then y and x of the top-left corner), and copy the seed atlas to `drops/drop02-seed.png`.
   The room comes from a frame after the landing, with the landed seed patched out using the first frame's view of the floor. `SCENEBOX` (x,y,w,h) keeps the part of the room a screen can show.
7. The data file: `python3 tools/pagedata.py out/drop_frames.csv out/drop02-full.json out/ramp.json "drop 02" drops/drop02.js 400,560,280,940 <floor y> 0.2 0,300,1080,1500`
   The crop box must match the trail crop in step 6, and the last box must match `SCENEBOX`. `0.2` puts an empty photo frame every 0.2 s; use `0` for none. Leave off the last box to fall on black.
8. Point `index.html` at the new file: `<script src="drops/drop02.js"></script>`.

Photos from the seed camera go in `drops/drop02.js` as `{"t": seconds into the fall, "src": "photos/drop02/0001.jpg"}`; the page shows each one beside the seed from its time until the next photo.
