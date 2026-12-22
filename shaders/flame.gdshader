shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform float time_s=0.;
uniform float power=1.;
uniform bool halo=false;
#include "res://shaders/north.gdshaderinc"
float tongue(float x,float h,float t,float f){
	float y=h*1.17;
	vec2 p=vec2(x*3.1+f,y*3.5-t*2.7);
	float wobble=noise_n(p)+.54*noise_n(p*2.27+.11*t)+.194*noise_n(p*4.414);
	float center=x+.186*(wobble-.85)+.132*y*sin(5.3*y+f+t*4.9);
	float k=.347*(1.-y)-abs(center)+.26*(wobble-.772);
	return smoothstep(-.09,.165,k)*(1.-smoothstep(.52,1.05,y));
}
void fragment(){
	vec2 v=UV*2.-1.;
	float d=dot(v,v);
	if(halo){
		ALBEDO=vec3(1.,.33,.038);
		ALPHA=power*(.35*exp(-d*6.)+.33*exp(-d*31.));
	}else{
		float h=1.-UV.y;
		float f=tongue(v.x,h,time_s,3.);
		f+=tongue((v.x+.267)*1.41,h*1.36,time_s*.88,.87)*.9;
		f+=tongue((v.x-.241)*1.26,h*1.28,time_s*1.22,7.3)*.95;
		float core=clamp(f*f*(1.-h),0.,1.);
		ALBEDO=mix(vec3(1.,.128,.01),vec3(1.,.734,.166),min(1.,f*1.4));
		ALBEDO=mix(ALBEDO,vec3(1.,.967,.65),core);
		ALPHA=power*min(1.,f*1.43)*smoothstep(.0,.114,h);
	}
}
