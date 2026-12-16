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
   - **Scale**: brick courses on the wall (68 ± 2 mm) give the camera model and put the
     top landing about 10.5 m up, so the releases are about **12.4 m** (A) and **12.0 m** (B).
     Height comes from the angle at which the phone sees the seed, with the seed at a
     constant distance from the phone (`constd.py`): its own apparent size shows that
     distance changed by under ~10% (A about 7.3 → 7.5 m). A first pass that assumed the
     seed drifted towards the wall made drop A look as if it kept speeding up; it didn't.
4. `speedtrail720.swift`: the trail picture and seed shapes, as for the live page
   (`../tools/speedtrail.swift`, adapted to 720 × 1280 video).

Result: IMG_4318 falls **2.06 ± 0.03 s** from **12.4 ± 0.5 m**; IMG_4322 **1.86 ± 0.03 s** from
**12.0 ± 0.5 m** (let go already moving at about 4 m/s). **Neither kept speeding up**: both
sped up for about the first 1–1.4 s, then held a nearly steady 7–8 m/s (A still creeping
up slightly, B flat over its last 0.5 s). Spin, from the three-bladed outline frame by
frame: IMG_4318 about **1.8 turns/s**; IMG_4322 about **3.0 rising to 3.3 turns/s**, the other
way round.

## Photos only (the experiment)

`imagesfall.py video_frames.csv x_release release landing hidden dt out`,
`constd.py A|B H0 out.csv` (video heights),
`photospin.py frames.csv release hidden dt p0 p1 h0 step0 step1 out.csv`.
`tools/rebuild.sh` runs every step for all four falls.

- **Hidden frames**: 13 of the 100 files hold two or three complete JPEGs back to back
  (the camera missed an end-of-frame signal). Viewers show only the first. In the falls:
  Test 4 files 18, 27, 31; Test 2 files 82, 86, 88 (three). They are real, separate
  exposures, but the scene has turned only 10–50° from the file's first frame (a full
  photo step is ~109° in Test 2), so they come a fraction of an interval later. Time is
  counted per photo file (`HIDTIME=0`, the default; `HIDTIME=1` counts each as a full step).
- **Release and landing** read off the photos: Test 4 between photos 10 and 11, first
  impact between 32 and 33 (22 photo intervals). Test 2: 72/73 → 92/93 (20 intervals).
  About ±1 photo at each end. Test 2 was first read as released at 62/63, but photos
  63–72 were taken while the seed was still in the hand: IMG_4322 shows it re-gripped,
  turned and hung from one blade tip for ~0.5 s (frames ~581–642) before it is let go.
  Photos 63–69 pan and nod from the same high viewpoint and never face the wall; 70–72
  can't be placed from their content alone. Release at 72.5 (range ~70–73.5) is where
  the photo spin, the photo spacing and the wall lamp seen in photo 78 all agree.
- **Time between photos**: not stored in the photos, and not even. Each drop's photos are
  spread over that drop's own video fall time (`TIMING=own` in `rebuild.sh`, the default),
  so fall time and average speed match by design and are not part of the test. Both
  come out the same: A 0.094 s, B 0.093 s per photo. `TIMING=shared` fits one value to
  both videos instead.
- **Spin**: the big dark building comes back into view every 3.3 photos in Test 2 (about
  109° per photo; slower look-alike rates, such as a wall on both sides, are ruled out by
  the open-sky photos beside each wall photo) and every ~5.7 in Test 4 (about 63°). The
  drawn seed is turned to that angle photo by photo.
- **Release height**: what the video measured. The photos can't see height.
- **Speeds** from physics: gravity plus air drag, with the drag set so the seed falls that
  height in the fall time.
- **Path**: straight down from the release point. The photos can't see sideways drift.

## How close (from `compare.py`)

| | Drop A (Test 4 · 4318) | Drop B (Test 2 · 4322) |
|---|---|---|
| Fall time, average speed | same by design (2.06 s, 6.0 m/s) | same by design (1.86 s, 6.5 m/s) |
| Speed, last 0.1 s, photos vs video | 8.3 vs 7.2 m/s | 9.8 vs 7.6 m/s |
| Typical speed gap (RMS) | 0.4 m/s | 1.8 m/s |
| Biggest height gap | 0.2 m | 1.4 m |
| Spin (not fitted: a real check) | 1.9 vs 1.8 turns/s | 3.3 vs 3.0–3.3 turns/s |

Both spins pass: the photos alone give each drop's spin to within ~5% of its video, and
both cameras come out at the same ~0.094 s per photo. Drop A's speed curve passes too.
Drop B's doesn't: it was let go already moving (~4–5 m/s, a flick of the hand), which
the photos can't see, so the from-rest curve lands too fast.

Why drop B's spin was off before (checked 2026-12-16): the release had been read 10
photos too early (62.5 instead of 72.5), so the "fall" included ~1 s of the seed being
handled above the person's head, and the 4 hidden frames were counted as full time
steps. That squeezed 34 "frames" into 1.86 s (0.055 s each) and made the spin 5 turns/s.
Independent of any timing, photos 70–93 hold 7.0 ± 0.3 turns against ~5.9 in the video's
whole fall, so photos 70–72 also come before the release. The video spin (3.2 turns/s)
was re-counted by eye from the blade outline in two separate checks, and the same
method gives 1.75 turns/s on drop A.

**What the photos can and can't measure** (checked 2026-12-16):
- They give the turn per photo, the release and the landing, and the tumbling at release
  and impact (and drop B's nodding while it was handled before release).
- They can't give height, speed or sideways drift. Distant lights rise in the frame as
  drop B falls, but a slow tilt would look the same, and the scene is too far for parallax.
- The camera's frames are **not evenly spaced**. In drop A the turn between photos varies
  from about 22° to 94° while the video shows a steady spin, so the gaps between photos
  vary roughly from 0.04 to 0.15 s. On average both drops run at about 0.094 s per photo
  file.
- So the photos-only speed curve is a physics model (gravity plus drag from rest), and
  its time scale needs a clock. A `millis()` stamp saved with each photo would fix it.

All numbers are estimates: heights ±0.5 m, video times ±0.03 s, photo events ±1 photo.

## Files

- `drops/*.js`: the four falls, in the live page's data format; `drops/compare.js`: the curves and numbers for the results section.
- `drops/*-trail.png`, `*-seed.png`, `room*.jpg`: pictures for the page.
- `photos/test4`, `photos/test2`: the camera's photos.
- `tools/`: the scripts above (`rebuild.sh` runs them all), plus `probe.swift` (video facts), `vstats.swift` (per-frame
  shake), `sheet.swift` / `vsheet.swift` (contact sheets). `tools/data/` holds each step's output.
- Source videos: `~/Downloads/IMG_4318.MOV`, `IMG_4322.MOV` (not copied here: 30+ MB each).
