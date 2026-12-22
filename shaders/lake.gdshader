shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://shaders/skyline.gdshaderinc"
uniform sampler2D reflected : filter_linear,repeat_disable;
uniform bool mirror_ready=false;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float hairline(vec2 p){
	vec2 t=floor(p);
	vec2 local=fract(p);
	float a=4.,b=4.;
	for(int j=-1;j<2;j++){
		for(int i=-1;i<2;i++){
			vec2 cell=vec2(float(i),float(j));
			vec2 seed=vec2(hash_n(t+cell),hash_n(t+cell+.33));
			vec2 d=cell+seed*.81-local;
			float l=dot(d,d);
			b=min(b,max(a,l));
			a=min(l,a);
		}
	}
	return 1.-smoothstep(.0,.017,b-a);
}
void fragment(){
	vec2 p=vec2(wp.x,-wp.z);
	float shore=(length((p-vec2(7.,43.))/vec2(42.,29.))-1.)*29.+.96*sin(.32*p.x+.15*p.y)+.48*cos(.65*p.y-.32*p.x)+.49*sin(.67*p.x+.12*p.y);
	if(shore>.145){discard;}
	vec2 flow=p*vec2(.73,4.8);
	float a=noise_n(flow+vec2(.34,-.6)*seconds);
	float b=noise_n(flow*vec2(1.82,1.57)-vec2(.23,-1.23)*seconds);
	float fine=noise_n(p*vec2(3.21,17.)+vec2(.21,1.)*seconds);
	float swell=(a+b-1.)*.61+(fine-.5)*.25;
	vec3 n=normalize(vec3(.073*swell,1.,.04*(a-b)-.051*swell));
	vec3 toward=normalize(CAMERA_POSITION_WORLD-wp);
	vec3 ray=reflect(-toward,n);
	vec3 sky=horizon(ray);
	if(mirror_ready){
		vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
		vec2 wave=vec2(n.x,.57*n.z)*.37;
		vec3 scene=texture(reflected,clamp(uv+wave,.001,.999)).rgb;
		float fade=smoothstep(.0,.058,min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y)));
		sky=mix(sky,scene,fade);
	}
	float fresnel=pow(1.-clamp(dot(toward,n),0.,1.),3.);
	vec3 deep=mix(vec3(.028,.198,.257),vec3(.168,.48,.54),smoothstep(-6.,.12,shore))*sky_tint();
	vec3 c=mix(deep,sky,.31+.57*fresnel)*(1.+swell*.13);
	vec3 shine=daylight>.25?sun_vector:moon_vector;
	float glint=pow(max(0.,dot(normalize(ray.xz),normalize(shine.xz))),360.)*smoothstep(.055,.36,swell);
	c+=mix(vec3(.51,.824,1.),vec3(1.,.87,.64),daylight)*glint*.79;
	if(shore>-2.25){
		float floe=noise_n(p*1.83)+noise_n(p*4.77)*.28+noise_n(p*.49);
		float edge=smoothstep(-.86,-.76,shore+floe*.84-.95);
		float crack=hairline(p*1.31+noise_n(p*11.)*.054);
		vec3 ice=mix(vec3(.276,.535,.623),vec3(.79,.894,.934),.21+.34*floe+.33*crack);
		c=mix(c,ice*sky_tint()+.11*sky,edge*.89);
	}
	ALBEDO=c;
}
