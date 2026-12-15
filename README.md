# Samara

A phone-first page showing one fall of a maple-seed (samara) shaped camera. The page is the fall: as you scroll, the seed drops through the room and draws its path in the color of its speed. Its speed and height above the floor stay beside it, with the photo its own camera took at that moment. After it lands, a plain graph shows its speed over the whole fall.

Live page: https://yanmaggie53.github.io/samara-clip-maker/

## What is on it

- **The path.** The seed from every frame of a side-view video, colored by how fast it was falling, from ultramarine (slow) to white-hot (6 m/s and up).
- **The room.** The video's view of the atrium, dimmed and drawn as outlines behind the path, so you can see where it fell from and to.
- **Speed and height.** Speed in m/s and height above the floor in metres, next to the seed.
- **The seed camera's photo.** The photo taken at that moment. Until there are photos, an empty frame marks where each one goes.
- **The color key**, at the bottom.
- **The speed graph**, after the landing: speed against time as a line, in the same colors. Point at it (or touch it) to read a value.
- **The seed field.** The whole section below the fall has a faint background of the seed's shape in every frame, in order, repeating. The room fades into it as the fall scrolls away.

Scrolling moves through time. A steady scroll plays the fall at an even pace, so the seed rushes at first and then drifts as its wings catch.

## The data now

Drop 01 is test drop IMG_7767 (Dec 2), dropped one floor in the atrium. The seed was already falling fast when it came into the shot, so the page shows its last 5.5 m, tracked frame by frame. The scale comes from the people in the shot, so speeds and heights are estimates. There are no seed-camera photos for it yet.

## Files

- `index.html` is the page: plain HTML, CSS and JavaScript, with no build step.
- `drops/drop01.js` holds the drop's data for every frame and its list of photos.
- `drops/drop01-trail.png` is the colored path; `drops/drop01-seed.png` holds the seed's shape in each frame; `drops/drop01-scene.jpg` is the dimmed room.
- `tools/` turns a side-view video into a drop; [tools/README.md](tools/README.md) has the steps.
- `favicon.ico`, `apple-touch-icon.png` and `samara-seed.png` are the icons and the seed drawing.

The earlier clip maker (flicker clips and ICM photographs) is in the git history.
