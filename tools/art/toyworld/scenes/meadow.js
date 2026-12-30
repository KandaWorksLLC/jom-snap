// Dodge & Grab, world 1: a toy meadow stage
s.box(200,.2,160,'#8ADB57',0,-.32,-40,{rad:.05});
s.disc(4.6,.22,'#F6E3B4',0,-.12,-.1,{sz:.5,rad:.1});s.disc(4.2,.04,'#FFF3D2',0,.09,-.1,{sz:.5,rad:.02});
for(const h of [[-9,-13,7,'#6CCB3F'],[8,-15,8,'#5FBF3A'],[0,-19,10,'#7FD84C'],[-20,-20,9,'#5FBF3A'],[21,-20,9,'#6CCB3F']])s.ball(h[2],h[3],h[0],-h[2]*.62,h[1],{sx:1.35});
const r=rnd(77);const tr=[];for(let i=0;i<13;i++){const x=-7.6+i*1.27;if(Math.abs(x)<1.2)continue;tr.push([x,-.13,-4.2-r()*2.2,.9+r()*.35]);}
await many(s,[['platformer','tree',2],['platformer','tree-pine',2.4],['coaster','tree-large',2]],tr);
await many(s,[['platformer','hedge',.55]],[[-3.9,-.12,-2.6],[-2.8,-.12,-2.75],[2.9,-.12,-2.75],[4,-.12,-2.6]]);
await many(s,[['platformer','flowers',.32],['platformer','flowers-tall',.5],['platformer','mushrooms',.4],['platformer','grass',.28]],[[-4.3,-.1,.9],[-3.7,-.1,1.7],[4.2,-.1,1],[3.6,-.1,1.7],[-4.6,-.1,-1],[4.6,-.1,-1],[-2.2,-.1,-2.2],[2.3,-.1,-2.2]]);
await s.put('minigolf','windmill',{x:3.9,y:.6,z:-10,h:3.6,rot:-20});
await s.put('platformer','fence-straight',{x:0,y:-.12,z:-3,w:1.4});
cloud(s,-7,4.7,-18,.9);cloud(s,6.4,5.3,-20,1);cloud(s,.4,4.2,-24,.8);
