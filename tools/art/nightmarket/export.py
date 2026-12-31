"""Puts the finished renders into the app: python3 export.py <renders dir> <sprites dir> <Assets.xcassets>
Scenes and tiles become JPEGs, characters stay full PNGs, props are packed to 256 colors (needs pillow, imagequant)."""
import json,os,shutil,sys
from PIL import Image
import imagequant
O,I,A=sys.argv[1:4]
CHARS=('Pal','Face','Watch','Pull','Act','Boss')
SCENES=dict(SceneTitle='title',SceneTitleTall='t_tall',SceneHowTo='w_howto',ScenePodium='w_podium',WorldDusk='w_dusk',WorldDawn='w_dawn',WorldNight='w_night',WorldMud='w_mud',WorldDance='w_dance',WorldTall='w_tall')
GAMES='party dodge wall statue faces laser mirror paint potato band team rhythm boss save pals'.split()
for g in GAMES+['tug']:SCENES['Tile'+g.title()]='t_'+g
for g in GAMES:SCENES['Hero'+g.title()]='h_'+g
SCENES['HeroTug']='hero';SCENES['SwitchWorld']='dodge';SCENES['SwitchRoom']='roomdodge'
def put(name,save,ext):
    d=f'{A}/{name}.imageset';shutil.rmtree(d,ignore_errors=True);os.makedirs(d);save(f'{d}/{name}.{ext}')
    json.dump({'images':[{'filename':f'{name}.{ext}','idiom':'universal'}],'info':{'author':'xcode','version':1}},open(f'{d}/Contents.json','w'),indent=2)
miss=[]
for n,src in SCENES.items():
    p=f'{O}/{src}.png'
    if not os.path.exists(p):miss.append(n);continue
    im=Image.open(p).convert('RGB')
    if n.startswith('Tile'):im=im.resize((720,540),Image.LANCZOS)
    if n.startswith('Switch'):im=im.crop((240,60,1680,1020)).resize((720,480),Image.LANCZOS)
    put(n,lambda f:im.save(f,quality=92,subsampling=0,optimize=True),'jpg')
for f in sorted(os.listdir(I)):
    n=f[:-4]
    if n in ('FaceTiger','FaceSunBear'):continue  # nobody plays as these two
    im=Image.open(f'{I}/{f}').convert('RGBA')
    if im.width<600:miss.append(n);continue
    if not n.startswith(CHARS):im=imagequant.quantize_pil_image(im,dithering_level=1.0,max_colors=256,min_quality=0,max_quality=100)
    put(n,lambda f:im.save(f,optimize=True),'png')
if os.path.exists(f'{O}/icon.png'):Image.open(f'{O}/icon.png').convert('RGB').save(f'{A}/AppIcon.appiconset/AppIcon.png',optimize=True)
else:miss.append('icon')
print('missing',miss)
