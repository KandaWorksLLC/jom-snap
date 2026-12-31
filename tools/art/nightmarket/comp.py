from PIL import Image,ImageFilter
import numpy as np
from concurrent.futures import ThreadPoolExecutor
PC=['#1E9BFF','#FF4D6D','#FFC21A','#2FCB6B'];o='/tmp/pm/o/'
import glob
for f in glob.glob(o+'*.m?.png'):
    q=Image.open(f)
    if q.mode=='RGBA': q.getchannel('A').save(f)
def dil(m,r):
    m=m.resize((1280,720));f=m.filter(ImageFilter.GaussianBlur(2))
    for _ in range(r//4): m=m.filter(ImageFilter.MaxFilter(5))
    return m.filter(ImageFilter.GaussianBlur(1.6)).point(lambda v:max(0,min(255,int((v-100)*4.6)))).resize((1920,1080),Image.BICUBIC)
def comp(n,cols,lay=None,skip=(),cut=None):
    im=Image.open(o+n+'.png').convert('RGB');base=im.copy()
    if lay:
        L=Image.open(o+lay+'.png').convert('RGBA')
        sh=L.getchannel('A').filter(ImageFilter.GaussianBlur(16)).point(lambda v:int(v*.28));s2=Image.new('L',sh.size);s2.paste(sh,(5,17));im.paste((60,40,30),(0,0),s2)
        im.paste(L,(0,0),L);base2=im.copy()
    ms=[Image.open(f'{o}{n}.m{i}.png').convert('L') for i in range(len(cols))]
    for m,c in zip(ms,cols):
        if c is None: continue
        im.paste(c,(0,0),dil(m,16));im.paste('#FFFFFF',(0,0),dil(m,8))
        im.paste(base,(0,0),m)
    if lay:
        im2=im;  # things in front of players
    im.save(o+n+'_o.jpg',quality=90);return ms
with ThreadPoolExecutor(4) as ex:
    a=ex.submit(comp,'dodge',PC[:3]);b=ex.submit(comp,'tug',[PC[0],PC[0],PC[1],PC[1]]);c=ex.submit(comp,'statue',PC);d=ex.submit(comp,'players',PC+[None])
    dm,tm=a.result(),b.result();c.result();d.result()
import os
if os.path.exists(o+'layer.png'): comp('roomdodge',PC[:3]+[None],'layer')
def crop(n,ms,i,p):
    x0,y0,x1,y1=ms[i].getbbox();cx,cy=(x0+x1)//2,(y0+y1)//2;s=int(max(x1-x0,y1-y0)*.56)+15;cy=min(cy,1080-s);cx=max(s,min(cx,1920-s))
    Image.open(o+n+'_o.jpg').crop((cx-s,cy-s,cx+s,cy+s)).resize((800,800),Image.LANCZOS).save(p)
for i in range(3): crop('dodge',dm,i,f'{o}_p{i}.png')
crop('tug',tm,2,o+'_p3.png')
for n in ['title','hero','howto']: Image.open(o+n+'.png').convert('RGB').save(o+n+'_o.jpg',quality=90)
