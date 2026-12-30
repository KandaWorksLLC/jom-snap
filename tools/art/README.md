# Art

Every picture in the game is our own 3D model, made in code and rendered with Blender: see `nightmarket/README.md`.
Nothing is downloaded, so there is nothing to credit. The older Kenney renders and their tools were removed with the
night market redesign (they are in the git history).

`bash tools/art/check-names.sh` checks that every picture name in the Swift code exists in the asset catalog, and lists
pictures nothing uses. Run it after changing art or names: a missing picture just shows as nothing in the game.
