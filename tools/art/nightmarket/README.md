# Night market art

Our own characters and props for the redesign, modelled in code and rendered with Blender. Nothing is downloaded, so there is no license to credit. The theme is a Malaysian night market (pasar malam) at dusk: "jom" is Malay for "let's go".

- `pm.py`: materials, lights, camera, and `sculpt`, which turns smooth blended shapes into a painted mesh.
- `cast.py`: the six animals (tiger, tapir, hornbill, orangutan, mousedeer, sun bear). `make(kind, left arm, right arm, open mouth, ...)`.
- `props.py`: stand-in people for the camera picture, durians, stars, lanterns, stalls, ferris wheel, toy camera, trophy, the living room.
- `scenes/`: one file per picture. `t_*` are game pictures, `b_*` are player buddies.
- `go.py <scene> <width> <height> <samples> [m]`: renders one scene; `m` also writes one mask per person.
- `comp.py`, `web.py`, `build.py`, `shot.js`: add the outlines, make the web pictures, and lay out the mockup screens.

Setup: `pip install bpy==5.3.1 scikit-image scipy pillow`. The scripts use `/tmp/pm` as their work folder: copy this folder there, rename `scenes` to `s`, and make a folder `o` for the results. A 1920x1080 scene takes 1 to 3 minutes on 4 cores.

The mockups use the font M PLUS Rounded 1c (SIL Open Font License).
