"""Turns raw renders into game images: trims the empty edges, pads to a square and saves each one as an
imageset in the app's asset catalog. Also makes the ink ball (the blue ball, recoloured) and the four paint
splats (Kenney Splat Pack, CC0: white shapes the game tints).

    python3 finish.py <raw renders folder> <Splat Pack "Double (512px)" folder> <Assets.xcassets folder>
"""
import glob, json, os, sys
from PIL import Image

raw, splats, catalog = sys.argv[1:4]


def trim_square(im, margin=0.03):
    box = im.split()[-1].point(lambda v: 255 if v > 8 else 0).getbbox()
    im = im.crop(box)
    w, h = im.size
    side = int(max(w, h) * (1 + 2 * margin))
    out = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    out.paste(im, ((side - w) // 2, (side - h) // 2))
    return out


def save(name, im):
    folder = os.path.join(catalog, name + '.imageset')
    os.makedirs(folder, exist_ok=True)
    im.save(os.path.join(folder, name + '.png'), optimize=True)
    with open(os.path.join(folder, 'Contents.json'), 'w') as f:
        json.dump({"images": [{"filename": name + ".png", "idiom": "universal"}],
                   "info": {"author": "xcode", "version": 1}}, f, indent=2)


images = {}
for f in sorted(glob.glob(os.path.join(raw, '*.png'))):
    name = os.path.basename(f)[:-4]
    images[name] = trim_square(Image.open(f).convert('RGBA'))
    save(name, images[name])

# The ink ball: the blue ball's shading mapped onto a deep ink purple.
r, g, b, a = images['BallBlue'].split()
lum = Image.merge('RGB', (r, g, b)).convert('L')
lo, hi = (22, 14, 40), (120, 92, 170)
ink = Image.merge('RGB', [lum.point(lambda v, i=i: int(lo[i] + (hi[i] - lo[i]) * min(1, v / 200))) for i in range(3)])
ink.putalpha(a)
save('BallInk', ink)

# Splats: the 512 px shapes scaled up 2x with the soft edge steepened again, so they stay crisp when big.
for i, s in enumerate(['splat01', 'splat11', 'splat19', 'splat28']):
    alpha = Image.open(os.path.join(splats, s + '.png')).convert('RGBA').split()[-1]
    big = alpha.resize((alpha.width * 2, alpha.height * 2), Image.LANCZOS)
    big = big.point(lambda v: max(0, min(255, int((v - 128) * 2.2 + 128))))
    white = Image.new('RGBA', big.size, (255, 255, 255, 0))
    white.putalpha(big)
    save('Splat%d' % i, trim_square(white, 0.01))
