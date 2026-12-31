
def WIDE():
    for x,c,r,v in((-4.6,'#ffc21e',22,3),(4.6,'#5a7bff',-22,4)):stall((x,3.0,0),r,c,2.2,v)
    for i in(-1,1):string((i*3,1.6,2.35),(i*6.5,1.2,2.7),.3,5,.15,seed=5+i)
    lantern((-2.5,.6,1.9),.2,LC[0],.6);lantern((2.6,.7,2.0),.2,LC[2],.6)
    key((0,0,.7),1.05);camera((0,-5.6,1.15),(0,0,.42),38,2.6,(0,-.2,.7))
sky('#1b1550','#6a2a8a','#ff6a4a',.8);ground('#3a2560');hills();stage(1.9,1.2,0,'#7a4fc0','#ff3b2f')
durian((0,.75,1.12),.78,(0,0,0),av=False);cyl(mat('#ffbf1f',.2,metal=.6,coat=.4),.42,.5,.24,(0,.7,1.98),bev=.03)
for i in range(7):a=i*.898;sph(mat('#ffbf1f',.2,metal=.6),(.46*math.cos(a),.7+.46*math.sin(a),2.16),(.09,.09,.16));sph(mat('#ff3b2f',.2,e=1),(.5*math.cos(a+.45),.7+.5*math.sin(a+.45),1.98),.06)
make('tiger','up','down',True,(-.95,-.6,.11),35,.78);make('hornbill','down','up',True,(.95,-.6,.11),-35,.78);WIDE()