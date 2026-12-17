# Samara

A phone-first page showing the falls of a maple-seed (samara) shaped camera. The page is the fall: as you scroll, the seed drops past the place it fell and draws its path in the color of its speed. Its speed and height above the ground stay beside it, with the photo its own camera took at that moment. After it lands, a plain graph shows its speed over the whole fall.

Live page: https://yanmaggie53.github.io/samara-clip-maker/

## The drops

A menu in the top right corner picks the drop (`?drop=1`, `?drop=2`, …); each drop has one fall and one speed graph. The drops are numbered in the order they were filmed, on 15 Dec:

| Drop | Video | Camera photos | Fall |
|---|---|---|---|
| 1 | IMG_4318, past a brick wall | Test 4, photos 10–33 | about 12.4 m in 2.06 s, top speed about 8.3 m/s |
| 2 | IMG_4322, the same wall | Test 2, photos 72–93 | about 12.0 m in 1.86 s (let go already moving), top speed about 8.1 m/s |
| 3 | IMG_4324, indoors in an atrium (MIT Lobby 7) | Test 5, photos 117–132 | about 9.3 m (8.5–10.1) in 1.34 s (let go already moving), top speed about 8.2 m/s |
| 4 | IMG_4334, the brick wall after dark | Test 3, photos 52–72 | about 12.8 m (11.1–13.7) in 1.67 s (let go already moving), top speed about 8.8 m/s |

Speeds and heights come from the videos: the seed is found in every frame, frames are turned into real seconds, and heights come from the angle at which the phone sees the seed. Drops 1–3 are 4× slow motion (from the sound's pitch), easing back to normal speed near the landing; drop 4's fall plays at normal speed. The scale comes from the wall's brick courses (drops 1, 2 and 4, about 68 mm a course) and, indoors, from the top balcony's guard rail (taken as 1.07 m), the dropper's height and the seed's own width. All of them are estimates: heights about ±0.5 m outdoors (drop 4 ±1 m, drop 3 ±0.8 m), times about ±0.03 s. Drops 2–4 were let go already moving (about 3.6–4.4 m/s), pushed down or swung by hand. `sandbox/README.md` (the "Video only" section) has how drops 1 and 2 were measured; `tools/data/drop<n>/drop.json` notes how each drop was measured.

The camera's photos have no timestamps, so each one is placed by its file number: the photo during which the seed left the hand is placed at the release, the photo during which it hit the ground at the landing, and the files in between evenly (about 0.09 s a photo). In drop 3 no photo shows the landing, so its photos are timed from the release at the other drops' average pace (0.0896 s a photo), which puts the landing near photo 132. The camera's frames are not evenly spaced, so a photo can be shown up to about 0.1 s early or late (drop 3's up to about 0.3 s). The camera stores them upside down; the page turns them upright.

## What is on the page

- **The path.** The seed from every frame of the side-view video, colored by how fast it was falling, from ultramarine (slow) to white-hot (10 m/s). Every drop uses the same colors, so they compare.
- **The place.** The video's view of where it fell, dimmed and drawn as outlines behind the path.
- **Speed and height.** Speed in m/s and height above the ground (the floor, indoors) in metres, next to the seed.
- **The seed camera's photo**, the one taken at that moment, on the other side of the seed.
- **The color key**, at the bottom.
- **The speed graph**, after the landing: speed against time as a line, in the same colors. Point at it (or touch it) to read a value.
- **The seed field.** The section below the fall has a faint background of the seed's shape in every frame, in order, repeating.

Scrolling moves through time. A steady scroll plays the fall at an even pace.

## Files

- `index.html` is the page: plain HTML, CSS and JavaScript, with no build step.
- `drops/drop<n>.js` holds a drop's data for every frame and its list of photos; `drops/drop<n>-trail.png` is the colored path, `drop<n>-seed.png` the seed's shape in each frame, `drop<n>-room.jpg` the dimmed place.
- `photos/drop<n>/` holds the seed camera's photos shown with that drop.
- `tools/dropdata.py` writes `drops/drop<n>.js` from `tools/data/drop<n>/` (the measured frames, the trail data and `drop.json`, which names the video and places the photos); see `tools/README.md`.
- `sandbox/` compares falls rebuilt from the camera's photos alone with the videos.
- `favicon.ico`, `apple-touch-icon.png` and `samara-seed.png` are the icons and the seed drawing.

The first test drop (IMG_7767, 2 Dec) and the earlier clip maker are in the git history.
