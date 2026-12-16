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
- In both the photos and the videos, drop B spins about 1.7× as fast as drop A. The other
  pairing would turn that around.
- The last photos of Test 2 face the grated basement window that IMG_4322 lands next to,
  and the photo numbers run in the same order as the videos.

## Video only (the control)

1. `seedcand.swift`: steadies each frame against hand shake and finds new white blobs
   (the seed) that are in this frame but not 8 frames before or after.
2. `pick.py`: picks the one falling path through those blobs.
   `pick.py s_cand.csv 280 470 690 875` (4318), `pick.py s_cand.csv 330 520 645 885` (4322).
3. Video frames → real seconds, pixels → metres (`tools/data/video*/real_frames.csv`:
   frame, t, y, height, speed). Redone after a check found three errors in the first pass
   (`realfall.py`, kept for the record):
   - **Release**: IMG_4318 leaves the hands at frame 636 ± 2, not 702 (0.55 s of the fall
     was missing). IMG_4322 hangs from one blade tip, swings down from about frame 624 and
     is let go at 642 ± 2, already moving.
   - **Slow motion**: 4× (240 fps capture, 1/120 s per frame), confirmed by matching the
     sound's pitch (4.005×). The ramp back to normal speed is at frames 829–838 (4318) and
     846–855 (4322).
   - **Scale**: brick courses on the wall (68 ± 2 mm) fitted with a camera model. The
     wall is seen at a steep angle, so pixels per metre change about 2.3× from the release
     (56 px/m in 4318) to near the grass (129 px/m). The first pass let it change only
     10%, which made the bottom of each fall look twice as fast as it was.
4. `speedtrail720.swift`: the trail picture and seed shapes, as for the live page
   (`../tools/speedtrail.swift`, adapted to 720 × 1280 video).

Result: IMG_4318 falls **2.08 ± 0.03 s** from **11.6 ± 0.7 m**, top speed about 8.8 m/s.
IMG_4322 falls **1.89 ± 0.03 s** from **11.2 ± 0.8 m**, top speed about 7.2 m/s.
Spin, from the three-bladed outline frame by frame: IMG_4318 about **1.8 turns/s**;
IMG_4322 about **3.0 rising to 3.3 turns/s**, the other way round.

## Photos only (the experiment)

`imagesfall.py video_frames.csv x_release release landing hidden dt out`,
`photospin.py frames.csv release hidden dt p0 p1 h0 step0 step1 out.csv`.
`tools/rebuild.sh` runs every step for all four falls.

- **Hidden frames**: 13 of the 100 files hold two or three complete JPEGs back to back
  (the camera missed an end-of-frame signal). Viewers show only the first. In the falls:
  Test 4 files 18, 27, 31; Test 2 files 82, 86, 88 (three).
- **Release and landing** read off the photos: Test 4 between photos 10 and 11, first
  impact between 32 and 33 (22 gaps + 3 hidden = 25 frames). Test 2: 62/63 → 92/93
  (30 + 4 = 34 frames). About ±1 photo at each end.
- **Time between frames**: not stored in the photos. Until the camera's code gives it,
  one value for both drops, fitted to both videos' fall times: **0.066 s**.
- **Spin**: the big dark building comes back into view at a steady count of photos.
  Test 4 turns about 63° per photo; Test 2 about 110° rising to 124°. The drawn seed is
  turned to that angle frame by frame.
- **Release height**: what the video measured. The photos can't see height.
- **Speeds** from physics: gravity plus air drag, with the drag set so the seed falls that
  height in the fall time.
- **Path**: straight down from the release point. The photos can't see sideways drift.

## How close (from `compare.py`)

| | Drop A (Test 4 · 4318) | Drop B (Test 2 · 4322) |
|---|---|---|
| Fall time, photos vs video | 1.64 vs 2.10 s (−22%) | 2.23 vs 1.89 s (+18%) |
| Average speed | 7.1 vs 5.5 m/s | 5.0 vs 5.9 m/s |
| Spin | 2.3 vs 1.8 turns/s | 4.2 vs 3.0–3.3 turns/s |
| Typical speed gap (RMS) | 2.8 m/s | 1.3 m/s |
| Biggest height gap | 3.8 m | 1.9 m |

The photos get the spin's pattern right but not the time scale. At 0.066 s per frame
both drops spin about 1.3× too fast. The spin matches the videos at about 0.085 s per
frame, and so does Test 4's frame count (25 × 0.085 = 2.1 s). Test 2's count does not
(34 × 0.085 = 2.9 s against 1.89 s). So either the camera's frame rate changes from frame
to frame, or Test 2's photos cover more than the fall itself. The camera's code, or a
`millis()` stamp saved with each photo, would settle it.

All numbers are estimates: heights ±0.8 m, video times ±0.03 s, photo events ±1 photo.

## Files

- `drops/*.js`: the four falls, in the live page's data format; `drops/compare.js`: the curves and numbers for the results section.
- `drops/*-trail.png`, `*-seed.png`, `room*.jpg`: pictures for the page.
- `photos/test4`, `photos/test2`: the camera's photos.
- `tools/`: the scripts above (`rebuild.sh` runs them all), plus `probe.swift` (video facts), `vstats.swift` (per-frame
  shake), `sheet.swift` / `vsheet.swift` (contact sheets). `tools/data/` holds each step's output.
- Source videos: `~/Downloads/IMG_4318.MOV`, `IMG_4322.MOV` (not copied here: 30+ MB each).
