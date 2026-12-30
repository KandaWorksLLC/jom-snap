who(s,0,'grab',{x:-1.95,z:.05,y:.12});who(s,1,'squat',{x:-.55,z:.3,y:.12});who(s,2,flip(POSE.lean),{x:1.0,z:0,y:.12});
// buddies with bumpers
await pet(s,'pig',{x:-.42,y:1.08,z:.3,h:.56});bumper(s,-.42,1.36,.3,.44,.062);
await pet(s,'tiger',{x:.82,y:1.32,z:.1,h:.56,rot:-14});bumper(s,.82,1.6,.1,.44,.062);
await pet(s,'penguin',{x:-3.0,y:.5,z:.1,h:.52,rot:20});bumper(s,-3.0,.77,.1,.41,.058);
await star(s,-2.52,2.05,.1,.36,PC[0]);await star(s,.32,.52,.35,.34,PC[1]);await star(s,2.62,1.02,.1,.36,PC[2]);await star(s,-1.2,2.42,0,.34,PC[1]);await star(s,2.3,2.15,0,.34,PC[2]);
return {cam:{fov:30,pos:[0,1.5,7.1],at:[0,1.32,0],dof:.03},bg:['#2FB0FA','#D2F3FF'],light:{range:9,center:[0,1,-1.5],dir:[-4,7,7]}};
