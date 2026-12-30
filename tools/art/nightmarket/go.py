import sys;sys.path.insert(0,'/tmp/pm')
from props import *
import time
name,W,H,spp=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),int(sys.argv[4]);mk=len(sys.argv)>5
reset();t=time.time();src=open(f'/tmp/pm/s/{name}.py').read();LOOK='neutral';EXP=-.1;ALPHA=False
T0=t;exec(src);t=T0;print('built',round(time.time()-t,1));render(f'/tmp/pm/o/{name}.png',W,H,spp,ALPHA,LOOK,EXP)
if mk:masks(f'/tmp/pm/o/{name}',W,H)
