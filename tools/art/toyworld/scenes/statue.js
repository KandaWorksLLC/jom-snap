sweep(s,'#5B3FD6',-5,5);
const tc=['#FF4D6D','#1E9BFF','#FFC21A','#2FCB6B','#FF8A1E','#A07BFF'];
for(let i=-5;i<=5;i++)for(let k=0;k<4;k++){const on=((i*3+k*5+30)%4)===0;s.box(.94,.1,.94,tc[(i+k*2+12)%6],i,-.1,-2+k,{rad:.05,e:tc[(i+k*2+12)%6],ei:on?.55:.05});}
await pet(s,'lion',{x:0,y:0,z:-3.0,h:2.7,rot:180,anim:'idle',t:.2});
for(const q of [-1,1]){s.box(1.05,1.9,.8,'#2B2F55',q*3.6,0,-2.7,{rad:.12});for(const [y,r] of [[.55,.36],[1.35,.27]]){cyl(s,r,r,.1,'#FFFFFF',q*3.6,y,-2.28,{rx:90});cyl(s,r*.8,r*.8,.12,'#3D4478',q*3.6,y,-2.26,{rx:90});s.ball(r*.35,'#FFC21A',q*3.6,y,-2.22,{sz:.5});}}
for(const [x,y] of [[-2.2,3.1],[2.2,3.15]])s.ball(.001,'#fff',x,y,-3);
who(s,0,'cheer',{x:-2.1,z:0});who(s,1,'cheer',{x:-.72,z:.25});who(s,2,'wave',{x:.75,z:0});who(s,3,'cheer',{x:2.1,z:.25});
return {cam:{fov:30,pos:[0,1.6,7.3],at:[0,.98,0],dof:.03},light:{range:8,center:[0,1,-1],dir:[-4,7,7],amb:.9}};
