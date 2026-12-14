# Samara Clip Maker

A phone-first web page that turns the frames from one fall of a samara-shaped drop camera into a short flicker clip, in the manner of Stan Brakhage's hand-painted films. Chosen frames are first turned into ICM (intentional camera movement) photographs, and those are what the clip is cut from.

Live page: https://yanmaggie53.github.io/samara-clip-maker/

Part of a project building a maple-seed-shaped camera: drop it, it spins down taking pictures, and the pictures scatter into a film. The idea borrows from aerial leaflet drops, where many small messages fall and people below catch pieces of them.

## Using it

1. Open the page on your phone.
2. Tap **Pick frames** and select the photos from one drop (or a video of the fall) from Files or Photos. Frames land in the strip as they load and the clip builds itself.
3. Pick a preset or move the dials. The preview plays on the stage; tap it to pause, drag the slider to scrub.
4. Tap **Save clip** to encode an mp4 and send it to the share sheet.

The **+** button adds another drop's frames to the current one, for cutting several drops together. Right-click or long-press **Pick frames** to choose a whole folder where the browser allows it. Drag and drop works on a laptop.

## ICM photographs

Before the edit, the page chooses frames from the drop and turns each one into an ICM (intentional camera movement) photograph: one long exposure taken while the camera moves. Only those photographs go into the clip.

- **ICM** picks the camera move: **Vertical** (the classic tree pull), **Sweep** (a horizontal pan), **Arc** (swinging the camera round a far pivot), **Twirl** (turning it), **Zoom** (a zoom burst), **Shake** (a few pauses joined by jerks), or **Mixed**, a different move for each frame. **Off** sends every frame into the edit as shot.
- **Picks** is how many frames are chosen. Auto-pick takes the sharpest frame from each stretch of the fall. Tap thumbnails in the strip to choose frames yourself; chosen frames turn into their ICM version in the strip. **Auto-pick again** goes back.
- **Travel** is how far the camera moves while the shutter is open.
- **Ghost** is how much of the exposure the camera holds still, so a sharp trace of the scene shows through the streaks.

**Reshuffle the chance parts** also re-takes every ICM photograph with new moves.

## Dials

- **Fade** is the width of the blend window in source frames. 1 is a hard cut, 2 or 3 gives the step-printed fades, 6 and up is a long ICM smear.
- **Hold** is how many output frames each source frame stays on screen.
- **Stutter** is the chance a frame is held longer, like the repeated frames in *Stellar*.
- **Zoom** crops deep into each frame so places read as texture.
- **Tumble** rotates each frame by a random amount.
- **Wander** drifts the crop around the frame.
- **Grain** adds noise.
- **Palette** grades everything into one colour family and darkens toward it.
- **Order** sequences the frames: as they fell, scattered, dark to light, sharp to soft, or by colour.
- **ICM beats** insert slow moments where about ten frames blend into one long-exposure image.
- **Shape** sets 4:3, square or tall output.
- **Gentle mode** lengthens fades and lowers contrast, for showing to a room.

Clips flash several times a second, which can trigger seizures in people with photosensitive epilepsy. Warn before showing one.

## Getting frames off the camera

The page sorts frames by filename, so the camera should write one folder per drop with zero-padded frame names (`drop01/0001.jpg`, `0002.jpg` ...). A microSD card in a USB-C reader works with the Files app on iPhone 15 and later, Android, and laptops. Over 240 frames are thinned evenly; videos are sampled at 12 fps for up to 20 seconds.

## How it works

Everything runs in the browser. Each ICM photograph is the average of its frame along the camera's path. It is built by doubling: blend the picture with itself moved one step, then the result with itself moved two steps, then four, so 9 passes give 512 evenly spaced samples with smooth streaks. Mirrored copies around the frame keep the moving camera from running off its edge. Each output frame at 24 fps is a weighted blend of a sliding window of source frames, with holds and seeded chance repeats, then a crop, rotation and canvas-composite colour grade. Export uses WebCodecs to encode H.264 into an mp4 (via [mp4-muxer](https://github.com/Vanilagy/mp4-muxer), MIT), and falls back to MediaRecorder where WebCodecs is missing. No server, no build step: `index.html` and `mp4-muxer.js` are the whole site, plus the maple seed drawing (`samara-seed.png`) and its icons (`favicon.ico`, `apple-touch-icon.png`).
