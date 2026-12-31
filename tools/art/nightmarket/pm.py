import bpy,math,random,numpy as np,os
from mathutils import Vector,Matrix,Euler
from skimage.measure import marching_cubes
V=lambda *a:np.array(a,float)
def srgb(h):
    h=h.lstrip('#');c=np.array([int(h[i:i+2],16)/255 for i in(0,2,4)]);return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene;s.render.engine='CYCLES';return s
M={}
def mat(c='#ffffff',r=.5,e=0,metal=0,sss=0,sheen=0,coat=0,attr=False,bump=0,alpha=1,name=None):
    k=(c,r,e,metal,sss,sheen,coat,attr,bump,alpha)
    if k in M: return M[k]
    m=bpy.data.materials.new('m');m.use_nodes=True;nt=m.node_tree;b=next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED');I=b.inputs
    rgb=(*srgb(c),1);I['Base Color'].default_value=rgb;I['Roughness'].default_value=r;I['Metallic'].default_value=metal
    if e: I['Emission Color'].default_value=rgb;I['Emission Strength'].default_value=e
    if sss: I['Subsurface Weight'].default_value=sss;I['Subsurface Radius'].default_value=(.06,.03,.02);I['Subsurface Scale'].default_value=1
    if sheen: I['Sheen Weight'].default_value=sheen;I['Sheen Roughness'].default_value=.4
    if coat: I['Coat Weight'].default_value=coat;I['Coat Roughness'].default_value=.08
    if attr:
        a=nt.nodes.new('ShaderNodeVertexColor');a.layer_name='Col';nt.links.new(a.outputs['Color'],I['Base Color'])
    if bump:
        n=nt.nodes.new('ShaderNodeTexNoise');n.inputs['Scale'].default_value=220;n.inputs['Detail'].default_value=3
        t=nt.nodes.new('ShaderNodeTexCoord');nt.links.new(t.outputs['Object'],n.inputs['Vector'])
        u=nt.nodes.new('ShaderNodeBump');u.inputs['Strength'].default_value=bump;u.inputs['Distance'].default_value=.01;nt.links.new(n.outputs[0],u.inputs['Height']);nt.links.new(u.outputs[0],I['Normal'])
    M[k]=m;return m
# ---- smooth sculpting with distance fields
def rotm(e): return np.array(Euler([math.radians(a) for a in e]).to_matrix())
def ell(p,c,r,rot=None):
    q=p-np.array(c,float)
    if rot is not None:q=q@rotm(rot)
    r=np.array(r,float);k0=np.linalg.norm(q/r,axis=-1);k1=np.linalg.norm(q/(r*r),axis=-1)+1e-9;return k0*(k0-1)/k1
def cap(p,a,b,r1,r2=None):
    a=np.array(a,float);b=np.array(b,float);r2=r1 if r2 is None else r2;ba=b-a;t=np.clip(((p-a)@ba)/(ba@ba),0,1)
    return np.linalg.norm(p-a-t[...,None]*ba,axis=-1)-(r1+(r2-r1)*t)
def smin(a,b,k):
    if k<=0:return np.minimum(a,b)
    h=np.maximum(k-np.abs(a-b),0)/k;return np.minimum(a,b)-h*h*k*.25
def field(parts,p):
    d=None
    for f in parts:
        k=f[0];x=f[1](p);d=x if d is None else smin(d,x,k)
    return d
def sculpt(name,parts,paint,lo,hi,res=.0125,material=None):
    g=[np.arange(lo[i],hi[i]+res,res) for i in range(3)];P=np.stack(np.meshgrid(*g,indexing='ij'),-1).astype(np.float32)
    D=np.empty(P.shape[:3],np.float32)
    for i in range(P.shape[0]): D[i]=field(parts,P[i])
    v,f,_,_=marching_cubes(D,0,spacing=(res,)*3);v=v+np.array(lo)
    me=bpy.data.meshes.new(name);me.from_pydata(v.tolist(),[],f.tolist());me.update()
    me.shade_smooth()
    c=paint(v);a=me.color_attributes.new('Col','FLOAT_COLOR','POINT');a.data.foreach_set('color',np.c_[c,np.ones(len(c))].astype(np.float32).ravel())
    # smooth normals from the field itself
    e=.004;n=np.stack([field(parts,v+np.eye(3)[i]*e)-field(parts,v-np.eye(3)[i]*e) for i in range(3)],-1);n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-9
    me.normals_split_custom_set_from_vertices(n.tolist())
    me.materials.append(material or mat('#ffffff',.62,sss=.12,sheen=.35,attr=True,bump=.25));return me
def obj(me,loc=(0,0,0),rot=(0,0,0),s=1,parent=None):
    o=bpy.data.objects.new(me.name if hasattr(me,'name') else 'e',me);bpy.context.scene.collection.objects.link(o);o.location=loc;o.rotation_euler=[math.radians(a) for a in rot];o.scale=(s,s,s) if np.isscalar(s) else s
    if parent:o.parent=parent
    return o
def empty(loc=(0,0,0),rot=(0,0,0),s=1):
    o=bpy.data.objects.new('e',None);bpy.context.scene.collection.objects.link(o);o.location=loc;o.rotation_euler=[math.radians(a) for a in rot];o.scale=(s,s,s);return o
_c={}
def prim(kind,**k):
    key=(kind,tuple(sorted(k.items())))
    if key in _c:return _c[key].copy()
    import bmesh
    bm=bmesh.new()
    if kind=='sph':bmesh.ops.create_uvsphere(bm,u_segments=k.get('u',48),v_segments=k.get('v',24),radius=1)
    if kind=='cyl':bmesh.ops.create_cone(bm,cap_ends=True,segments=64,radius1=k['r1'],radius2=k['r2'],depth=k['h'])
    if kind=='box':bmesh.ops.create_cube(bm,size=1);bmesh.ops.scale(bm,vec=(k['x'],k['y'],k['z']),verts=bm.verts)
    b=k.get('bev',0)
    if b:bmesh.ops.bevel(bm,geom=[e for e in bm.edges if e.calc_face_angle(0)>.6],offset=b,segments=5,affect='EDGES',profile=.5)
    me=bpy.data.meshes.new(kind);bm.to_mesh(me);bm.free()
    if kind!='box' or b:me.shade_smooth()
    if b or kind=='cyl':
        try:me.set_sharp_from_angle(angle=math.radians(50))
        except Exception:pass
    _c[key]=me;return me.copy()
def add(kind,m,loc,rot=(0,0,0),s=1,parent=None,**k):
    me=prim(kind,**k);me.materials.clear();me.materials.append(m);return obj(me,loc,rot,s,parent)
def sph(m,loc,r,parent=None,rot=(0,0,0)): return add('sph',m,loc,rot,r if not np.isscalar(r) else (r,r,r),parent)
def box(m,x,y,z,loc,rot=(0,0,0),bev=.03,parent=None): return add('box',m,loc,rot,1,parent,x=x,y=y,z=z,bev=bev)
def cyl(m,r1,r2,h,loc,rot=(0,0,0),bev=.02,parent=None): return add('cyl',m,loc,rot,1,parent,r1=r1,r2=r2,h=h,bev=bev)
def curve(m,pts,r,parent=None,cyc=False,res=12):
    c=bpy.data.curves.new('c','CURVE');c.dimensions='3D';c.bevel_depth=r;c.bevel_resolution=6;c.resolution_u=res;c.use_fill_caps=True
    sp=c.splines.new('NURBS' if len(pts)>3 else 'POLY');sp.points.add(len(pts)-1)
    for q,p in zip(sp.points,pts):q.co=(*p,1)
    sp.use_endpoint_u=True;sp.order_u=min(4,len(pts));sp.use_cyclic_u=cyc;c.materials.append(m);return obj(c,parent=parent)
def torus(m,R,r,loc,rot=(0,0,0),parent=None):
    return curve_t(m,R,r,loc,rot,parent)
def curve_t(m,R,r,loc,rot,parent):
    c=bpy.data.curves.new('t','CURVE');c.dimensions='3D';c.bevel_depth=r;c.bevel_resolution=8;c.resolution_u=24
    sp=c.splines.new('BEZIER');sp.bezier_points.add(3)
    for i,p in enumerate(sp.bezier_points):
        a=i*math.pi/2;p.co=(R*math.cos(a),R*math.sin(a),0);p.handle_left_type=p.handle_right_type='AUTO'
    sp.use_cyclic_u=True;c.materials.append(m);return obj(c,loc,rot,1,parent)
def light(kind,loc,target,energy,color='#ffffff',size=2,spread=None):
    l=bpy.data.lights.new('l',kind);l.energy=energy;l.color=srgb(color)
    if kind=='AREA':l.shape='DISK';l.size=size
    if kind=='POINT':l.shadow_soft_size=size
    if kind=='SUN':l.angle=size
    o=obj(l,loc);o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler();return o
def sky(top,mid,bot,strength=1):
    w=bpy.data.worlds.new('w');bpy.context.scene.world=w;w.use_nodes=True;nt=w.node_tree;bg=next(n for n in nt.nodes if n.type=='BACKGROUND')
    t=nt.nodes.new('ShaderNodeTexCoord');x=nt.nodes.new('ShaderNodeSeparateXYZ');r=nt.nodes.new('ShaderNodeValToRGB');nt.links.new(t.outputs['Generated'],x.inputs[0]);nt.links.new(x.outputs['Z'],r.inputs[0]);nt.links.new(r.outputs[0],bg.inputs[0])
    e=r.color_ramp.elements;e[0].position=0;e[0].color=(*srgb(bot),1);e[1].position=.30;e[1].color=(*srgb(top),1);q=e.new(.10);q.color=(*srgb(mid),1);bg.inputs[1].default_value=strength
def camera(loc,at,fov,fstop=0,focus=None):
    c=bpy.data.cameras.new('c');c.sensor_fit='VERTICAL';c.angle_y=math.radians(fov);o=obj(c,loc);o.rotation_euler=(Vector(at)-Vector(loc)).to_track_quat('-Z','Y').to_euler();bpy.context.scene.camera=o
    if fstop:c.dof.use_dof=True;c.dof.aperture_fstop=fstop;c.dof.focus_distance=(Vector(focus or at)-Vector(loc)).length
    return o
def render(path,w,h,spp,alpha=False,look='AgX - Medium High Contrast',exp=0):
    s=bpy.context.scene;s.render.resolution_x=w;s.render.resolution_y=h;s.cycles.samples=spp;s.cycles.use_adaptive_sampling=True;s.cycles.adaptive_threshold=.03;s.cycles.use_denoising=True;s.cycles.max_bounces=6;s.cycles.sample_clamp_indirect=4;s.cycles.caustics_reflective=False;s.cycles.caustics_refractive=False
    s.render.film_transparent=alpha;s.render.image_settings.file_format='PNG';s.render.image_settings.color_mode='RGBA' if alpha else 'RGB';s.view_settings.view_transform={'std':'Standard','neutral':'Khronos PBR Neutral'}.get(look,'AgX')
    if look not in('std','neutral'):
        try:s.view_settings.look=look
        except Exception as e:print(e)
    s.view_settings.exposure=exp;s.render.filepath=path;import time;t=time.time();bpy.ops.render.render(write_still=True);print('RENDERED',path,round(time.time()-t,1))
__all__=[k for k in dir() if not k.startswith('__')]
