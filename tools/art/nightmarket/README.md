# Night market art

Our own characters and props for the redesign, modelled in code and rendered with Blender. Nothing is downloaded, so there is no license to credit. The theme is a Malaysian night market (pasar malam) at dusk: "jom" is Malay for "let's go".

- `pm.py`: materials, lights, camera, and `sculpt`, which turns smooth blended shapes into a painted mesh.
- `cast.py`: the six animals (tiger, tapir, hornbill, orangutan, mousedeer, sun bear). `make(kind, left arm, right arm, open mouth, ...)`.
- `props.py`: stand-in people for the camera picture, durians, stars, lanterns, stalls, ferris wheel, toy camera, trophy, the living room.
- `scenes/`: one file per picture. `w_*` are worlds (no people), `h_*` the big game pictures, `t_*` the game tiles, `icon` the app icon, `b_*` player buddies, the rest are mockup scenes. `market.inc` is the shared night market.
- `items.py`, `items2.py` (run through `items.sh`, `items2.sh <pixels> <names>`): the see-through sprites: props, players' animals (`Pal*`, `Face*`), statue watchers (`Watch*`), rope pullers (`Pull*`), and the how-to-play poses (`Act*`).
- `go.py <scene> <width> <height> <samples> [m]`: renders one scene; `m` also writes one mask per person. `batch.sh name:width:height:samples ...` renders several, three at a time.
- `export.py <scene folder> <sprite folder> <Assets.xcassets>`: puts the finished renders into the app: JPEG for scenes and tiles, PNG for sprites (props packed to 256 colors, about a fifth of the size with no visible difference).
- `comp.py`, `web.py`, `build.py`, `shot.js`: mockups only.

Setup: `pip install bpy==5.3.1 scikit-image scipy pillow imagequant`. The scripts use `/tmp/pm` as their work folder: copy this folder there, rename `scenes` to `s`, and make folders `o` (scenes) and `i` (sprites) for the results. A 1920x1080 scene takes 1 to 5 minutes on 4 cores.

The game uses the font M PLUS Rounded 1c (SIL Open Font License, `JomSnap/Resources/Fonts/OFL.txt`).
