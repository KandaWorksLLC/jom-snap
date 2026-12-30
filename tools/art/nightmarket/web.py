from PIL import Image
import os,glob
o='/tmp/pm/o/';os.makedirs(o+'web',exist_ok=True)
for n,s in {'title':'title_o.jpg','hero':'hero_o.jpg','howto':'howto_o.jpg','dodge':'dodge_o.jpg','roomdodge':'roomdodge_o.jpg','tug':'tug_o.jpg','statue':'statue_o.jpg','players':'players_o.jpg','podium':'podium.png'}.items(): Image.open(o+s).convert('RGB').save(f'{o}web/{n}.jpg',quality=88)
for f in glob.glob(o+'t_*.png'): Image.open(f).convert('RGB').save(o+'web/'+os.path.basename(f)[:-3]+'jpg',quality=88)
for n in ['b_tapir','b_kancil','b_hornbill','b_orang','coach']: Image.open(o+n+'.png').save(o+'web/'+n+'.png')
