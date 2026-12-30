s.box(200,.2,160,'#F2C879',0,-.42,-40,{rad:.05});
// two banks and the mud between them
for(const q of [-1,1]){s.box(4.6,.5,2.9,q<0?'#5BB4FF':'#FF7A93',q*3.25,-.42,-.15,{rad:.2});s.box(4.3,.12,2.6,'#FFF3D2',q*3.25,0,-.15,{rad:.06});}
s.disc(1.3,.2,'#7A4A2C',0,-.36,-.1,{sz:1.15,rad:.08,r:.25,wob:.06});[[.35,.3],[-.4,-.1],[.1,-.6]].forEach(p=>s.ball(.13,'#8C5735',p[0],-.18,p[1],{sy:.6,r:.2}));
// stands with a cheering crowd
for(let i=0;i<4;i++)s.box(13,.55,1.0,i%2?'#FFFFFF':'#FFD65C',0,-.3+i*.5,-3.4-i*.95,{rad:.08});
const L=['cat','dog','koala','monkey','elephant','bee','cow','crab','giraffe','lion','parrot','polar','tiger','beaver','deer','pig','caterpillar','hog'];const r=rnd(5);
for(let i=0;i<4;i++)for(let k=0;k<10;k++){const x=-5.4+k*1.2+(i%2?.3:-.2);await pet(s,L[(i*7+k*3)%L.length],{x,y:.25+i*.5,z:-3.35-i*.95,h:.72+r()*.12,rot:-x*4,anim:r()>.5?'dance':'gesture-positive',t:r()});}
for(const q of [-1,1]){await s.put('minigolf','flag-large-'+(q<0?'blue':'red'),{x:q*5.0,y:-.3,z:-2.3,h:3.3,rot:q<0?0:180});}
who(s,0,'tug',{x:-3.0,z:-.15,y:.12});who(s,1,'tug',{x:-1.75,z:.15,y:.12});
who(s,3,flip(POSE.tug),{x:1.55,z:.15,y:.12});who(s,2,flip(POSE.tug),{x:2.75,z:-.15,y:.12});
s.tube([[-6,1.0,.2],[-3,1.05,.16],[-1.6,.82,.36],[-.3,.78,.3],[1.4,.88,.4],[2.5,1.0,.16],[6,1.0,.2]],.05,'#E7B66B',{r:.9});
s.box(.12,.2,.2,'#FFC21A',-.42,.68,.3,{rad:.04});const f=s.box(.34,.42,.03,'#FFC21A',-.42,.27,.3,{rad:.012});
return {cam:{fov:30,pos:[0,1.7,8.3],at:[0,1.15,0],dof:.03},bg:['#2FB0FA','#D2F3FF'],light:{range:10,center:[0,1,-1.5],dir:[-4,7,7]}};
