
def WIDE():
    for x,c,r,v in((-4.6,'#ffc21e',22,3),(4.6,'#5a7bff',-22,4)):stall((x,3.0,0),r,c,2.2,v)
    for i in(-1,1):string((i*3,1.6,2.35),(i*6.5,1.2,2.7),.3,5,.15,seed=5+i)
    lantern((-2.5,.6,1.9),.2,LC[0],.6);lantern((2.6,.7,2.0),.2,LC[2],.6)
    key((0,0,.7),1.05);camera((0,-5.6,1.15),(0,0,.42),38,2.6,(0,-.2,.7))
mini(st=False);make('tiger','down','down',False,(0,1.3,.1),180,2.0);make('tapir','up','wave',False,(-.72,-.4,.11),8,.95,-6);make('kancil','wave','up',False,(.72,-.4,.11),-8,.95,8);WIDE()