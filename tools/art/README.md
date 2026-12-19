# Art renders

Every picture in the game is a CC0 Kenney 3D model (kenney.nl) rendered to a large transparent PNG, plus the app
icon, which is one 3D scene. Nothing is drawn as vector art.

Setup (once): make a folder `www/` holding `render.html` and `icon.html` from here, `three/` (the `three` npm
package) and `kenney/<kit>/*.glb` (models from the GitHub mirror `shorepine/kenney`, since kenney.nl blocks
scripted downloads). Point `root` in `render.js` and `icon.js` at that folder. Playwright's Chromium renders it
headless with SwiftShader.

- Tiles and crew: `node render.js jobs.json`, where each job is `{model, out, size, yaw, pitch}` (tiles: 1100 px,
  yaw -28, pitch 16; crew: 1700 px, yaw -22, pitch 12). Trim the transparent edges, pad to a square, and add it
  as a single universal PNG imageset.
- Game art (1.12): `node render.js game-art.json` renders every character and prop the games draw into `out/`
  (pets, fruit, gifts, the graveyard crew, UFOs, items, balls, Statue Tag watchers front and back, the Rubber Band
  Jump kids, rockets, the three new tiles), then `python3 finish.py out "<Splat Pack>/Double (512px)"
  ../../JomSnap/Resources/Assets.xcassets` trims, squares and saves them as imagesets, and adds the ink ball and
  the paint splats. Kits used: Cube Pets, Food, Holiday, Graveyard, Mini Dungeon, Tower Defense, Platformer,
  Blaster, Minigolf, Mini Characters, Space (meteor and rocket parts only: its characters look dark next to the
  rest), and the 2D Splat Pack.
- Job options: `anim` + `t` poses a character with one of its own animations at time t (Mini Characters and
  others stand in a T-pose otherwise; `idle` and `holding-both` are used). `parts` instead of `model` builds one
  picture from several models: each part has `url`, optional `pos`, `scale`, `rot` (degrees), and `stack: true`
  puts it on top of the parts before it (the rockets).
- App icon: `node icon.js icon.json`. The fox (Cube Pets) steps out of a tilted polaroid with two Platformer
  stars, over the game's coral-to-orange party gradient. Save it as a 1024 px RGB PNG (no transparency) in
  `AppIcon.appiconset`.
