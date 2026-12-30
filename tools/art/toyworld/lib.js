const PC=['#1E9BFF','#FF4D6D','#FFC21A','#2FCB6B'];
const G='#6CCB3F',GD='#4FB03A',SAND='#FFE0A0',SEA='#27B9E8',DIRT='#C97B4A';
function grp(s,x,y,z,k,rot,f){const g=new THREE.Group();const old=s.scene;s.scene=g;f();s.scene=old;g.position.set(x,y,z);g.scale.setScalar(k);g.rotation.y=(rot||0)*Math.PI/180;old.add(g);return g;}
function cyl(s,r1,r2,h,c,x,y,z,o={}){const m=new THREE.Mesh(new THREE.CylinderGeometry(r1,r2,h,64),mat(c,o));m.position.set(x,y,z);m.rotation.set((o.rx||0)*Math.PI/180,0,(o.rz||0)*Math.PI/180);return s.add(m);}
// the game's own icon: a chunky toy camera (3 wide)
function toyCam(s,x,y,z,k,rot,body='#FF4B3E'){return grp(s,x,y,z,k,rot,()=>{
 s.box(3,1.9,1.1,body,0,0,0,{rad:.32});s.box(3.02,.5,1.12,'#FFF6E6',0,.62,0,{rad:.12});
 s.box(1.1,.5,.8,body,0,1.75,0,{rad:.16});s.box(.8,.26,.1,'#FFF3B0',0,1.88,.4,{rad:.06,e:'#FFE680',ei:.5});
 cyl(s,.24,.24,.26,'#FFC21A',-1.02,2.0,0,{r:.4});
 cyl(s,.82,.86,.5,'#FFFFFF',0,.9,.62,{rx:90});cyl(s,.66,.7,.36,'#2B2F55',0,.9,.86,{rx:90,r:.35});
 s.ball(.5,'#4B62D6',0,.9,.92,{sz:.4,r:.12});s.ball(.13,'#fff',-.18,1.1,1.1,{sz:.4,e:'#fff',ei:.6});s.ball(.06,'#fff',.14,.76,1.11,{sz:.4,e:'#fff',ei:.6});});}
function cloud(s,x,y,z,k){[[0,0,0,1],[.95,-.15,.1,.72],[-.95,-.12,0,.78],[.4,.42,-.1,.7],[-.4,.3,.1,.66],[1.6,-.3,0,.45],[-1.6,-.3,0,.45]].forEach(c=>s.ball(c[3]*k,'#FFFFFF',x+c[0]*k,y+c[1]*k,z+c[2]*k,{e:'#dff1ff',ei:.25,sy:.86}));}
function rnd(seed){let a=seed;return()=>{a=(a*16807)%2147483647;return a/2147483647}}
async function many(s,list,arr){for(let i=0;i<arr.length;i++){const p=arr[i];const m=list[i%list.length];await s.put(m[0],m[1],Object.assign({x:p[0],y:p[1],z:p[2],h:(p[3]||1)*(m[2]||1),rot:i*77},m[3]||{}));}}
const pet=(s,n,o)=>s.put('cube-pets','animal-'+n,Object.assign({h:1.5,rot:0,anim:'idle',t:.2},o));
const POSE={
 stand:{head:[0,.9],ls:[-.115,.77],rs:[.115,.77],le:[-.165,.62],re:[.165,.62],lw:[-.15,.47,.06],rw:[.15,.47,.06],lh:[-.06,.49],rh:[.06,.49],lk:[-.07,.27,.02],rk:[.07,.27,.02],la:[-.085,.045],ra:[.085,.045]},
 wave:{head:[.01,.9],hrz:-5,open:1,ls:[-.115,.77],rs:[.115,.78],le:[-.17,.63],re:[.225,.85,.02],lw:[-.12,.5,.08],rw:[.24,1.02,.06],lh:[-.06,.49],rh:[.06,.49],lk:[-.075,.27,.02],rk:[.07,.27,.02],la:[-.1,.045],ra:[.085,.045]},
 hips:{head:[0,.9],open:1,ls:[-.115,.77],rs:[.115,.77],le:[-.24,.64,-.02],re:[.24,.64,-.02],lw:[-.105,.54,.05],rw:[.105,.54,.05],lh:[-.06,.49],rh:[.06,.49],lk:[-.09,.27,.02],rk:[.09,.27,.02],la:[-.125,.045],ra:[.125,.045]},
 grab:{head:[-.05,.87],hrz:14,open:1,ls:[-.15,.755],rs:[.07,.79],le:[-.25,.88,.03],re:[.2,.68],lw:[-.31,1.03,.07],rw:[.3,.6,.05],lh:[-.05,.49],rh:[.07,.49],lk:[-.12,.28,.03],rk:[.12,.28,.03],la:[-.17,.05],ra:[.17,.045]},
 lean:{head:[-.25,.76],hrz:36,open:1,ls:[-.25,.62],rs:[-.09,.73],le:[-.38,.55],re:[-.02,.86],lw:[-.47,.64,.06],rw:[.1,.95,.05],lh:[-.02,.44],rh:[.08,.48],lk:[-.13,.26,.05],rk:[.14,.27,.03],la:[-.13,.045],ra:[.24,.045]},
 squat:{head:[0,.62,.08],open:1,ls:[-.12,.49,.05],rs:[.12,.49,.05],le:[-.25,.44,.08],re:[.25,.44,.08],lw:[-.2,.57,.16],rw:[.2,.57,.16],lh:[-.07,.25,-.06],rh:[.07,.25,-.06],lk:[-.16,.26,.13],rk:[.16,.26,.13],la:[-.14,.045],ra:[.14,.045]},
 cheer:{head:[0,.91],open:1,ls:[-.115,.79],rs:[.115,.79],le:[-.21,.9],re:[.21,.9],lw:[-.2,1.07,.05],rw:[.2,1.07,.05],lh:[-.06,.5],rh:[.06,.5],lk:[-.1,.28,.03],rk:[.1,.28,.03],la:[-.13,.05],ra:[.13,.05]},
 // pulling a rope whose centre is on the right (body leans left)
 tug:{head:[-.23,.80],hry:30,hrz:14,open:1,ls:[-.24,.66,.03],rs:[-.09,.70,.07],le:[-.1,.56,.12],re:[.06,.6,.13],lw:[.07,.55,.17],rw:[.2,.555,.17],lh:[-.11,.42],rh:[0,.43],lk:[-.1,.23,.06],rk:[.14,.27,.05],la:[.03,.045],ra:[.24,.045]},
 star:{head:[.02,.9],hrz:-10,open:1,ls:[-.115,.77],rs:[.115,.77],le:[-.25,.8],re:[.25,.76],lw:[-.33,.93,.04],rw:[.38,.83,.04],lh:[-.06,.49],rh:[.06,.49],lk:[-.13,.28,.02],rk:[.2,.42,.08],la:[-.17,.045],ra:[.1,.3,.02]},
};
const flip=p=>{const m={ls:'rs',rs:'ls',le:'re',re:'le',lw:'rw',rw:'lw',lh:'rh',rh:'lh',lk:'rk',rk:'lk',la:'ra',ra:'la'};const o={};for(const k in p){if(k==='open')o[k]=p[k];else if(k==='hrz'||k==='hry')o[k]=-p[k];else{const v=p[k];o[m[k]||k]=[-v[0],v[1],v[2]||0];}}return o;};
const WHO=[{h:1.75,skin:'#D9A07A',hair:'#2B2320',shirt:'#3D6FE0',pants:'#39415E',shoe:'#F4F4F4',sleeve:.05},
 {h:1.22,kid:1,skin:'#E8B48F',hair:'#33241F',pig:1,shirt:'#FF6F91',pants:'#7B5BD6',shoe:'#fff',sleeve:.1},
 {h:1.62,skin:'#E3AB86',hair:'#2A1C1A',long:1,shirt:'#FFFFFF',pants:'#3E7C86',shoe:'#FFB52E',sleeve:.35},
 {h:1.36,kid:1,skin:'#D9A07A',hair:'#241C1A',shirt:'#34B877',pants:'#C98A3C',shorts:1,shoe:'#EDEDED',sleeve:.1}];
const who=(s,i,pose,o)=>s.person(Object.assign({},WHO[i],{pose:typeof pose==='string'?POSE[pose]:pose,pid:i},o));
// the "don't touch" bumper: red and white striped ring
function bumper(s,x,y,z,r,t){const g=new THREE.Group();const n=16;for(let i=0;i<n;i++){const m=new THREE.Mesh(new THREE.TorusGeometry(r,t||r*.17,20,12,Math.PI*2/n+.01),mat(i%2?'#FFFFFF':'#F0263C',{r:.45}));m.rotation.z=i*Math.PI*2/n;g.add(m);}g.position.set(x,y,z);return s.add(g);}
async function star(s,x,y,z,h,c){await s.put('platformer','star',{x,y,z,h,mid:1,rot:12,glow:'#ffb000',gi:.35});if(c){const m=new THREE.Mesh(new THREE.TorusGeometry(h*.78,h*.075,16,80),mat(c,{e:c,ei:.45}));m.position.set(x,y,z-.05);s.add(m);}}
function sweep(s,c,z0=-3,R=4){const sh=[];sh.push([14,-.2]);sh.push([z0,-.2]);for(let i=0;i<=24;i++){const a=i/24*Math.PI/2;sh.push([z0-R*Math.sin(a),-.2+R-R*Math.cos(a)]);}sh.push([z0-R,30]);const v=[],ix=[];sh.forEach(p=>{v.push(-40,p[1],p[0],40,p[1],p[0]);});for(let i=0;i<sh.length-1;i++){const a=i*2;ix.push(a,a+1,a+2,a+1,a+3,a+2);}const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(v,3));g.setIndex(ix);g.computeVertexNormals();const m=new THREE.Mesh(g,mat(c,{ds:1,e:c,ei:.12}));s.add(m);m.castShadow=false;return m;}
