sweep(s,'#58B947',-3.4);
for(const x of [-2.4,0,2.4]){s.disc(1.18,.2,'#FFF3D2',x,-.2,0,{sz:.8,rad:.07});}
who(s,3,'grab',{x:-2.3,z:0});await star(s,-2.72,1.62,.1,.36,'#1E9BFF');
who(s,3,flip(POSE.lean),{x:2.6-2.75+.1,z:0});await pet(s,'pig',{x:-.5,y:1.0,z:.1,h:.5});bumper(s,-.5,1.25,.1,.4,.058);
toyCam(s,2.4,0,-.1,.5,-12);
return {cam:{fov:32,pos:[0,1.35,8.2],at:[0,.72,0]},light:{range:7,center:[0,.6,0],dir:[-4,7,8],amb:.95}};
