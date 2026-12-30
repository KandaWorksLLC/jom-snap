s.box(200,.2,160,'#F2C879',0,-.42,-40,{rad:.05});
// two banks and the mud between them
for(const q of [-1,1]){s.box(4.6,.5,2.9,q<0?'#5BB4FF':'#FF7A93',q*3.25,-.42,-.15,{rad:.2});s.box(4.3,.12,2.6,'#FFF3D2',q*3.25,0,-.15,{rad:.06});}
s.disc(1.3,.2,'#7A4A2C',0,-.36,-.1,{sz:1.15,rad:.08,r:.25,wob:.06});[[.35,.3],[-.4,-.1],[.1,-.6]].forEach(p=>s.ball(.13,'#8C5735',p[0],-.18,p[1],{sy:.6,r:.2}));
// stands with a cheering crowd
for(let i=0;i<4;i++)s.box(13,.55,1.0,i%2?'#FFFFFF':'#FFD65C',0,-.3+i*.5,-3.4-i*.95,{rad:.08});
const L=['cat','dog','koala','monkey','elephant','bee','cow','crab','giraffe','lion','parrot','polar','tiger','beaver','deer','pig','caterpillar','hog'];const r=rnd(5);
for(let i=0;i<4;i++)for(let k=0;k<10;k++){const x=-5.4+k*1.2+(i%2?.3:-.2);await pet(s,L[(i*7+k*3)%L.length],{x,y:.25+i*.5,z:-3.35-i*.95,h:.72+r()*.12,rot:-x*4,anim:r()>.5?'dance':'gesture-positive',t:r()});}
for(const q of [-1,1]){await s.put('minigolf','flag-large-'+(q<0?'blue':'red'),{x:q*5.0,y:-.3,z:-2.3,h:3.3,rot:q<0?0:180});}
await pet(s,'penguin',{x:-3.15,y:.12,z:-.1,h:1.3,rz:13,rot:38,anim:'gesture-positive',t:.2});await pet(s,'fox',{x:-1.75,y:.12,z:.1,h:1.45,rz:15,rot:38,anim:'gesture-positive',t:.2});
await pet(s,'panda',{x:1.8,y:.12,z:.1,h:1.45,rz:-15,rot:-38,anim:'gesture-positive',t:.2});await pet(s,'chick',{x:3.2,y:.12,z:-.1,h:1.25,rz:-13,rot:-38,anim:'gesture-positive',t:.2});
s.tube([[-6,.8,.3],[-3,.72,.45],[-1.6,.64,.6],[0,.58,.6],[1.6,.64,.6],[3,.72,.45],[6,.8,.3]],.06,'#E7B66B',{r:.9});
s.box(.14,.22,.22,'#FFC21A',0,.47,.6,{rad:.04});s.box(.36,.42,.03,'#FFC21A',0,.04,.6,{rad:.012});
return {cam:{fov:30,pos:[-1.25,1.9,8.8],at:[-1.25,.3,0],dof:.03},bg:['#2FB0FA','#D2F3FF'],light:{range:10,center:[0,1,-1.5],dir:[-4,7,7]}};
