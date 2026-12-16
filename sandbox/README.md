# Sandbox: photos only vs video

A test bench, separate from the live page. `index.html` shows four pages side by side, all
driven by one scroll and one clock (seconds after release):

| Drop | Photos only (the experiment) | Video only (the control) |
|---|---|---|
| A | Test 4 photos (1–50) → `site.html?d=photospath4` | IMG_4318.MOV → `site.html?d=video4318` |
| B | Test 2 photos (51–100) → `site.html?d=photospath2` | IMG_4322.MOV → `site.html?d=video4322` |

**Rule: nothing from the videos goes into the photos-only side.** The videos are only the
answer key. From the photos alone come the seed's turn, the photos' timing and a rough
release height. Speed, height during the fall and sideways movement are not in any photo: the
photos-only speed and height during the fall are worked out from the release height and fall
time with standard falling physics (a model, labelled as such on the page), and the path is
drawn straight down because the photos can't measure movement along the wall, and measure the
distance to it only over part of the fall (no change detected there: in Test 4 only the first
second).

`site.html` is `../index.html` with these changes: the icon paths, which fall it loads
(`?d=name` picks `drops/name.js`), "above the ground" for "above the floor" (these drops land
outdoors), the "over the room" clause only when a fall has a room picture, and what a fall can
bring: its own screen-reader sentences (`said`, `graphSaid`, a photo's `alt`) and
`photoRotate` (the photos-only falls turn their photos upright; the stored files are upside
down). The photos-only falls use it the same way as the videos otherwise, with no room
picture behind them (there is no side view of the scene in the photos).
`spin.html` shows the turn on its own: the seed seen from above, turned to the photos' angle,
its turns and spin, and each photo at its time. Below the four pages, `index.html` compares
each drop's turns, spin, height and speed with the video's.

Open it from a local server at the repo root, e.g. `python3 -m http.server 8137`, then
`http://localhost:8137/sandbox/`.

## Which photos go with which video

- **Test 4 ↔ IMG_4318** (recorded 16:08:34), **Test 2 ↔ IMG_4322** (16:10:40).
- Each photo folder is one whole drop: still in the hand, spinning down, then lying on the grass.
- Drop B spins faster than drop A in both: about 1.9× in the photos (on their own flicker
  clock; 1.75× as far per photo) and about 1.8× in the videos. The other pairing would turn
  that around.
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
sped up for about the first 1–1.4 s, then held a nearly steady 7–8 m/s.

Spin (`videospin.py` → `tools/data/video*/spin.csv`, turns since release): IMG_4318 from
the three-bladed outline's three-fold angle frame by frame, about **1.75 turns/s** (1.85 easing
to 1.75 before the slow-motion ramp), **3.6 turns** in the fall (3.5–3.7: the last ~0.17 s is
filled in at the late rate). IMG_4322 from the same angle for the first 0.2 s, then by counting
a third of a turn each time the outline shows the same shape (a second frame-by-frame log
loses a third of a turn behind a bright lamp), about **3.1 rising to 3.2 turns/s**, **5.6 turns**.
The two drops spin opposite ways. Inside the slow-motion ramp both videos seem to slow their
spin, which more likely means the ramp's frame timing is off, so spin rates are taken only up
to the ramp (1.61 s and 1.70 s); turn counts don't depend on the timing.

## Photos only (the experiment)

`photosonly.py` reads `tools/photos_only.json`, the numbers measured from the photos alone
(each re-checked independently on 2026-12-16), and writes `drops/photos*.js` and
`tools/data/photos*/spin_only.json`, `spin.csv`.

- **Release and landing.** Test 4: between photos 10 and 11 (10.3–11.5; 10 is the last from
  the same high spot, 11 is smeared by a big turn), landing during 33 (its first-read rows
  still show straight spin streaks, its later rows loop). Test 2: about 67.5 (67.3–69.0).
  Photos 63–67 are slow pans of 20–40° from the same high spot; from 68 the turn during each
  exposure grows, and by 70–73 the seed already turns a full ~112° per photo next to the wall.
  A later release (70.5–71.5) rests only on a weak count comparison with Test 4. Landing
  about 92.8 (92.5–93; 93 is smeared by the jolt).
- **Turn between photos.** The close brick wall's edge comes back into view regularly: in
  Test 4 it moves 1087.5° (three turns) from photo 15 to 32, **64° per photo**; in Test 2
  **about 112° per photo** (108–115 from two ways of counting). This takes the seed to turn
  less than half a turn between photos (see the assumptions).
- **Direction.** 13 photo files hold two or three frames back to back (viewers show only the
  first). The extra frames are taken about a third of a photo's turn later, so they show which
  way the scene moves: Test 4 clockwise seen from above, Test 2 counter-clockwise.
- **Spin, from street-light flicker.** Sodium and warm lamps flicker 120 times a second (US
  60 Hz mains). In a spinning photo a lamp's streak breaks into dashes, one per flicker:
  about 97–100 px apart at the image centre in Test 2 (photos 88, 90, 91), about 49–53 px in
  Test 4 (a warm street light in 29 and a red light in 23). Dash spacing ÷ focal length = the
  turn per 1/120 s. **Test 4 about 1.6 turns/s** (1.3–1.8), **Test 2 about 3.0** (2.6–3.4).
- **Clock.** Time between photos = turn between photos ÷ spin: **0.114 s** (Test 4) and
  **0.102 s** (Test 2). Fall time = photos from release to landing × that. The real spacing
  is uneven (single steps in Test 4 range from about 38° to 137°); the photos are spread evenly.
- **Spin-up** (a modelling choice). The turn per photo is taken to build up evenly from
  release to the photo from which it is taken as steady: 12 in Test 4 (12–13), 70 in Test 2.
  Nodding arcs from the release continue to 12 and 72.
- **Outside assumptions**, none from the videos:
  - 120 Hz flicker, including Test 4's red light in photo 23 (its dashes match the street
    light's in photo 29);
  - the lens's published field of view (66° diagonal → focal length 620 px, 570–680; the
    photos alone give about 590, 520–710);
  - under half a turn between photos (weakly supported by the extra frames: one sensor frame
    is about a third of a photo's turn in both drops; one extra turn would make every time
    4–7× longer);
  - a steady spin, so changing turns per photo mean changing gaps between photos;
  - the camera's image is not mirrored (only decides clockwise vs counter-clockwise);
  - crosswalk stripes repeat every 1.2 m (24-inch bars, 24-inch gaps, a common US layout),
    for the release height;
  - the street below the balcony is level with where the seed landed, and the hand at release
    is at the camera's height in the balcony photos (together about ±0.7 m);
  - modular brick, 67.7 mm a course, for the wall distance (king brick would make every
    distance about 17% larger, utility brick about 50%);
  - the speed curve: from rest at release, gravity (9.81 m/s²) against air drag growing with
    the square of the speed.
- **Ranges (spin, turns and time).** They stack the flicker readings, lens range, camera tilt (Test 4's lights
  sit well below the centre row while the camera points up 11–15°, which stretches the dashes
  by up to ~6%), the whole-fall and local turn per photo around the flicker photos (Test 4
  59–68°, Test 2 111–122°), and the release and landing ranges. They are outer ranges. The
  height, speed and path ranges are described under their own bullets.
- **Release height** (`photos_only.json` → `height`). Before drop B the camera looks down
  from the balcony at a striped crosswalk (photos 52–53; Test 4's photos 1–10 show the same
  spot turned about 20°). Fitting the stripes as a flat ground plane puts the camera about
  **9 m** above the street (8–12 m for the lens and the stripes' unknown skew), taking the
  stripes to repeat every 1.2 m (24-inch bars, 24-inch gaps, a common US layout). The
  smokestack's lean sets only the camera's roll; the sky's lower edge caps the height at about
  14–15 m. The height scales with the stripe spacing: 1.0–1.5 m gives 6.5–15 m, and hand
  height and ground level add about ±0.7 m on top. Re-checked independently with separate
  code. No height can be read during the fall: distant lights move less than the camera's
  wobble, and no ground feature of known size is seen from both the top and the bottom. The
  drawn height after release is worked out with the speed.
- **Path** (`path`). Brick courses in the wall photos (modular brick, 67.7 mm a course) put
  the camera about 1.1 m (0.8–1.45, A) and 1.2 m (0.85–1.5, B) from the wall, with no change
  detected within about ±0.4 m: A over photos 13–19 only, the first second (a fit to those four
  photos gives −0.01 m; the later A wall photos are too smeared or fit too poorly to use); B over
  photos 70–87 (+0.05 m, −0.13 to +0.45, including two poorly fitting photos, 80 and 87). These
  are zero-descent readings: through the rolling shutter each 1 m/s of
  descent makes the wall look about 0.06 m (0.045–0.085) closer, so under the drawn speed a
  steady reading could hide about 0.1 m of drift away from the wall. Movement along the wall
  can't be measured: each photo's heading to the wall is uncertain by 20–30°. So, with movement
  along the wall unseen and the distance to it measured only over part of the fall, the path is
  drawn straight down.
- **Speed: not in the photos.** The rolling shutter reads each photo bottom row first (in
  the upright photos; the stored files are upside down) over about 35 ms (30–44), and lamp
  streaks show exposures from about 20 ms to as much as 60 ms. The brick lines in Test 4's
  early wall photos (13, 14 and 19) stay sharp enough to limit the wall's slide to about
  0.3–1.2 m/s if their exposures are like the lamp photos' (24–55 ms), slower even than the
  drawn speed there (2.4–3.9 m/s). Nodding could cancel part of the slide and those photos'
  own exposures can't be pinned down, so no photo gives a descent speed. The drawn speed (`photospath.py`) is the simplest physics that
  fits the photos' own release height and fall time: from rest, gravity against air drag
  growing with speed squared, with the one drag setting that falls 9 m in the fall time.
  Average speed (release height ÷ fall time) is about **3.5 m/s** in both drops (2.4–6.0 A,
  2.4–5.7 B); the curve levels off at about **3.9 m/s**. Its range, the height range against
  the fall-time range, is 2.6–8.5 m/s (A) and 2.6–7.6 m/s (B); 2.1–12.1 m/s (A) and
  2.1–10.7 m/s (B) with the wider height range. The speed follows the photos' clock: a longer
  fall time gives a lower speed, a shorter one a higher speed.
- **Drawing.** `photostrail.swift` draws the trail and the moving seed the way
  `speedtrail720.swift` draws the videos', but the seed is a three-bladed shape turned to the
  photos' angle, not a cut-out of the seed. Positions are our own 720 × 1280 drawing; the
  page scales every fall to the screen height. The photos are shown turned upright.

## How close (from `compare.py`)

| | Drop A (Test 4 · 4318) | Drop B (Test 2 · 4322) |
|---|---|---|
| Direction | A and B opposite: agrees | A and B opposite: agrees |
| Spin late in the fall, photos vs video | 1.6 (1.3–1.8) vs 1.7 turns/s (−10%) | 3.0 (2.6–3.4) vs 3.2 turns/s (−5%) |
| Turns in the fall | 3.9 (3.7–3.9) vs 3.6 | 7.5 (6.9–7.8) vs 5.6 |
| Fall time | 2.56 (2.0–3.3) vs 2.06 s (+24%) | 2.59 (2.1–3.3) vs 1.86 s (+39%) |
| Height at release | 9.0 (8–12) vs 12.4 m | 9.0 (8–12) vs 12.0 m |
| Average speed (release height ÷ fall time) | 3.5 (2.4–6.0) vs 6.0 m/s | 3.5 (2.4–5.7) vs 6.5 m/s |
| Top speed (photos: worked out) | 3.9 (2.6–8.5) vs 8.3 m/s | 3.9 (2.6–7.6) vs 8.1 m/s |
| Path | drawn straight down (no change detected in distance to the wall, photos 13–19 only) vs about 0.5 m sideways | drawn straight down (no change detected, photos 70–87) vs about 0.3 m sideways |

- **Spin and direction pass.** The photos alone give each drop's spin within 5–10% of the
  video's over the same part of the fall (photos placed by fraction of the fall), inside the
  photos' range, and the two drops turn opposite ways, as in the videos.
- **Fall time doesn't.** It is turns ÷ spin, so extra turns in the photo count and a low spin
  both become extra time. Drop A: 0.3 extra turns and a 10% low spin. Drop B: the photos hold
  7.5 turns from 67.5, and about 7.0 ± 0.3 even from photo 70 on, against 5.6 in the video.
  A later release can't close that: even at 72 the photos still hold about 6.5 turns. So
  either the photo turn count, the photo clock or the video count is off, and the photos
  can't say which. The video's B fall time sits below even the photos' outer range.
- **Height and speed come out low.** The photos' release height (9 m) is below the videos'
  (12.4 and 12.0 m): B's sits at the top of the photos' 8–12 m range and A's just past it,
  both inside the wider 6.5–15 m. The photos' long fall times then stretch that drop over
  more time. Together that halves the speed: about 3.5–3.9 m/s against the videos' 7–8 m/s.
  A's video top speed (8.3) sits just inside the photos' range (2.6–8.5), B's (8.1) just above
  it (2.6–7.6) but inside the wider one (2.1–10.7).
- **Path:** the photos-only path is drawn straight down because the photos can't measure
  movement along the wall, and measure the distance to it only over part of the fall. The
  videos' 0.3–0.5 m sideways drift can't be split into along-the-wall and toward-the-wall
  parts, so the two can't be compared directly.
- A `millis()` stamp saved with each photo would give the clock directly.

An earlier version of this sandbox borrowed each video's fall time and release height to
build a photos-only path and speed curve (`imagesfall.py`, `photospin.py`,
`sandboxdata.py` for photos; kept for the record). That made fall time and average speed
match by design, so it was not a test; it has been replaced by the version above.

All numbers are estimates: video heights ±0.5 m, video times ±0.03 s, photo events ±1 photo
(Test 2's release possibly up to +4).

## Files

- `drops/video*.js`: the two video falls, in the live page's data format; `drops/photospath*.js`: the photos-only falls in the same format; `drops/photos*.js`: the photos-only turn and timing (for `spin.html`); `drops/compare.js`: the curves and numbers for the results section.
- `drops/video*-trail.png`, `video*-seed.png`, `room*.jpg`: pictures for the video pages; `drops/photospath*-trail.png`, `photospath*-seed.png`: the same for the photos-only pages.
- `photos/test4`, `photos/test2`: the camera's photos.
- `tools/`: the scripts above (`rebuild.sh` reruns the page data from the measurements in the work folder `S`, including the video spin logs in `S/wf/video-spin` and `S/wf3/video-hold`; the measuring steps themselves are run by hand), plus `probe.swift` (video facts), `vstats.swift` (per-frame
  shake), `sheet.swift` / `vsheet.swift` (contact sheets). `tools/data/` holds each step's output.
- Source videos: `~/Downloads/IMG_4318.MOV`, `IMG_4322.MOV` (not copied here: 30+ MB each).
