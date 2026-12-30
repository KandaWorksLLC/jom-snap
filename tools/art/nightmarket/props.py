from cast import *
# ---------------- people (stand-ins for the camera picture)
POSE={
 'hips':dict(head=(0,.9),ls=(-.115,.77),rs=(.115,.77),le=(-.24,.64,-.02),re=(.24,.64,-.02),lw=(-.12,.53,.06),rw=(.12,.53,.06),lh=(-.055,.49),rh=(.055,.49),lk=(-.085,.27,.02),rk=(.085,.27,.02),la=(-.115,.045),ra=(.115,.045)),
 'stand':dict(head=(0,.9),ls=(-.115,.77),rs=(.115,.77),le=(-.17,.62),re=(.17,.62),lw=(-.165,.47,.06),rw=(.165,.47,.06),lh=(-.055,.49),rh=(.055,.49),lk=(-.07,.27,.02),rk=(.07,.27,.02),la=(-.085,.045),ra=(.085,.045)),
 'wave':dict(head=(.01,.9),ls=(-.115,.77),rs=(.115,.78),le=(-.17,.63),re=(.235,.84,.02),lw=(-.15,.49,.08),rw=(.26,1.01,.06),lh=(-.055,.49),rh=(.055,.49),lk=(-.075,.27,.02),rk=(.07,.27,.02),la=(-.1,.045),ra=(.085,.045)),
 'grab':dict(head=(-.05,.87),hrz=10,ls=(-.15,.755),rs=(.07,.79),le=(-.25,.88,.03),re=(.2,.68),lw=(-.31,1.03,.07),rw=(.3,.6,.05),lh=(-.05,.49),rh=(.06,.49),lk=(-.12,.28,.03),rk=(.12,.28,.03),la=(-.17,.05),ra=(.17,.045)),
 'lean':dict(head=(-.24,.77),hrz=28,ls=(-.25,.62),rs=(-.09,.73),le=(-.38,.55),re=(-.02,.86),lw=(-.47,.64,.06),rw=(.1,.95,.05),lh=(-.02,.44),rh=(.08,.48),lk=(-.13,.26,.05),rk=(.14,.27,.03),la=(-.13,.045),ra=(.24,.045)),
 'squat':dict(head=(0,.63,.08),ls=(-.12,.49,.05),rs=(.12,.49,.05),le=(-.25,.42,.08),re=(.25,.42,.08),lw=(-.22,.57,.16),rw=(.22,.57,.16),lh=(-.07,.25,-.06),rh=(.07,.25,-.06),lk=(-.16,.26,.13),rk=(.16,.26,.13),la=(-.14,.045),ra=(.14,.045)),
 'cheer':dict(head=(0,.91),ls=(-.115,.79),rs=(.115,.79),le=(-.23,.89),re=(.23,.89),lw=(-.22,1.07,.05),rw=(.22,1.07,.05),lh=(-.055,.5),rh=(.055,.5),lk=(-.1,.28,.03),rk=(.1,.28,.03),la=(-.13,.05),ra=(.13,.05)),
 'tug':dict(head=(-.23,.80),hrz=10,hry=22,ls=(-.24,.66,.03),rs=(-.09,.70,.07),le=(-.1,.56,.12),re=(.06,.6,.13),lw=(.07,.55,.17),rw=(.2,.555,.17),lh=(-.11,.42),rh=(0,.43),lk=(-.1,.23,.06),rk=(.14,.27,.05),la=(.03,.045),ra=(.24,.045))}
def flip(p):
    m={'l':'r','r':'l'};o={}
    for k,v in p.items():
        if k in('hrz','hry'):o[k]=-v
        elif k=='head':o[k]=(-v[0],*v[1:])
        else:o[m[k[0]]+k[1]]=(-v[0],*v[1:])
    return o
WHO=[dict(h=1.75,skin='#d99a6c',hair='#1f1614',shirt='#2f62d9',pants='#2b3350',shoe='#f2f2f2'),
 dict(h=1.24,kid=1,skin='#eab183',hair='#241815',pig=1,shirt='#ff5f86',pants='#6f4fd0',shoe='#ffffff'),
 dict(h=1.62,skin='#e2a678',hair='#1c1312',long=1,shirt='#fff4e0',pants='#2f7d80',shoe='#ff9d2e',slv=.5),
 dict(h=1.36,kid=1,skin='#cf8f60',hair='#1a1210',shirt='#23a866',pants='#e08a2c',shorts=1,shoe='#f0f0f0')]
def person(i,pose,loc,rot=0,**kw):
    o=dict(WHO[i] if isinstance(i,int) else i);o.update(kw);P=POSE[pose] if isinstance(pose,str) else pose
    J={k:np.array((v[0],-(v[2] if len(v)>2 else 0),v[1]),float) for k,v in P.items() if k not in('hrz','hry')}
    kid=o.get('kid');hr=.098 if kid else .078;mid=lambda a,b,t:a*(1-t)+b*t
    R=np.array(Euler((0,math.radians(P.get('hrz',0)),math.radians(-P.get('hry',0)))).to_matrix());hd=J['head']+np.array((0,0,hr*.25))
    H=lambda p:(p-hd)@R
    cs=mid(J['ls'],J['rs'],.5);ch=mid(J['lh'],J['rh'],.5)
    shirt=[(0,lambda p:cap(p,mid(J['ls'],J['rs'],.2),mid(J['rs'],J['ls'],.2),.058)),(.07,lambda p:cap(p,mid(cs,ch,.12),mid(cs,ch,.92),.088,.084))]
    pants=[(0,lambda p:cap(p,J['lh'],J['rh'],.066))];skin=[(0,lambda p:cap(p,cs,hd,.032)),(.02,lambda p:ell(H(p),(0,0,0),(hr*.95,hr*.93,hr*1.08)))];shoe=[]
    for s in'lr':
        S,E,W=J[s+'s'],J[s+'e'],J[s+'w'];sl=o.get('slv',.0)
        shirt.append((.05,lambda p,S=S,E=E:cap(p,S,mid(S,E,.93),.043,.041)))
        if sl:shirt.append((.03,lambda p,E=E,W=W:cap(p,E,mid(E,W,sl),.040,.037)))
        skin+= [(0,lambda p,E=E,W=W:cap(p,E,W,.031,.027)),(.02,lambda p,E=E,W=W:ell(p,mid(E,W,1.13),(.035,.033,.035)))]
        Hh,K,A=J[s+'h'],J[s+'k'],J[s+'a'];pants.append((.05,lambda p,Hh=Hh,K=K:cap(p,Hh,K,.062,.050)))
        (skin if o.get('shorts') else pants).append((.03 if not o.get('shorts') else 0,lambda p,K=K,A=A:cap(p,K,A,.047 if not o.get('shorts') else .038,.040 if not o.get('shorts') else .032)))
        shoe.append((0,lambda p,A=A,s=s:ell(p,A+np.array(((-1 if s=='l' else 1)*.01,-.03,-.012)),(.041,.072,.036))))
    hair=[(0,lambda p:np.maximum(ell(H(p),(0,hr*.12,hr*.16),(hr*1.10,hr*1.08,hr*1.12)),-ell(H(p),(0,-hr*1.05,-hr*.42),(hr*1.02,hr*1.05,hr*1.02))))]
    if o.get('long'):hair.append((.03,lambda p:np.maximum(ell(H(p),(0,hr*.55,-hr*.7),(hr*1.0,hr*.55,hr*1.35)),-1e9*0-9)))
    if o.get('pig'):hair+=[(.015,lambda p,s=s:ell(H(p),(s*hr*1.28,hr*.1,hr*.35),(hr*.46,hr*.46,hr*.5))) for s in(-1,1)]
    G=[(shirt,o['shirt']),(pants,o['pants']),(skin,o['skin']),(shoe,o['shoe']),(hair,o['hair'])]
    parts=[(0,lambda p,g=g:field(g,p)) for g,_ in G];parts=[(.012,f) for _,f in parts]
    def paint(v):
        D=np.stack([field(g,v) for g,_ in G]);ax=ch-cs;t=((v-cs)@ax)/(ax@ax);dr=np.linalg.norm(v-cs-t[:,None]*ax,axis=1);D[0]=np.where((t>.86)&(dr<.135),9,D[0]);D[1]=np.where((t<=.86)&(dr<.135)&(D[1]<.02),9,D[1]);C=np.stack([srgb(c) for _,c in G]);w=np.exp(-(D-D.min(0))/.0012);w/=w.sum(0);c=(w.T@C)
        q=H(v)
        for s in(-1,1):c=put(c,np.where(q[:,1]<0,ell(q,(s*hr*.55,-hr*.75,-hr*.3),(hr*.24,hr*.5,hr*.16)),1),'#f08a72',.03)
        return c
    xs=np.stack(list(J.values()));lo=xs.min(0)-.16;hi=xs.max(0)+.16;lo[2]=-.01
    me=sculpt('person',parts,paint,lo,hi,.0065,mat('#ffffff',.6,sss=.1,sheen=.2,attr=True))
    e=empty(loc,(0,0,rot),o['h']);e['person']=1;obj(me,parent=e)
    f=empty(tuple(hd),tuple(P.get(k,0)*z for k,z in(('x',0),('hrz',1),('hry',-1))));f.parent=e
    for s in(-1,1):
        sph(mat('#1a100e',.15,coat=.6),(s*hr*.36,-hr*.90,0),(hr*.115,hr*.07,hr*.16),f);sph(mat('#ffffff',.3,e=1),(s*hr*.36-hr*.03,-hr*.965,hr*.05),hr*.035,f)
        curve(mat(o['hair'],.6),[(s*hr*.22,-hr*.93,hr*.30),(s*hr*.36,-hr*.92,hr*.35),(s*hr*.5,-hr*.86,hr*.30)],hr*.028,f)
    obj(_mouth(),(0,-hr*.9,-hr*.30),(0,0,0),(hr*.30,hr*.16,hr*.27),f);sph(mat(o['skin'],.55,sss=.1),(0,-hr*.98,-hr*.12),(hr*.1,hr*.09,hr*.08),f)
    return e
# ---------------- things
def avoid(e,R=1.62,w=.12,n=16):
    a=mat('#f2201a',.35,e=.5,coat=.4);b=mat('#ffffff',.35,e=.5,coat=.4)
    for i in range(n):
        q=[(i+t)*6.28319/n for t in(0,.33,.67,1.0)];curve(a if i%2 else b,[(R*math.cos(t),0,R*math.sin(t)) for t in q],w,e)
def durian(loc,r=.2,rot=(0,0,0),face=True,av=True):
    e=empty(loc,rot,r)
    if av:avoid(e)
    if 'dur' not in _mc:
        import bmesh
        bm=bmesh.new();bmesh.ops.create_icosphere(bm,subdivisions=4,radius=.86);N=210
        for i in range(N):
            z=1-2*(i+.5)/N;a=i*2.39996;q=math.sqrt(1-z*z);n=Vector((q*math.cos(a),q*math.sin(a),z))
            if n.y<-.62 and abs(n.x)<.62 and abs(n.z+.02)<.5:continue
            M4=Matrix.Translation(n*.95)@n.to_track_quat('Z','Y').to_matrix().to_4x4();bmesh.ops.create_cone(bm,cap_ends=False,segments=6,radius1=.155,radius2=.0,depth=.36,matrix=M4)
        me=bpy.data.meshes.new('dur');bm.to_mesh(me);bm.free();me.shade_smooth();v=np.array([x.co[:] for x in me.vertices]);d=np.clip((np.linalg.norm(v,axis=1)-.82)/.3,0,1)[:,None]
        c=srgb('#6f9a1e')*(1-d)+srgb('#d7e04a')*d;a=me.color_attributes.new('Col','FLOAT_COLOR','POINT');a.data.foreach_set('color',np.c_[c,np.ones(len(c))].astype(np.float32).ravel());me.materials.append(mat('#ffffff',.45,sss=.08,coat=.2,attr=True));_mc['dur']=me
    obj(_mc['dur'],parent=e,s=(1,1,1.08));cyl(mat('#7a5230',.7),.1,.13,.34,(0,0,1.12),(8,0,0),.02,e)
    if face:
        for s in(-1,1):
            sph(mat('#ffffff',.3),(s*.27,-.80,.12),(.2,.12,.23),e);sph(mat('#1a1410',.1,coat=1),(s*.24,-.90,.10),(.105,.06,.13),e);sph(mat('#ffffff',.3,e=1),(s*.24-.03,-.955,.15),.032,e)
            curve(mat('#3f5a10',.5),[(s*.47,-.86,.47),(s*.28,-.93,.38),(s*.10,-.94,.27)],.045,e)
        curve(mat('#3d2a12',.5),[(-.17,-.89,-.27),(-.08,-.93,-.20),(.08,-.93,-.20),(.17,-.89,-.27)],.03,e)
    return e
def star(loc,s=.2,c='#ffc21e',ring=None,rot=(0,0,0),glow=1.1):
    if 'star' not in _mc:
        def f(p):
            x,z,y=p[...,0],p[...,2],p[...,1];a=np.arctan2(x,z);n=math.pi*2/5;a=np.abs((a+n/2)%n-n/2);r=np.hypot(x,z);px=r*np.cos(a);py=r*np.sin(a)
            A=np.array((.98,0));B=np.array((.46*math.cos(n/2),.46*math.sin(n/2)));d=B-A;L=np.linalg.norm(d);nx,ny=d[1]/L,-d[0]/L;dd=(px-A[0])*nx+(py-A[1])*ny
            dd=-dd if nx*(0-A[0])+ny*(0-A[1])>0 else dd
            h=.30-.16*np.clip(r,0,1);q=np.stack([np.maximum(dd+.12,0),np.maximum(np.abs(y)-h+.12,0)],-1);return np.linalg.norm(q,axis=-1)+np.minimum(np.maximum(dd+.12,np.abs(y)-h+.12),0)-.12
        _mc['star']=sculpt('star',[(0,f)],lambda v:P0(v,'#ffffff'),(-1.1,-.5,-1.1),(1.1,.5,1.1),.022,mat('#ffffff',.3))
    me=_mc['star'].copy();me.materials.clear();me.materials.append(_glow(c,glow));e=empty(loc,rot,s);obj(me,parent=e)
    if ring:curve_t(mat(ring,.35,e=.9,coat=.4),1.45,.10,(0,.05,0),(90,0,0),e)
    return e
def _glow(c,e): return mat(c,.28,e=e*.55,coat=.7,sss=.1)
def lantern(loc,r=.2,c='#ff4a3a',e=.9,parent=None):
    g=empty(loc)
    if parent:g.parent=parent
    k=('lan',)
    if k not in _mc:
        def f(p):
            a=np.arctan2(p[...,1],p[...,0]);z=p[...,2];return ell(p,(0,0,0),(1,1,.82))+.018*np.cos(a*14)*np.clip(1-z*z*1.4,0,1)
        _mc[k]=sculpt('lan',[(0,f)],lambda v:P0(v,'#ffffff'),(-1.1,-1.1,-.95),(1.1,1.1,.95),.035,mat('#ffffff',.5))
    me=_mc[k].copy();me.materials.clear();me.materials.append(mat(c,.5,e=e,sss=.2));obj(me,s=r,parent=g)
    gold=mat('#ffc64a',.3,metal=.3);cyl(gold,r*.42,r*.42,r*.16,(0,0,r*.82),(0,0,0),.005,g);cyl(gold,r*.42,r*.42,r*.16,(0,0,-r*.82),(0,0,0),.005,g);curve(gold,[(0,0,-r*.85),(0,0,-r*1.45)],r*.07,g);return g
LC=['#ff2a1c','#ff9500','#ff3f86','#00b8a0','#ffc400']
def string(a,b,sag,n,r=.13,kind='lantern',e=.9,seed=0):
    a=np.array(a,float);b=np.array(b,float);pt=lambda t:a*(1-t)+b*t-np.array((0,0,sag*4*t*(1-t)));curve(mat('#2a1f3a',.7),[tuple(pt(i/12)) for i in range(13)],.012)
    for i in range(n):
        p=pt((i+.5)/n)
        if kind=='lantern':lantern((p[0],p[1],p[2]-r*1.05),r,LC[(i+seed)%5],e)
        else:sph(mat('#ffd98a',.3,e=9),(p[0],p[1],p[2]-.05),r)
def stall(loc,rot=0,c='#f23b4e',w=2.2,goods=None,h=2.1,parent=None):
    e=empty(loc,(0,0,rot));wood=mat('#a8683a',.6);wd=mat('#7d4a28',.65)
    box(wood,w,.8,.82,(0,0,.41),bev=.04,parent=e)
    for i in range(5):box(wd,w/5-.05,.04,.62,(-w/2+(i+.5)*w/5,-.41,.40),bev=.015,parent=e)
    box(mat('#ffe2b0',.5),w+.16,.96,.08,(0,-.02,.86),bev=.03,parent=e)
    for s in(-1,1):
        for y in(-.42,.36):cyl(wd,.045,.045,h,(s*(w/2-.02),y,h/2),parent=e)
    n=8;sw=(w+.5)/n
    for i in range(n):
        m=mat(c if i%2 else '#fff6e6',.65,sheen=.3);x=-(w+.5)/2+(i+.5)*sw
        box(m,sw*1.005,1.5,.05,(x,-.12,h+.12),(16,0,0),.012,e);sph(m,(x,-.86,h-.115),(sw*.502,.032,.15),e)
    box(mat('#ffb45e',.5,e=.55),w-.1,.05,1.0,(0,.40,1.45),bev=.01,parent=e)
    for i in range(4):sph(mat('#ffd98a',.3,e=10),(-w/2+(i+.5)*w/4,-.55,h-.16),.045,e)
    if goods:
        rr=random.Random(goods)
        for k in range(3):
            col=['#ff5a3a','#ffc21e','#7cc92f','#ff7fb0','#a45fe0'][(goods+k)%5];bx=-w/2+(k+.5)*w/3
            box(wood,w/3-.12,.5,.12,(bx,-.12,.94),bev=.02,parent=e)
            for a in range(3):
                for b in range(2):sph(mat(col,.3,coat=.5,sss=.1),(bx-.17+a*.17,-.24+b*.19,1.07+rr.random()*.03),.095,e)
            sph(mat(col,.3,coat=.5,sss=.1),(bx-.04,-.14,1.2),.095,e)
    return e
def wheel(loc,R=3,rot=0,n=12):
    e=empty(loc,(0,0,rot));w=mat('#fff0e0',.4);pk=mat('#ff5f86',.4)
    for y in(-.25,.25):
        curve_t(pk,R,.07,(0,y,0),(90,0,0),e);curve_t(w,R*.62,.045,(0,y,0),(90,0,0),e)
        for i in range(n):
            a=i*2*math.pi/n;curve(w,[(0,y,0),(R*math.cos(a),y,R*math.sin(a))],.03,e)
        for i in range(n*3):
            a=i*2*math.pi/n/3;sph(mat(['#ffe08a','#ff8fb8','#8fe8ff'][i%3],.3,e=8),(R*math.cos(a),y*1.35,R*math.sin(a)),.06,e)
    for i in range(n):
        a=(i+.5)*2*math.pi/n;c=['#ffb01f','#2fc7b0','#ff4538','#5a7bff'][i%4];x,z=R*math.cos(a),R*math.sin(a)-.34;sph(mat(c,.35,coat=.5),(x,0,z),(.34,.3,.26),e);sph(mat('#ffe9b0',.4,e=2),(x,0,z+.12),(.27,.25,.17),e);sph(mat(c,.35,coat=.5),(x,0,z+.33),(.36,.32,.10),e)
    sph(mat('#ffc64a',.3,coat=.5),(0,-.3,0),.4,e)
    for s in(-1,1):curve(w,[(0,.45*1,0),(s*R*.55,.5,-R-.75)],.11,e);curve(w,[(0,-.45,0),(s*R*.55,-.5,-R-.75)],.11,e)
    return e
def camera_toy(loc,s=1,rot=0,c='#f01e14'):
    e=empty(loc,(0,0,rot),s);b=mat(c,.28,coat=.7);cr=mat('#fff3df',.4,coat=.3);bk=mat('#22243f',.3,coat=.6)
    box(b,3,1.05,1.9,(0,0,.95),bev=.3,parent=e);box(cr,3.03,1.08,.5,(0,0,.86),bev=.1,parent=e);box(b,1.1,.8,.5,(0,0,2.0),bev=.16,parent=e);box(mat('#fff0b8',.3,e=3),.78,.06,.26,(0,-.41,2.02),bev=.025,parent=e)
    cyl(mat('#ffc21e',.25,metal=.4),.25,.25,.24,(-1.02,0,1.98),bev=.05,parent=e);sph(mat('#ffc21e',.3,e=1),(1.08,-.50,1.55),(.12,.08,.12),e)
    cyl(cr,.88,.84,.5,(0,-.66,.9),(90,0,0),.09,e);cyl(bk,.72,.70,.34,(0,-.92,.9),(90,0,0),.07,e)
    sph(mat('#2b3fd0',.05,coat=1,e=.25),(0,-.93,.9),(.54,.26,.54),e);sph(mat('#0f1540',.05,coat=1),(0,-1.08,.9),(.3,.14,.3),e);sph(mat('#ffffff',.2,e=2),(-.2,-1.19,1.1),(.12,.04,.12),e);sph(mat('#ffffff',.2,e=2),(.17,-1.2,.74),(.05,.02,.05),e);return e
def palm(loc,h=2.4,seed=0):
    r=random.Random(seed);e=empty(loc,(0,0,r.random()*360));curve(mat('#8a5a3a',.7),[(0,0,0),(.05,0,h*.4),(.2,0,h*.75),(.35,0,h)],.085,e)
    for i in range(9):
        a=i*2*math.pi/9;L=.95+r.random()*.25;c,s=math.cos(a),math.sin(a);pts=[(.35,0,h)]+[(.35+c*L*t,s*L*t,h+.42*math.sin(t*2.6)-.30*t*t) for t in(.35,.7,1.0)]
        for k in range(4):
            t=.2+k*.23;x,y,z=.35+c*L*t,s*L*t,h+.42*math.sin(t*2.6)-.30*t*t;sph(mat(['#2f9e5a','#3fb868'][i%2],.55),(x,y,z),(.24,.10*(1.15-t*.6),.022),e,(0,math.degrees(math.atan(-(1.09*math.cos(t*2.6)-.6*t)/L)),math.degrees(a)))
    return e
def dusk(st=1.0): sky('#2b2aa0','#c03c96','#ffa05a',st)
def key(at=(0,0,1),e=1,s=3):
    light('AREA',(-3.5,-6,5.5),at,640*e,'#fff1e2',s);light('AREA',(5,-5,3.5),at,270*e,'#dcd4ff',s);light('AREA',(2,5,5),at,460*e,'#ff9fd0',3);light('AREA',(-5,4,4),at,400*e,'#ffb070',2.5)
def hills():
    for x,y,r,c in((-11,20,7,'#4a3a8f'),(-2,23,6,'#5b409a'),(9,20,7,'#4a3a8f'),(17,22,7,'#5b409a'),(-19,22,8,'#5b409a')):sph(mat(c,.8),(x,y,-1),(r,2,r*.62))
    rr=random.Random(3)
    for i in range(26):
        x=-10+i*.8;q=.7+rr.random()*.5;sph(mat(['#2f7a63','#3a8f66','#28695e'][i%3],.7),(x,8+rr.random(),.3),(q,q*.8,q))
def ground(c='#7a4f86',r=.32): box(mat(c,r,coat=.15),80,80,.2,(0,20,-.1),bev=0)
def masks(path,w,h):
    s=bpy.context.scene;ps=[o for o in bpy.data.objects if o.get('person')]
    s.render.film_transparent=True;s.render.resolution_x=w;s.render.resolution_y=h;s.cycles.samples=6;s.cycles.use_denoising=False;s.cycles.max_bounces=0;s.render.image_settings.color_mode='RGBA'
    for o in bpy.data.objects:
        if o.type!='LIGHT':o.hide_render=True
    def show(o,v):
        o.hide_render=not v
        for c in o.children:show(c,v)
    dof=s.camera.data.dof.use_dof;s.camera.data.dof.use_dof=False
    for i,p in enumerate(ps):show(p,True);s.render.filepath=f'{path}.m{i}.png';bpy.ops.render.render(write_still=True);show(p,False)

def rope(a,b,r=.035,sag=0,flag=True,at=.5,parent=None):
    a=np.array(a,float);b=np.array(b,float);L=np.linalg.norm(b-a);n=int(L*60);m1=mat('#e8b56a',.75);m2=mat('#c98f45',.75)
    for k in range(3):
        pts=[]
        for i in range(n+1):
            t=i/n;p=a*(1-t)+b*t-np.array((0,0,sag*4*t*(1-t)));q=t*L*22+k*2.094;pts.append((p[0],p[1]+r*.62*math.cos(q),p[2]+r*.62*math.sin(q)))
        curve([m1,m2,m1][k],pts,r*.62,parent,res=2)
    if flag:
        p=a*(1-at)+b*at;torus(mat('#f23b2f',.5),r*1.5,r*.8,tuple(p),(0,90,0));cyl(mat('#f23b2f',.6),0.01,.17,.36,(p[0],p[1]-.05,p[2]-.25),bev=.01).scale=(1,.16,1)
def mud(loc,rx,ry):
    m=mat('#5b3420',.12,coat=.8);cyl(mat('#9a5f36',.6),1,1,.09,loc,bev=.04).scale=(rx*1.07,ry*1.12,1);cyl(m,1,1,.06,(loc[0],loc[1],loc[2]+.035),bev=.03).scale=(rx,ry,1);rr=random.Random(5)
    for i in range(9):
        a=rr.random()*6.28;q=rr.random()**.5*.8;s=.05+rr.random()*.09;sph(m,(loc[0]+rx*q*math.cos(a),loc[1]+ry*q*math.sin(a),loc[2]+.065),(s,s,s*.6))
def crowd(y,xs,z=0,h=1.0,seed=0,arms_=('up','wave','up')):
    rr=random.Random(seed)
    for i,x in enumerate(xs):
        k=CAST[(i*5+seed)%6];a=arms_[(i+seed)%len(arms_)];make(k,a if a!='wave' else 'down',a if a!='wave' else 'wave',True,(x,y+rr.random()*.2,z+rr.random()*.1),-x*4,h,low=True)
def stage(rx=3.9,ry=2.0,y=-.1,c='#ffb765',r='#f4504e',z=.0,h=.11):
    cyl(mat(c,.4,coat=.2),1,1,h*2,(0,y,z),bev=.02).scale=(rx,ry,1);cyl(mat(r,.4,coat=.2),1,1,h*1.3,(0,y,z-.01),bev=.02).scale=(rx*1.07,ry*1.08,1)
    n=int(rx*11)
    for i in range(n):
        a=i*6.2832/n;sph(mat('#ffe3a0',.3,e=5),(rx*1.035*math.cos(a),y+ry*1.04*math.sin(a),z+h*.75),.035)
def confetti(n,lo,hi,seed=1,s=.055):
    rr=random.Random(seed);C=['#ff3b30','#ffc21e','#1e9bff','#2fcb6b','#ff6fae','#ffffff']
    for i in range(n):box(mat(C[i%6],.5,e=.15),s,s*.12,s*.62,tuple(rr.uniform(a,b) for a,b in zip(lo,hi)),(rr.random()*360,rr.random()*360,rr.random()*360),bev=.003)
SKIES=dict(dusk=None,night=('#0b0f4a','#2a2a8c','#6a4ac0'),dawn=('#4aa8e8','#ffc2b0','#ffe6a0'))
def market(whl=(1.2,13,4.6),R=3.7,strings=True,z=0,sk='dusk'):
    dusk() if not SKIES[sk] else sky(*SKIES[sk],1.0);ground();hills()
    for x,y,r,c,g in((-5.2,3.6,24,'#f23b4e',1),(-2.75,5.0,8,'#12a59a',2),(2.75,5.0,-8,'#ff9d1f',3),(5.2,3.6,-24,'#7a5cf0',4)):stall((x,y,z),r,c,2.2,g)
    if whl:wheel(whl,R,8)
    for x,y,s in((-7.2,6.5,1),(7.4,6.8,2),(-4.2,8.5,3),(5.4,9,4),(-9,9,5)):palm((x,y,0),3.0+s*.12,s)
    if strings:
        string((-6.5,2.4,3.5),(0,3.2,3.75),.5,7,.16);string((0,3.2,3.75),(6.5,2.4,3.5),.5,7,.16,seed=2);string((-6,6.5,4.2),(6,6.5,4.2),.7,26,.05,'bulb')
def ball(loc,r):
    e=empty(loc,(20,10,30),r);sph(mat('#ffffff',.35,coat=.4),(0,0,0),1,e);g=(1+5**.5)/2
    for v in [(0,a,b*g) for a in(-1,1) for b in(-1,1)]+[(a,b*g,0) for a in(-1,1) for b in(-1,1)]+[(b*g,0,a) for a in(-1,1) for b in(-1,1)]:
        n=Vector(v).normalized();o=cyl(mat('#23264a',.35,coat=.4),.3,.3,.06,tuple(n*.985),bev=.02,parent=e);o.rotation_euler=n.to_track_quat('Z','Y').to_euler()
    return e
def photo(path,loc,w=1.0,rot=(0,0,0)):
    e=empty(loc,rot);box(mat('#ffffff',.5),w*1.1,.05,w*1.24,(0,0,0),bev=.02,parent=e);k='ph'+path
    bpy.ops.mesh.primitive_plane_add(size=w);o=bpy.context.object;o.parent=e;o.location=(0,-.028,w*.05);o.rotation_euler=(math.pi/2,0,0);m=bpy.data.materials.new(k);m.use_nodes=True;nt=m.node_tree;t=nt.nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(path)
    b=next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED');nt.links.new(t.outputs[0],b.inputs['Base Color']);nt.links.new(t.outputs[0],b.inputs['Emission Color']);b.inputs['Emission Strength'].default_value=.25;b.inputs['Roughness'].default_value=.4;o.data.materials.append(m);return e
def trophy(loc,s=1):
    e=empty(loc,(0,0,0),s);g=mat('#ffbf1f',.18,metal=.75,coat=.5);cyl(mat('#8a3a2a',.4),.26,.24,.16,(0,0,.08),parent=e);cyl(g,.10,.05,.2,(0,0,.25),parent=e);cyl(g,.18,.36,.46,(0,0,.56),bev=.05,parent=e);torus(g,.36,.035,(0,0,.79),(0,0,0),e)
    for q in(-1,1):torus(g,.15,.035,(q*.38,0,.6),(90,0,0),e)
    star((0,-.33,.58),.13,'#fff2b0').parent=e
def living():
    sky('#cfe4ff','#ffe9cf','#ffdcb8',.35);box(mat('#d9a777',.45),14,10,.1,(0,1,-.05),bev=0);box(mat('#cfe3da',.8),14,.1,4.2,(0,3.4,2.1),bev=0)
    for x in(-6.2,6.2):box(mat('#e6efe6',.8),.1,10,4.2,(x,-1,2.1),bev=0)
    box(mat('#ffffff',.5),14,.14,.18,(0,3.33,.09),bev=.02);cyl(mat('#f6d7c2',.9,sheen=.5),1,1,.03,(0,0,.01),bev=.01).scale=(2.9,1.35,1);cyl(mat('#f0967c',.9,sheen=.5),1,1,.03,(0,0,.004),bev=.01).scale=(3.1,1.5,1)
    s=mat('#3f7fa8',.8,sheen=.6);s2=mat('#4d92bd',.8,sheen=.6);box(s,3.6,1.0,.5,(-.3,2.55,.35),bev=.12);box(s,3.6,.35,1.0,(-.3,2.98,.75),bev=.15)
    for q in(-1,1):box(s,.4,1.1,.8,(-.3+q*1.9,2.5,.45),bev=.16);box(s2,1.68,.85,.26,(-.3+q*.86,2.42,.68),bev=.1)
    box(mat('#ffb33e',.8,sheen=.5),.55,.2,.52,(-1.6,2.35,1.0),(-14,0,12),.09);box(mat('#ff6f6f',.8,sheen=.5),.55,.2,.52,(1.0,2.35,1.0),(-14,0,-10),.09)
    box(mat('#ffffff',.5),2.0,.1,1.6,(-3.9,3.33,2.15),bev=.03);box(mat('#bfe3ff',.3,e=1.6),.85,.12,1.36,(-4.4,3.31,2.15),bev=.01);box(mat('#bfe3ff',.3,e=1.6),.85,.12,1.36,(-3.4,3.31,2.15),bev=.01)
    for x in(-5.15,-2.65):
        for k in range(4):cyl(mat('#fff3e2',.9,sheen=.4),.08,.09,2.5,(x-.17+k*.11,3.2,1.95),bev=.01)
    for x,z,w,c in((-1.1,2.35,.62,'#ffc86b'),(-.25,2.5,.8,'#ff8f7a'),(.62,2.32,.58,'#79c6b6')):box(mat('#ffffff',.4),w,.05,w*1.1,(x,3.33,z),bev=.015);box(mat(c,.6),w*.8,.06,w*.88,(x,3.32,z),bev=.01);sph(mat('#fff4dc',.6),(x,3.29,z-.05),(w*.2,.01,w*.2))
    w=mat('#c98d55',.55);box(w,1.7,.5,.62,(3.4,3.0,.31),bev=.04)
    for k in range(3):box(mat('#fff3e2',.5),.5,.04,.44,(2.85+k*.55,2.74,.32),bev=.03);sph(w,(2.85+k*.55,2.71,.4),.03)
    cyl(mat('#fff3e2',.5),.05,.05,.4,(3.9,3.0,.82));cyl(mat('#ffd48a',.6,e=1.4),.26,.17,.34,(3.9,3.0,1.15));cyl(mat('#ff8f5a',.5),.15,.12,.26,(2.95,3.0,.75))
    for i in range(7):
        a=i*.9;sph(mat('#3f9e63',.5),(2.95+.16*math.cos(a),3.0+.12*math.sin(a),1.05+.05*(i%3)),(.07,.04,.2),None,(20*math.sin(a),25*math.cos(a),0))
    cyl(mat('#fff3e2',.5),.26,.2,.45,(5.2,2.4,.22),bev=.04)
    for i in range(11):
        a=i*.571*2;sph(mat(['#2f8f5a','#3fa868'][i%2],.5),(5.2+.35*math.cos(a),2.4+.25*math.sin(a),.95+.13*(i%4)),(.13,.04,.42),None,(35*math.sin(-a),35*math.cos(a),0))
    light('AREA',(-4,-4,3.8),(0,0,1),330,'#fff4e6',3);light('AREA',(4,-4,3.6),(0,.5,1),190,'#ffe7cf',3);light('AREA',(0,1,4.0),(0,1,0),120,'#fff0dc',3)

def mini(top='#2b2aa0',mid='#c03c96',bot='#ffa05a',g='#7a4f86',st=True,L=True):
    sky(top,mid,bot,1);ground(g);hills()
    if st:stall((-2.2,3.2,0),14,'#f23b4e',2.2,1);stall((2.2,3.2,0),-14,'#12a59a',2.2,2)
    if L:string((-3,1.6,2.35),(0,2.0,2.5),.3,5,.15);string((0,2.0,2.5),(3,1.6,2.35),.3,5,.15,seed=2)
    stage(1.9,1.2,0)
def tcam(z=.72,fov=26): key((0,0,.7),1.05);camera((0,-4.6,1.1),(0,0,z),fov,2.2,(0,-.2,.7))
__all__=[k for k in dir() if not k.startswith('__')]
