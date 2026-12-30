// a plain living room, as the phone's camera would see it. ROOMP = players in it
const WALL='#EADFD0',FL='#C99B6B';
s.box(14,.2,9,FL,0,-.2,-.5,{rad:.02});for(let i=-7;i<7;i+=.7)s.box(.012,.004,9,'#A97C50',i,0,-.5,{rad:.001});
s.box(14,5,.2,WALL,0,0,-3.6,{rad:.02});s.box(14,.22,.06,'#fff',0,0,-3.48,{rad:.02});
s.box(2.3,1.7,.08,'#fff',-3.1,1.55,-3.48,{rad:.04});s.box(2.06,1.46,.06,'#BFE4FA',-3.1,1.67,-3.45,{rad:.02,e:'#BFE4FA',ei:.5});s.box(.07,1.5,.09,'#fff',-3.1,1.65,-3.44,{rad:.02});
s.box(.95,.7,.06,'#4B4238',1.1,2.0,-3.47,{rad:.02});s.box(.8,.55,.06,'#E88E5A',1.1,2.07,-3.45,{rad:.02});s.box(.6,.8,.06,'#4B4238',2.2,1.9,-3.47,{rad:.02});s.box(.48,.66,.06,'#5E9CA6',2.2,1.97,-3.45,{rad:.02});
await s.put('furniture','loungeSofa',{x:1.75,y:0,z:-2.75,w:2.5,flat:'#8A93B8'});
await s.put('furniture','bookcaseOpen',{x:-1.15,y:0,z:-3.15,h:2.0,flat:'#A9774A'});
await s.put('furniture','pottedPlant',{x:-4.4,y:0,z:-2.7,h:1.5});await s.put('furniture','lampRoundFloor',{x:3.5,y:0,z:-2.9,h:1.9});
s.disc(2.6,.03,'#E3D3BE',0,0,-.2,{sz:.55,rad:.01});
who(s,0,'grab',{x:-1.95,z:.05});who(s,1,'squat',{x:-.55,z:.3});who(s,2,flip(POSE.lean),{x:1.0,z:0});
s.person({h:1.7,skin:'#C98F68',hair:'#4a3222',shirt:'#C9B08A',pants:'#6d6f7a',pose:POSE.stand,x:3.3,z:-1.7,rot:-20});
return {cam:{fov:30,pos:[0,1.5,7.1],at:[0,1.32,0]},bg:['#EADFD0'],light:{range:8,center:[0,1,-1],dir:[-4,7,7],sun:'#FFE9CC'}};
