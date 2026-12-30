sweep(s,'#FFB400',-3.4,5).position.y=-.45;
const rays=[];for(let i=0;i<14;i++){const a=i/14*Math.PI*2;}
const P=[[0,1.0,'#1E9BFF','fox',2],[-2.0,.62,'#FF4D6D','bunny',1],[2.0,.4,'#FFC21A','penguin',3],[3.75,.2,'#2FCB6B','panda',4]];
for(const [x,h,c] of P){s.box(1.75,h+.45,1.5,'#FFFFFF',x,-.65,-.2,{rad:.12});s.box(1.79,.16,1.54,c==='#FFC21A'?'#FF8A1E':c,x,h-.36,-.2,{rad:.07});}
const im=['./out/_p0.png','./out/_p1.png','./out/_p2.png','./out/_p3.png'];
await s.photo(im[0],1.25,1.25,-.12,1.65,-.35,{rot:4,rz:2,rx:-5});await s.photo(im[1],1.05,1.05,-2.1,1.14,-.35,{rot:8,rz:-3,rx:-5});await s.photo(im[2],1.05,1.05,1.9,.92,-.35,{rot:-6,rz:3,rx:-5});await s.photo(im[3],1.0,1.0,3.65,.68,-.35,{rot:-9,rz:-2,rx:-5});
await pet(s,'fox',{x:.55,y:.8,z:.32,h:.62,rot:-8,anim:'gesture-positive',t:.2});await pet(s,'bunny',{x:-1.42,y:.42,z:.32,h:.58,rot:8,anim:'dance',t:.2});await pet(s,'penguin',{x:2.55,y:.2,z:.32,h:.5,rot:-14,anim:'dance',t:.5});await pet(s,'panda',{x:4.28,y:0,z:.32,h:.52,rot:-20,anim:'dance',t:.35});
await s.put('mini-arena','trophy',{x:-.62,y:.8,z:.35,h:.62,rot:10,glow:'#ffb000',gi:.2});
const cc=['#FF4D6D','#2FCB6B','#FFFFFF','#1E9BFF','#FF8A1E'];const r=rnd(21);for(let i=0;i<120;i++)s.box(.1,.02,.065,cc[i%5],-5+r()*10.5,.2+r()*3.6,-2.2+r()*2.8,{rad:.006,rx:r()*180,rz:r()*180});
const PT={};P.forEach(q=>PT[q[4]]=[q[0],(q[1]-.36-.65)/2,.56]);
return {pts:PT,cam:{fov:34,pos:[.75,1.6,8.8],at:[.75,.72,0]},light:{range:8,center:[0,.8,0],dir:[-4,7,8],amb:.95}};
