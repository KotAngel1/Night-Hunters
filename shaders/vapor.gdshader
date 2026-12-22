shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;
#include "res://shaders/north.gdshaderinc"
uniform float time_s=0.;
uniform float power=.5;
void fragment(){
	float h=1.-UV.y;
	vec2 pos=vec2((UV.x-.5)*2.-h*.24,h);
	float t=time_s*.47;
	float curl=noise_n(pos*vec2(2.,3.)-vec2(t*.3,t));
	float misty=noise_n(pos*vec2(5.,6.)-vec2(t*.21,2.1*t)+curl);
	float width=.115+.71*h;
	float d=abs(pos.x+(curl-.5)*.56);
	float smoke=(1.-smoothstep(0.,width,d))*(1.-smoothstep(.25,1.,h))*smoothstep(.0,.21,h);
	ALBEDO=mix(vec3(.545,.641,.72),vec3(.74,.678,.587),1.-h);
	ALPHA=smoke*power*(.13+.38*misty*curl);
}
