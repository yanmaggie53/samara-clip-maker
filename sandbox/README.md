# Sandbox: photos-only fall vs video fall

A test bench, separate from the live page. `index.html` shows four copies of the site
side by side, all driven by one scroll and one clock (real seconds after release):

| Drop | Photos only | Video only |
|---|---|---|
| A | Test 4 photos (1–50) → `site.html?d=photos4` | IMG_4318.MOV → `site.html?d=video4318` |
| B | Test 2 photos (51–100) → `site.html?d=photos2` | IMG_4322.MOV → `site.html?d=video4322` |

`site.html` is `../index.html` with two changes: the icon paths, and which fall it loads
(`?d=name` picks `drops/name.js`). Below the four copies, `index.html` puts each drop's
speed and height curves on the same axes, with the numbers.

Open it from a local server at the repo root, e.g. `python3 -m http.server 8137`, then
`http://localhost:8137/sandbox/`.

## Which photos go with which video

- **Test 4 ↔ IMG_4318** (recorded 16:08:34), **Test 2 ↔ IMG_4322** (16:10:40).
- Each photo folder is one whole drop: still in the hand, spinning down, then lying on the grass.
- Only this pairing gives both drops the same time between photos (≈0.055–0.060 s).
  The other pairing would need 0.077 s for one drop and 0.043 s for the other.
- The last photos of Test 2 face the grated basement window that IMG_4322 lands next to,
  and the photo numbers run in the same order as the videos.

## Video only (the control)

1. `seedcand.swift`: steadies each frame against hand shake and finds new white blobs
   (the seed) that are in this frame but not 8 frames before or after.
2. `pick.py`: picks the one falling path through those blobs.
   `pick.py s_cand.csv 280 470 690 875` (4318), `pick.py s_cand.csv 330 520 645 885` (4322).
3. `realfall.py`: video frames → real seconds, pixels → metres.
   - The clips are iPhone slow motion: normal speed, then **4× slow** (120 fps played at 30)
     through the fall, ramping back to normal just before landing (4318: frames 833–840;
     4322: 851–855). At the end of each fall the seed suddenly covers ~4× more pixels per
     frame and the hand shake gets ~4× bigger, which is how the ramp shows up. 8× would
     make the fall faster than free fall.
   - Scale: the person on the landing (1.65 m tall, top of the frame) and the door at the
     bottom (2.08 m), with perspective in between. 4318: 62.4 px/m at the top, 68.8 at the
     door; 4322: 70.3 and 76.9. About ±15%.
   - `FIXED=1 TRUST=705 python3 realfall.py pick.csv 702 848 833 840 157 62.4 1045 68.8 out`
   - `FIXED=1 python3 realfall.py pick.csv 634 856 851 855 74 70.3 1041 76.9 out`
4. `speedtrail720.swift`: the trail picture and seed shapes, as for the live page
   (`../tools/speedtrail.swift`, adapted to 720 × 1280 video).

Result: both falls start about **15 m** up. IMG_4318 lands **1.50 s** after release,
IMG_4322 **1.93 s** after.

## Photos only (the experiment)

`imagesfall.py video_info.json release landing dt out`

- **Release and landing** read off the photos by eye: Test 4 between photos 10 and 11,
  landing between 35 and 36 (25 gaps). Test 2: 60/61 → 95/96 (35 gaps). This is good to
  about ±1 photo at each end.
- **Time between photos**: not stored in the photos (no timestamps). Each drop borrows it
  from the *other* drop's video, so no drop is checked against itself:
  Test 4 uses 1.925 s ÷ 35 = 0.0550 s, Test 2 uses 1.504 s ÷ 25 = 0.0602 s.
- **Release height**: the 15 m measured from the video. The photos can't see height.
- **Speeds** from physics: gravity plus air drag, with the drag set so the seed falls 15 m
  in the fall time. If it can't fall that far from rest even without drag (Test 4), it
  must have been let go already moving.
- **Path**: straight down from the release point. The photos can't see sideways drift.
  No seed shapes, so the seed is a dot.

## How close (from `compare.py`)

| | Drop A (Test 4 · 4318) | Drop B (Test 2 · 4322) |
|---|---|---|
| Fall time, photos vs video | 1.38 vs 1.50 s (−0.13 s, −9%) | 2.11 vs 1.93 s (+0.18 s, +9%) |
| Average speed | 10.9 vs 10.0 m/s | 7.1 vs 7.8 m/s |
| Typical speed gap (RMS) | 1.6 m/s | 2.0 m/s |
| Biggest height gap | 1.8 m | 1.9 m |
| Sideways drift (video) | 0.6 m | 0.8 m |

With one shared time between photos (≈0.057 s, fitted to both videos at once) the fall
times would be within about 5%. That is the fairest picture of the method once the
camera's real photo rate is known.

All numbers are estimates: the video scale is ±15%, the slow-motion rate is inferred,
and the photo timing is ±1 photo at each end.

## Files

- `drops/*.js`: the four falls, in the live page's data format; `drops/compare.js`: the curves and numbers for the results section.
- `drops/*-trail.png`, `*-seed.png`, `room*.jpg`: pictures for the page.
- `photos/test4`, `photos/test2`: the camera's photos.
- `tools/`: the scripts above, plus `probe.swift` (video facts), `vstats.swift` (per-frame
  shake), `sheet.swift` / `vsheet.swift` (contact sheets). `tools/data/` holds each step's output.
- Source videos: `~/Downloads/IMG_4318.MOV`, `IMG_4322.MOV` (not copied here: 30+ MB each).
