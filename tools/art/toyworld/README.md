# Toy world renders (redesign mockups, December 2026)

The new look: every game is a little toy set, photographed. These files render the scenes behind the redesign
mockups. All models are CC0 Kenney kits; the people, the giant camera and the striped "don't touch" rings are built
in code. The clay people only stand in for the camera picture in mockups and never appear in the game, except the
coach on the how-to-play and "copy me" pictures.

- `engine.html`: a small three.js renderer. It averages many passes with moving sun and sky lights, which gives the
  soft shadows. `S.put(kit, model, {h, x, y, z, rot, anim, t})` places a model by its height.
- `lib.js`: shared pieces (toy camera, clouds, sweep backdrop, bumper ring, stars, people and their poses).
- `r.js`: `node r.js scene.js out.png 2560 1440 36 [masks]`. `masks` also saves one mask per person.
- `comp.py`: draws the white and colored outline around each person. `web.py` makes the JPGs.
- `build.py`: the mockup screens as HTML. `shot.js` takes pictures of them.

Paths inside point at `/tmp/nx` (work folder), with `www/three` (npm `three`) and `www/k` (the Kenney `3d` folder
from the `shorepine/kenney` mirror). `dodge.js` runs after `meadow.js` (joined into `dodge_full.js`), and
`players.js` after `room.js` (joined into `players_full.js`).
