market((0,12,4.8),3.4);stage(2.9,2.6,.1);camera_toy((0,1.05,.11),.86)
for x,z in((-1.6,4.5),(1.5,4.8),(2.6,4.2),(-2.7,5.0)):lantern((x,3,z),.26,LC[int(abs(x*7))%5],.9)
for k,x,y,l,r,rt in(('orang',-1.35,.1,'down','wave',12),('bear',1.35,.1,'up','up',-12),('tapir',-1.02,-.95,'up','up',6),('hornbill',1.02,-.95,'up','down',-6),('tiger',-.42,-1.75,'down','wave',2),('kancil',.48,-1.75,'up','up',-2)):make(k,l,r,True,(x,y,.11),rt,1.05)
key((0,0,.8),1.1);camera((0,-8.6,2.1),(0,0,1.85),47)
