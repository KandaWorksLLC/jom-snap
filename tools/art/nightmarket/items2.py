import sys;sys.path.insert(0,'/tmp/pm')
from props import *
import time
V=lambda c,r=.38,**k:mat(c,r,**{'coat':.35,'sss':.08,**k})
def ang(e,y=-.86,z=.1,s=1,x=.27,mouth=True,brow='#3a2415',mad=True):
    for q in(-1,1):
        sph(mat('#ffffff',.3),(q*x*s,y+.03,z),(.2*s,.11*s,.23*s),e);sph(mat('#1a1410',.1,coat=1),((q*x-q*.03)*s,y-.065*s,z-.02*s),(.105*s,.06*s,.13*s),e);sph(mat('#ffffff',.3,e=1),((q*x-q*.03-.03)*s,y-.12*s,z+.03*s),.032*s,e)
        if mad:curve(mat(brow,.5),[(q*(x+.2)*s,y+.0*s,z+.35*s),(q*(x+.01)*s,y-.07*s,z+.26*s),(q*(x-.17)*s,y-.08*s,z+.15*s)],.045*s,e)
    if mouth:
        if mad:curve(mat(brow,.5),[(-.17*s,y-.03*s,z-.38*s),(-.08*s,y-.07*s,z-.31*s),(.08*s,y-.07*s,z-.31*s),(.17*s,y-.03*s,z-.38*s)],.03*s,e)
        else:obj(_mouth(),(0,y-.02*s,z-.22*s),(0,0,0),(.16*s,.09*s,.15*s),e)
def blob(n,parts,c,lo=(-1.2,-1.2,-1.2),hi=(1.2,1.2,1.2),res=.03,m=None): return obj(sculpt(n,[(k,f) for k,f in parts],c if callable(c) else (lambda v:P0(v,c)),lo,hi,res,m or mat('#ffffff',.42,sss=.1,coat=.3,attr=True)))
def leaf(e,p,rot,s=(.12,.3,.03),c='#3fae4a'): sph(V(c),p,s,e,rot)
def Durian(): durian((0,0,0),1,av=False)
def _tint(name,c1,c2):
    durian((0,0,0),1,av=False);me=_mc['dur'];v=np.array([x.co[:] for x in me.vertices]);d=np.clip((np.linalg.norm(v,axis=1)-.82)/.3,0,1)[:,None];c=srgb(c1)*(1-d)+srgb(c2)*d;me.color_attributes['Col'].data.foreach_set('color',np.c_[c,np.ones(len(c))].astype(np.float32).ravel())
def DurianRed(): _tint('r','#b3261c','#ff7a4a')
def Rambutan():
    e=empty((0,0,0));sph(V('#d81f2c'),(0,0,0),(.82,.8,.86),e);N=150;m=V('#ff5a4a');m2=V('#a8d13a')
    for i in range(N):
        z=1-2*(i+.5)/N;a=i*2.39996;q=math.sqrt(1-z*z);n=Vector((q*math.cos(a),q*math.sin(a),z))
        if n.y<-.6 and abs(n.x)<.6 and abs(n.z)<.5:continue
        curve(m if i%3 else m2,[tuple(n*.78),tuple(n*.98+Vector((0,0,-.02))),tuple(n*1.14+Vector((0,0,-.12)))],.032,e,res=3)
    cyl(V('#6b4a2a'),.07,.09,.3,(0,0,.98),(6,0,0),.02,e);leaf(e,(.26,0,1.02),(0,-20,90),(.12,.3,.03));ang(e,-.80)
def Mangosteen():
    e=empty();sph(V('#5a1f5e',.3),(0,0,0),(.98,.95,.9),e)
    for i in range(4):a=i*1.571+.4;sph(V('#7cc24a'),(.36*math.cos(a),.36*math.sin(a),.80),(.36,.36,.09),e,(-24*math.sin(a),24*math.cos(a),0))
    cyl(V('#5b8a35'),.09,.12,.3,(0,0,.98),(0,0,0),.03,e);ang(e,-.92,brow='#2a0c2c')
def Chili(c='#f0201a'):
    f=lambda p:smin(smin(smin(cap(p,(-.05,0,.75),(-.1,0,.25),.42,.42),cap(p,(-.1,0,.25),(0,0,-.35),.42,.3),.1),cap(p,(0,0,-.35),(.34,0,-.85),.3,.14),.1),cap(p,(.34,0,-.85),(.72,0,-1.05),.14,.04),.05)
    o=blob('ch',[(0,f)],c,(-.7,-.6,-1.3),(1,.6,1.4),.03,mat('#ffffff',.2,coat=.9,sss=.08,attr=True));e=empty();o.parent=e
    sph(V('#4fae3a'),(-.05,0,1.05),(.36,.36,.17),e);curve(V('#3f9a30'),[(-.05,0,1.1),(-.02,0,1.35),(.16,0,1.55)],.075,e);ang(e,-.40,.42,.72)
def ChiliGreen(): Chili('#58b82c')
def Pineapple(face=True):
    e=empty();sph(V('#f5a81c'),(0,0,-.15),(.76,.74,.92),e);N=120
    for i in range(N):
        z=1-2*(i+.5)/N;a=i*2.39996;q=math.sqrt(1-z*z);n=Vector((q*math.cos(a),q*math.sin(a),z))
        if n.y<-.6 and abs(n.x)<.62 and abs(n.z)<.5:continue
        s=sph(V('#ffc63a' if i%2 else '#e88f14'),(n.x*.76,n.y*.74,n.z*.92-.15),(.115,.115,.06),e);s.rotation_euler=n.to_track_quat('Z','Y').to_euler()
    for k,(n,t,L) in enumerate(((7,38,.55),(6,22,.7),(4,8,.8))):
        for i in range(n):a=i*6.283/n+k*.5;leaf(e,(.32*math.sin(math.radians(t))*math.cos(a)*1.3,.32*math.sin(math.radians(t))*math.sin(a)*1.3,.88+L*.45),(-t*math.sin(a),t*math.cos(a),0),(.13,.07,L*.62),['#3fae4a','#2f9340','#58c45a'][k])
    ang(e,-.75,-.08,.9)
def Coconut(face=True):
    e=empty();sph(V('#7a4a26',.7),(0,0,0),(.98,.95,.96),e);rr=random.Random(2)
    for i in range(110):
        z=1-2*(i+.5)/110;a=i*2.39996;q=math.sqrt(1-z*z);n=Vector((q*math.cos(a),q*math.sin(a),z));t=Vector((-n.y,n.x,rr.uniform(-.4,.4))).normalized()*.18
        if n.y<-.6 and abs(n.x)<.6 and abs(n.z)<.5:continue
        curve(mat(['#9a6236','#653b1c','#b07a48'][i%3],.8),[tuple(n*.95-t*.9),tuple(n*1.0),tuple(n*.95+t*.9)],.022,e,res=3)
    if face:ang(e,-.92)
def Firecracker():
    e=empty((0,0,0),(0,14,0));r=V('#e81f1f');g=V('#ffc21e',.25,metal=.4)
    cyl(r,.56,.56,1.6,(0,0,-.05),(0,0,0),.12,e)
    for z in(.62,-.72):cyl(g,.585,.585,.17,(0,0,z),(0,0,0),.04,e)
    curve(mat('#f4e6c8',.7),[(0,0,.7),(.04,0,1.0),(.2,0,1.2)],.045,e)
    for i in range(8):a=i*.785;curve(mat('#ffb01e',.4,e=2),[(.24+.08*math.cos(a),0,1.26+.08*math.sin(a)),(.24+.26*math.cos(a),0,1.26+.26*math.sin(a))],.035,e)
    sph(mat('#fff1a8',.3,e=3),(.24,0,1.26),.11,e);ang(e,-.55,.05,.82)
def Gasing():
    e=empty((0,0,0),(0,-12,0));cyl(V('#c9762e'),.95,.6,.3,(0,0,.28),(0,0,0),.08,e);cyl(V('#f0b04a'),.35,.98,.62,(0,0,-.12),(0,0,0),.08,e);cyl(V('#e8302a'),.985,.985,.12,(0,0,.17),(0,0,0),.03,e);cyl(V('#8a4a1c'),.16,.13,.42,(0,0,.6),(0,0,0),.05,e);sph(V('#8a4a1c'),(0,0,.84),.17,e)
    cyl(mat('#d8d8e4',.2,metal=.9),.0,.12,.5,(0,0,-.66),(180,0,0),.01,e) ;ang(e,-.93,.02,.75,mouth=False)
def Bomb():
    e=empty();sph(V('#2b2d4a',.2,coat=.9),(0,0,0),.98,e);cyl(V('#4a4d70',.3),.3,.34,.24,(.28,0,.95),(0,16,0),.05,e);curve(mat('#f0d8a0',.8),[(.33,0,1.05),(.42,0,1.3),(.66,0,1.38)],.055,e)
    for i in range(8):a=i*.785;curve(mat('#ffb01e',.4,e=2),[(.72+.1*math.cos(a),0,1.42+.1*math.sin(a)),(.72+.3*math.cos(a),0,1.42+.3*math.sin(a))],.04,e)
    sph(mat('#fff1a8',.3,e=3),(.72,0,1.42),.13,e);ang(e,-.95,brow='#ff6a3a')
def StormCloud():
    e=empty();c=blob('cl',[(0,lambda p:ell(p,(0,0,0),(.8,.6,.62))),(.12,lambda p:ell(p,(-.75,0,-.12),(.48,.42,.42))),(.12,lambda p:ell(p,(.75,0,-.1),(.52,.45,.45))),(.12,lambda p:ell(p,(-.3,0,.42),(.5,.42,.42))),(.12,lambda p:ell(p,(.36,0,.36),(.44,.42,.4)))],'#6a74b8',(-1.4,-.8,-.8),(1.4,.8,1.0));c.parent=e
    for x in(-.6,.6):
        pts=[(x,0,-.5),(x-.17,0,-.86),(x+.05,0,-.86),(x-.12,0,-1.28)];
        for a,b in zip(pts,pts[1:]):curve(mat('#ffd21e',.3,e=1),[a,b],.075,e)
    ang(e,-.60,.08,.95,brow='#20264f')
def Meteor():
    e=empty();rr=random.Random(3);blob('mt',[(0,lambda p:ell(p,(0,0,0),(.86,.84,.82)))]+[(.1,lambda p,c=(rr.uniform(-.6,.6),rr.uniform(-.1,.5),rr.uniform(-.6,.6)):ell(p,c,(.42,.42,.42))) for _ in range(5)],'#8a5a6e').parent=e
    for x,y,z,s in((.55,-.62,.5,.16),(-.62,-.6,-.35,.14),(.35,-.7,-.58,.12)):sph(V('#66405a'),(x,y,z),(s,s*.5,s),e)
    for i,(x,z,s,c) in enumerate(((.72,.72,.5,'#ff8a1e'),(1.05,1.05,.36,'#ffb52e'),(1.35,1.32,.2,'#ffe07a'),(.3,1.0,.3,'#ff6a1e'),(1.0,.3,.3,'#ff6a1e'))):sph(mat(c,.4,e=.8),(x,.25,z),s,e)
    ang(e,-.88)
def Crab():
    e=empty();r=V('#f0452a');sph(r,(0,0,0),(.95,.6,.62),e)
    for q in(-1,1):
        curve(r,[(q*.8,-.1,.1),(q*1.15,-.2,.4),(q*1.05,-.25,.75)],.11,e);sph(r,(q*1.05,-.28,.98),(.32,.22,.34),e);sph(mat('#7a1a10',.5),(q*1.02,-.46,1.16),(.06,.12,.22),e)
        for k in range(3):curve(r,[(q*.7,0,-.3-k*.05),(q*(1.1-k*.12),-.05,-.42-k*.08),(q*(1.22-k*.2),-.05,-.75-k*.05)],.07,e)
    ang(e,-.60,.14,.9)
def _ghost(c,c2):
    e=empty()
    f=lambda p:np.maximum(smin(ell(p,(0,0,.25),(.8,.7,.85)),cap(p,(0,0,.1),(0,0,-.75),.76,.86),.1),-(p[...,2]+.86+.13*np.cos(np.arctan2(p[...,1],p[...,0])*7)))
    blob('gh',[(0,f)]+[(.08,lambda p,q=q:cap(p,(q*.65,-.1,0),(q*1.02,-.3,.28),.17)) for q in(-1,1)],lambda v:P0(v,c),(-1.3,-1.2,-1.1),(1.3,1.2,1.2)).parent=e
    for q in(-1,1):sph(mat('#1a1430',.1,coat=1),(q*.26,-.66,.38),(.13,.08,.19),e);sph(mat('#ffffff',.3,e=1),(q*.26-.04,-.745,.45),.045,e);sph(mat(c2,.6),(q*.48,-.62,.12),(.12,.05,.07),e)
    obj(_mouth(),(0,-.72,.08),(0,0,0),(.2,.1,.24),e);return e
def Ghost(): _ghost('#f2f4ff','#ff9ac0')
def GhostPurple(): _ghost('#a98bf0','#ff8ad0')
def GhostGreen(): _ghost('#8fe08a','#ffb46a')
def crown(e,z,r=.5):
    g=mat('#ffbf1f',.2,metal=.6,coat=.4);cyl(g,r*.92,r*1.08,r*.5,(0,0,z),bev=.03,parent=e)
    for i in range(7):a=i*.898;sph(g,(r*math.cos(a),r*math.sin(a),z+r*.38),(r*.19,r*.19,r*.34),e);sph(mat(['#ff3b2f','#1e9bff'][i%2],.2,e=.6),(r*1.07*math.cos(a+.45),r*1.07*math.sin(a+.45),z),r*.13,e)
def BossDurian(): e=durian((0,0,0),1,av=False);crown(e,1.18)
def BossChili(): Chili();crown(empty((-.05,0,0)),1.2,.42)
def BossCloud(): StormCloud();crown(empty((0,0,0)),.92,.42)
def BossGhost(): crown(_ghost('#b9a2ff','#ff8ad0'),1.12)
def BossDragon():
    _tint('d','#3a1f8a','#c26aff');e=empty();crown(e,1.18)
    for q in(-1,1):curve(V('#ffc21e'),[(q*.75,0,.7),(q*1.15,0,1.0),(q*1.1,0,1.5)],.13,e)
def Potato():
    e=empty();f=lambda p:smin(ell(p,(-.15,0,.05),(.8,.68,.78)),ell(p,(.22,0,-.12),(.80,.68,.72)),.1)
    def pp(v):
        c=P0(v,'#d58a45')
        for a in((-.6,-.45,.4),(.55,-.5,.32),(.75,-.35,-.25),(-.72,-.4,-.25),(0,-.5,.6)):c=put(c,ell(v,a,(.08,.18,.05)),'#9a5a26',.02)
        return c
    blob('po',[(0,f)],pp).parent=e
    for x,q,c in((-.36,.42,'#ff7a1a'),(0,.6,'#ff4a1a'),(.38,.4,'#ffb52e')):sph(mat(c,.4,e=.6),(x,.15,.72+q*.5),(q*.42,.14,q),e)
    ang(e,-.70,.08,1,mad=False)
def Takraw(c1='#e8b04a',c2='#c98524'):
    e=empty();sph(mat('#5a3514',.8),(0,0,0),.88,e);n=0
    for ax in((0,0),(60,0),(120,0),(60,60),(60,-60),(90,90)):
        for o in(-.13,0,.13):
            t=torus(V([c1,c2,c1][int((o+.13)/.13+.5)],.5),math.sqrt(max(.1,.95**2-o*o)),.068,(0,0,0),(ax[0],0,ax[1]),e);t.location=Matrix.Rotation(math.radians(ax[1]),3,'Z')@Matrix.Rotation(math.radians(ax[0]),3,'X')@Vector((0,0,o))
def TakrawRed(): Takraw('#ff5a48','#c92a22')
def TakrawBlue(): Takraw('#4aa8ff','#1f6fd0')
def Soccer(): ball((0,0,0),1)
def IceBall():
    e=empty();sph(mat('#d6f1ff',.15,coat=.9,sss=.3),(0,0,0),.95,e)
    for i in range(3):
        a=i*1.047;curve(mat('#6fc4ff',.3,e=.4),[(-.6*math.cos(a),-1.0,-.6*math.sin(a)),(0,-1.02,0),(.6*math.cos(a),-1.0,.6*math.sin(a))],.06,e)
        for q in(-1,1):
            for d in(-.5,.5):curve(mat('#6fc4ff',.3,e=.4),[(q*.34*math.cos(a),-1.02,q*.34*math.sin(a)),(q*.52*math.cos(a+d*.7),-1.0,q*.52*math.sin(a+d*.7))],.045,e)
def Orange():
    e=empty();sph(V('#ff8a12'),(0,0,0),(1,1,.95),e);cyl(V('#5b8a35'),.07,.1,.2,(0,0,1.0),(0,0,0),.02,e);leaf(e,(.3,0,1.05),(0,-15,80),(.15,.36,.04))
def Mango():
    e=empty((0,0,0),(0,-24,0));blob('mg',[(0,lambda p:ell(p,(0,0,.1),(.8,.72,.85))),(.2,lambda p:ell(p,(.18,0,-.4),(.58,.5,.6)))],lambda v:put(P0(v,'#ffc22e'),ell(v,(-.5,-.3,.7),(.7,.8,.6)),'#ff7a3a',.4)).parent=e;cyl(V('#6b4a2a'),.06,.08,.24,(0,0,1.0),(0,0,0),.02,e);leaf(e,(.3,0,1.08),(0,-15,80),(.15,.36,.04))
def Moon():
    e=empty();sph(V('#ffe9a8'),(0,0,0),.98,e)
    for x,z,s in((.4,.42,.24),(-.42,.2,.18),(.1,-.45,.28),(-.5,-.5,.13),(.68,-.15,.13)):sph(V('#f0cf7a'),(x,-math.sqrt(max(.05,.93-x*x-z*z)),z),(s,s*.45,s),e)
def Coin():
    e=empty((0,0,0),(0,0,14));g=mat('#ffbf1f',.2,metal=.55,coat=.6);cyl(g,.98,.98,.26,(0,0,0),(90,0,0),.07,e);cyl(mat('#ffd75a',.25,metal=.4,coat=.5),.78,.78,.3,(0,0,0),(90,0,0),.05,e);star((0,-.14,0),.5,'#ffa50f',glow=.2).parent=e
def Gem():
    import bmesh
    e=empty((0,0,0),(6,0,12));bm=bmesh.new();n=8;P=[(.62,.62),(1.0,.22),(.0,-1.0)];R=[[bm.verts.new((r*math.cos((i+.5*(k==1))*6.2832/n),r*math.sin((i+.5*(k==1))*6.2832/n),z)) for i in range(n)] for k,(r,z) in enumerate(P[:2])];b=bm.verts.new((0,0,-1.0))
    bm.faces.new(R[0]);
    for i in range(n):bm.faces.new((R[0][i],R[0][(i+1)%n],R[1][i]));bm.faces.new((R[0][(i+1)%n],R[1][(i+1)%n],R[1][i]));bm.faces.new((R[1][i],R[1][(i+1)%n],b))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces);me=bpy.data.meshes.new('gem');bm.to_mesh(me);bm.free();me.materials.append(mat('#2ee0ee',.12,coat=1,e=.45,metal=.2));obj(me,parent=e)
def Star(): star((0,0,0),1,'#ffc21e',glow=.9)
def Heart():
    f=lambda p:np.linalg.norm(p/np.array((1,.62,1)),axis=-1)*0+( (lambda x,z,y:np.sqrt((x*1.05)**2+(1.15*(z+.12)-.68*np.sqrt(np.abs(x)+.02))**2+(y*1.75)**2)-.82)(p[...,0],p[...,2],p[...,1]))
    blob('ht',[(0,f)],'#ff3b6a',(-1.2,-.8,-1.3),(1.2,.8,1.4),.03,mat('#ffffff',.2,coat=.9,sss=.1,attr=True))
def Lantern(): lantern((0,0,0),1,'#ff2a1c',.45)
def Crate():
    e=empty((0,0,0),(10,0,24));w=V('#d99a55',.6);d=V('#a8683a',.6);box(w,1.5,1.5,1.5,(0,0,0),bev=.05,parent=e)
    for a in(-1,1):
        for b in(-1,1):
            box(d,.22,.22,1.62,(a*.72,b*.72,0),bev=.04,parent=e);box(d,1.62,.22,.22,(0,a*.72,b*.72),bev=.04,parent=e);box(d,.22,1.62,.22,(a*.72,0,b*.72),bev=.04,parent=e)
    box(d,1.6,.08,.2,(0,-.76,0),(0,40,0),.03,e);box(d,.08,1.6,.2,(.76,0,0),(40,0,0),.03,e)
def Drum():
    e=empty((0,0,0),(16,0,0));cyl(V('#c4402e'),.9,.9,1.3,(0,0,0),bev=.05,parent=e);cyl(V('#fff0d6',.6),.92,.92,.12,(0,0,.68),bev=.04,parent=e)
    for z in(.55,-.62):torus(V('#ffc21e',.25,metal=.4),.92,.075,(0,0,z),(0,0,0),e)
    for i in range(12):a=i*.5236;b=a+.2618;curve(V('#fff0d6'),[(.95*math.cos(a),.95*math.sin(a),.52),(.95*math.cos(b),.95*math.sin(b),-.58)],.03,e);curve(V('#fff0d6'),[(.95*math.cos(b),.95*math.sin(b),-.58),(.95*math.cos(a+.5236),.95*math.sin(a+.5236),.52)],.03,e)
def GiftBox():
    e=empty((0,0,0),(10,0,24));box(V('#2f9bff'),1.5,1.5,1.3,(0,0,-.1),bev=.07,parent=e);box(V('#57b2ff'),1.66,1.66,.34,(0,0,.6),bev=.06,parent=e);r=V('#ffd21e');box(r,.3,1.7,1.72,(0,0,-.02),bev=.03,parent=e);box(r,1.7,.3,1.72,(0,0,-.02),bev=.03,parent=e)
    for q in(-1,1):t=torus(r,.26,.09,(q*.28,0,.98),(90,0,0),e);t.rotation_euler=(math.radians(90),math.radians(q*24),0)
def IceBlock():
    e=empty((0,0,0),(10,0,24));box(mat('#9fdcff',.08,coat=1,sss=.35,e=.12),1.6,1.6,1.6,(0,0,0),bev=.16,parent=e)
    for x,z,l in((-.4,.4,.5),(-.15,.5,.3)):curve(mat('#ffffff',.2,e=.8),[(x,-.81,z),(x-l*.5,-.81,z-l*.6)],.045,e)
def Speaker():
    e=empty((0,0,0),(8,0,16));box(V('#3b2f7a'),1.4,1.2,1.9,(0,0,0),bev=.12,parent=e)
    for z,r,c in((-.35,.52,'#ff4d8a'),(.52,.3,'#ffc21e')):cyl(V('#1c1840'),r,r,.12,(0,-.6,z),(90,0,0),.04,e);cyl(V(c),r*.72,r*.5,.14,(0,-.64,z),(90,0,0),.05,e);sph(V('#fff0d6'),(0,-.7,z),(r*.3,.08,r*.3),e)
def Target():
    e=empty((0,0,0),(0,0,10))
    for i,(r,c) in enumerate(((1,'#f2201a'),(.76,'#ffffff'),(.52,'#f2201a'),(.28,'#ffd21e'))):cyl(V(c),r,r,.2+i*.07,(0,0,0),(90,0,0),.04,e)
def _balloon(c):
    e=empty();sph(mat(c,.12,coat=1,sss=.2),(0,0,.05),(.92,.9,1.0),e);cyl(mat(c,.3),.02,.14,.2,(0,0,-1.03),bev=.02,parent=e);sph(mat('#ffffff',.2,e=.8),(-.36,-.80,.45),(.12,.05,.2),e,(0,24,0))
def BalloonRed(): _balloon('#ff3d5a')
def BalloonBlue(): _balloon('#2f9bff')
def Ink():
    e=empty();sph(mat('#15162e',.08,coat=1),(0,0,0),.94,e);ang(e,-.90,brow='#ff5a4a')
def Trophy(): trophy((0,0,0),1)
def Camera(): camera_toy((0,0,0),1,14)
def _an(k,l='up',r='up',o=True,rot=0,tilt=0): make(k,l,r,o,(0,0,0),rot,1,tilt)
A=dict(Tiger='tiger',Tapir='tapir',Hornbill='hornbill',Orangutan='orang',Mousedeer='kancil',SunBear='bear')
for n,k in A.items():
    globals()['Pal'+n]=lambda k=k:_an(k,rot=-8);globals()['Face'+n]=lambda k=k:_an(k,'down','down',True,-8)
    globals()['Watch'+n]=lambda k=k:_an(k,'out','out',False);globals()['Watch'+n+'Back']=lambda k=k:_an(k,'up','out',False,180)
for i,(k,n) in enumerate((('bear','SunBear'),('tapir','Tapir'),('orang','Orangutan'),('hornbill','Hornbill'),('tiger','Tiger'))):
    globals()['Pull'+n]=lambda k=k:_an(k,'hug','fwd',True,-58,18)

def _grp(L):
    es=[]
    for k,l,r,x,y,rt,s in L:
        b=set(bpy.data.objects);make(k,l,r,True,(x,y,0),rt,s)
def ActUp():_grp([('tiger','up','up',0,0,0,1.2)])
def ActHand():_grp([('kancil','down','up',0,0,0,1.2)])
def ActPair():_grp([('orang','up','down',-.42,0,6,1.1),('tapir','up','down',.42,0,-6,1.1)])
def ActTeam():_grp([('bear','up','up',0,.25,0,1.15),('kancil','up','wave',-.55,-.1,8,1),('hornbill','wave','up',.55,-.1,-8,1)])
def ActDance():_grp([('orang','wave','up',0,0,-6,1.2)])
def ActStep():_grp([('bear','out','out',0,0,-14,1.2)])
KEEP=set('Tiger Tapir Orangutan Hornbill SunBear'.split())
def go(n,px=640,spp=20):
    import pm,cast
    for d in(pm.M,pm._c,cast._mm,cast._mc):d.clear()
    reset();sky('#dfe4ff','#fff0e2','#ffe2cc',.42);globals()[n]();bpy.context.view_layer.update()
    pts=np.array([tuple(o.matrix_world@Vector(b)) for o in bpy.data.objects if o.type in('MESH','CURVE') for b in o.bound_box]);c=(pts.min(0)+pts.max(0))/2;face=n.startswith('Face')
    if face:c=np.array((0,0,.72))
    R=float(np.abs(pts-c).max());k=max(.5,R);light('AREA',(-3*k,-5*k,4.5*k),tuple(c),300*k*k,'#fff4e8',2.5*k);light('AREA',(4*k,-3*k,2*k),tuple(c),90*k*k,'#d6dcff',2.5*k);light('AREA',(1*k,4*k,4*k),tuple(c),260*k*k,'#ffc6e0',2.5*k)
    cam=camera(tuple(c+np.array((0,-9*k,1.3*k))),tuple(c),20);cam.data.type='ORTHO';cam.data.sensor_fit='AUTO';cam.data.ortho_scale=(.86 if face else 2.35*R)
    render(f'/tmp/pm/i/{n}.png',px,px,spp,True,'neutral',0)
if __name__=='__main__':
    for n in sys.argv[2:]:
        try:go(n,int(sys.argv[1]),8 if int(sys.argv[1])<300 else 24)
        except Exception as e:import traceback;print(n,'FAIL',repr(e),traceback.extract_tb(e.__traceback__)[-1][:3])
