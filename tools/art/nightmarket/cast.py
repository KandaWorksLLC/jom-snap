from pm import *
import sys
RES=.0075
_low=False
def eyes(par,x,y,z,r=.052,tilt=8,rim=0):
    k=mat('#120d12',.08,coat=1);w=mat('#ffffff',.3,e=1.2)
    for s in(-1,1):
        if rim:sph(mat('#ffffff',.4,e=.15),(s*x,y+.012,z),(r*1.28,r*.55,r*1.5),par,(0,0,s*tilt))
        sph(k,(s*x,y,z),(r,r*.55,r*1.22),par,(0,0,s*tilt));sph(w,(s*x-r*.28,y-r*.5,z+r*.5),r*.3,par);sph(w,(s*x+r*.3,y-r*.5,z-r*.42),r*.15,par)
_mm={}
def _mouth():
    if 'm' not in _mm:
        def f(p):return np.maximum(np.maximum(ell(p,(0,0,0),(.95,.5,1.0)),p[...,2]-.02-.12*p[...,0]**2*1.5),-1e9)
        def pt(v):return put(P0(v,'#7a1f2b'),ell(v,(0,-.3,-.85),(.62,.6,.45)),'#ff7488',.05)
        _mm['m']=sculpt('mouth',[(0,f)],pt,(-1.1,-.65,-1.1),(1.1,.65,.3),.04,mat('#ffffff',.35,attr=True))
    return _mm['m']
def smile(par,y,z,w=.05,open_=False,c='#5a1f1f'):
    if open_:
        me=_mouth();obj(me,(0,y+.004,z+.012),(-8,0,0),(w*1.15,w*1.15,w*1.15),par)
    else: curve(mat(c,.5),[(-w,y+.012,z+.012),(-w*.5,y-.004,z-.018),(w*.5,y-.004,z-.018),(w,y+.012,z+.012)],.0075,par)
ARM={'up':((.44,-.08,.70),),'wave':((.47,-.06,.62),),'down':((.27,-.09,.2),),'hug':((.10,-.27,.36),),'out':((.45,-.05,.42),),'fwd':((.16,-.36,.40),)}
def arms(l,r,thick=.062):
    L=[]
    for s,n in((-1,l),(1,r)):
        h=ARM[n][0] if isinstance(n,str) else n
        a=np.array((s*.17,0,.40));b=np.array((s*h[0],h[1],h[2]));m=(a+b)/2+np.array((s*.035,.0,-.02))
        L+=[(.05,lambda p,a=a,m=m:cap(p,a,m,thick,thick*.98)),(.03,lambda p,m=m,b=b:cap(p,m,b,thick*.98,thick*1.22))]
    return L
def body(l,r,fat=1,thick=.062):
    return [(0,lambda p:ell(p,(0,0,.27),(.215*fat,.19*fat,.26))),(.10,lambda p:ell(p,(0,-.005,.70),(.325,.275,.265)))]+arms(l,r,thick)+[(.05,lambda p,s=s:ell(p,(s*.115,-.035,.055),(.095,.135,.066))) for s in(-1,1)]
def P0(v,c): return np.tile(srgb(c),(len(v),1))
def put(c,mask,col,soft=.009):
    a=np.clip(.5-mask/soft,0,1)[:,None];return c*(1-a)+srgb(col)*a
BB=((-.62,-.5,-.03),(.62,.5,1.3))
_mc={}
def make(kind,l='down',r='down',open_=False,loc=(0,0,0),rot=0,h=1,tilt=0,low=False):
    global RES
    RES=.018 if low else .0075
    e=empty(loc,(0,tilt,rot),h);key=(kind,l,r,low)
    f=globals()['c_'+kind];
    if key not in _mc:_mc[key]=f(l,r)
    obj(_mc[key],parent=e);globals()['f_'+kind](e,open_);return e
# ---- Malayan tiger
def c_tiger(l,r):
    P=body(l,r)+[(.03,lambda p,s=s:ell(p,(s*.225,.01,.945),(.095,.05,.095))) for s in(-1,1)]+[(.05,lambda p:ell(p,(0,-.245,.625),(.13,.075,.085)))]
    P+=[(.02,lambda p:cap(p,(.05,.17,.16),(.2,.32,.2),.042)),(.03,lambda p:cap(p,(.2,.32,.2),(.27,.33,.42),.042,.046))]
    def paint(v):
        c=P0(v,'#ff8a1c');x,y,z=v.T;ax=np.abs(x)
        c=put(c,ell(v,(0,-.25,.60),(.17,.13,.12)),'#fff4e6');c=put(c,ell(v,(0,-.2,.26),(.145,.14,.2)),'#fff4e6')
        for s in(-1,1):c=put(c,ell(v,(s*.13,-.26,.81),(.062,.09,.038)),'#fff4e6');c=put(c,ell(v,(s*.225,-.05,.95),(.058,.05,.06)),'#ffd9c2');c=put(c,ell(v,(s*.215,-.235,.64),(.055,.09,.036)),'#ff8f8f',.05)
        K='#2a1712'
        c=put(c,np.where(z>.86,np.maximum(np.abs(x)-.022*np.clip((1.02-z)*8,.2,1),y+.40),1),K)
        for a,zz,L in((.085,.90,.055),):
            c=put(c,np.maximum(np.abs(ax-a-(z-.9)*.25)-.014,np.abs(z-.925)-L),K)
        for zz in(.66,.745):c=put(c,np.maximum(np.abs(z-zz-(ax-.3)*.35)-.017*np.clip((ax-.215)*14,0,1),.215-ax),K)
        for zz in(.18,.28,.37):c=put(c,np.where((z<.45)&(ax<.24),np.maximum(np.abs(z-zz-(ax-.2)*.3)-.016*np.clip((ax-.12)*12,0,1),.125-ax),1),K)
        q=np.sqrt((ax-.17)**2+(z-.40)**2+y*y)
        for d in(.17,.25):c=put(c,np.where(ax>.2,np.abs(q-d)-.015,1)if True else 1,K)
        c=put(c,np.where((y>.24)&(z>.3),np.abs(((z-.3)%.075)-.03)-.013,1),K);return c
    return sculpt('tiger',P,paint,*BB,RES)
def f_tiger(e,o):
    eyes(e,.125,-.262,.725);sph(mat('#e8506a',.25,coat=.6),(0,-.325,.668),(.034,.022,.024),e);smile(e,-.318,.618,.045,o)
# ---- Malayan tapir
def c_tapir(l,r):
    P=body(l,r,1.06)+[(.03,lambda p,s=s:ell(p,(s*.22,.02,.945),(.07,.042,.09),(0,s*18,0))) for s in(-1,1)]+[(.09,lambda p:cap(p,(0,-.22,.66),(0,-.36,.60),.095,.07)),(.05,lambda p:cap(p,(0,-.36,.60),(0,-.40,.52),.066,.058))]
    def paint(v):
        x,y,z=v.T;c=P0(v,'#34323f');b=np.maximum(ell(v,(0,.02,.26),(.30,.30,.185)),0*x-1);arm=np.abs(x)-.235
        c=put(c,np.maximum(b,arm),'#f6f1ea',.02)
        for s in(-1,1):c=put(c,(.985-z)+.0*x,'#f6f1ea',.02);c=put(c,ell(v,(s*.21,-.235,.655),(.05,.09,.034)),'#e07b95',.05)
        return c
    return sculpt('tapir',P,paint,*BB,RES)
def f_tapir(e,o):
    eyes(e,.135,-.258,.755,.048,rim=1)
    for s in(-1,1):sph(mat('#17151d',.4),(s*.026,-.448,.525),(.012,.012,.016),e)
    smile(e,-.268,.565,.05,o,'#f6d8dc')
# ---- rhinoceros hornbill
def c_hornbill(l,r):
    P=body(l,r,1.04,.07)+[(.03,lambda p,i=i:cap(p,(i*.03,.02,.95),(i*.085,.07,1.05),.028,.014)) for i in(-1,0,1)]+[(.04,lambda p:ell(p,(0,.24,.16),(.12,.16,.045),(30,0,0)))]
    def paint(v):
        x,y,z=v.T;c=P0(v,'#2d3350');c=put(c,ell(v,(0,-.16,.24),(.17,.16,.2)),'#fffaf0')
        for s in(-1,1):c=put(c,ell(v,(s*.12,-.25,.745),(.105,.13,.105)),'#fffaf0')
        c=put(c,np.where(np.abs(x)<.3,z-.10,1),'#ff9a2e',.02)
        c=put(c,np.where(y>.3,np.abs(y-.36)-.02,1),'#fffaf0')
        for s in(-1,1):c=put(c,ell(v,(s*.23,-.215,.64),(.045,.08,.034)),'#ff8f8f',.05)
        return c
    return sculpt('hornbill',P,paint,*BB,RES)
def f_hornbill(e,o):
    eyes(e,.13,-.268,.755,.05)
    if 'beak' not in _mc:
        B=[(0,lambda p:cap(p,(0,-.24,.665),(0,-.42,.63),.072,.05)),(.05,lambda p:cap(p,(0,-.42,.63),(0,-.51,.565),.05,.018)),(.02,lambda p:cap(p,(0,-.25,.755),(0,-.38,.76),.042,.045)),(.03,lambda p:cap(p,(0,-.38,.76),(0,-.44,.835),.045,.018))]
        def pt(v):
            y,z=v[:,1],v[:,2];c=P0(v,'#ffc21e');c=put(c,.735+(y+.3)*.1-z,'#f2402f',.02);c=put(c,np.abs(z-.632-(y+.3)*.22)-.0045,'#a8630a',.006);return c
        _mc['beak']=sculpt('beak',B,pt,(-.15,-.58,.5),(.15,-.1,.9),.008,mat('#ffffff',.25,sss=.1,coat=.6,attr=True))
    obj(_mc['beak'],parent=e)
# ---- orangutan
def c_orang(l,r):
    P=body(l,r,1.1,.07)+[(.03,lambda p,s=s:ell(p,(s*.325,.0,.70),(.05,.05,.06))) for s in(-1,1)]+[(.05,lambda p,i=i:cap(p,(i*.05,0,.93),(i*.085,-.02,1.03),.035,.012)) for i in(-1,0,1)]+[(.05,lambda p:ell(p,(0,-.225,.625),(.155,.095,.105)))]
    def paint(v):
        x,y,z=v.T;c=P0(v,'#d2521c');F='#ffcf9f'
        c=put(c,np.where(y<.02,smin(smin(ell(v,(-.1,-.22,.735),(.125,.16,.105)),ell(v,(.1,-.22,.735),(.125,.16,.105)),.03),ell(v,(0,-.27,.62),(.165,.14,.115)),.04),1),F)
        c=put(c,ell(v,(0,-.2,.25),(.13,.12,.16)),'#ec7a3c',.05)
        for s in(-1,1):c=put(c,ell(v,(s*.33,-.03,.70),(.036,.04,.042)),F);c=put(c,ell(v,(s*.19,-.25,.66),(.045,.07,.03)),'#ff9a80',.05)
        return c
    return sculpt('orang',P,paint,*BB,RES)
def f_orang(e,o):
    eyes(e,.095,-.277,.745,.047)
    for s in(-1,1):sph(mat('#a8683f',.5),(s*.02,-.322,.665),(.009,.008,.007),e)
    smile(e,-.322,.605,.062,o)
# ---- mousedeer (Sang Kancil)
def c_kancil(l,r):
    P=body(l,r,.92,.054)+[(.03,lambda p,s=s:ell(p,(s*.265,.02,.955),(.062,.035,.135),(0,s*32,0))) for s in(-1,1)]+[(.07,lambda p:cap(p,(0,-.2,.64),(0,-.31,.60),.09,.062))]+[(.03,lambda p:ell(p,(0,.2,.2),(.05,.06,.07)))]
    def paint(v):
        x,y,z=v.T;c=P0(v,'#b8713a');c=put(c,ell(v,(0,-.29,.565),(.1,.13,.06)),'#fff3e2',.02);c=put(c,ell(v,(0,-.16,.27),(.125,.13,.19)),'#fff3e2',.02)
        for s in(-1,1):
            c=put(c,ell(v,(s*.27,-.02,.955),(.04,.045,.105),(0,s*32,0)),'#ffc9b0',.02);c=put(c,ell(v,(s*.2,-.235,.64),(.05,.08,.034)),'#ff8f7a',.05)
            for a,b in((.06,.9),(.11,.86),(.04,.83)):c=put(c,ell(v,(s*a,-.2,b),(.014,.2,.014)),'#ffe3c0')
        c=put(c,np.where(np.abs(x)<.3,z-.05,1),'#4a2a1a',.02);return c
    return sculpt('kancil',P,paint,*BB,RES)
def f_kancil(e,o):
    eyes(e,.135,-.252,.725,.06);sph(mat('#3a2018',.2,coat=.7),(0,-.372,.622),(.032,.02,.022),e);smile(e,-.352,.572,.03,o)
# ---- sun bear
def c_bear(l,r):
    P=body(l,r,1.1,.068)+[(.03,lambda p,s=s:ell(p,(s*.225,.01,.93),(.075,.045,.075))) for s in(-1,1)]+[(.05,lambda p:ell(p,(0,-.245,.62),(.125,.09,.09)))]
    def paint(v):
        x,y,z=v.T;c=P0(v,'#4a3038');c=put(c,ell(v,(0,-.27,.635),(.15,.14,.115)),'#ffd59a')
        c=put(c,np.where(y<0,np.abs(np.sqrt(x*x+(z-.49)**2)-.13)-.026,1)+np.where(z>.43,1,0),'#ffb52e')
        for s in(-1,1):c=put(c,ell(v,(s*.205,-.235,.65),(.045,.08,.032)),'#e0758a',.05)
        return c
    return sculpt('bear',P,paint,*BB,RES)
def f_bear(e,o):
    eyes(e,.13,-.262,.745,.046);sph(mat('#241419',.2,coat=.7),(0,-.335,.672),(.036,.024,.026),e);smile(e,-.33,.61,.042,o)
CAST=['tiger','tapir','hornbill','orang','kancil','bear']
__all__=[k for k in dir() if not k.startswith('__')]
