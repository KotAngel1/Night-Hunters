shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled, fog_disabled;
#include "res://shaders/north.gdshaderinc"
uniform int kind = 0;
uniform sampler2D bough : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 fire_a = vec4(0.);
uniform vec4 fire_b = vec4(0.);
uniform vec3 lamp_0=vec3(0.);
uniform vec3 lamp_1=vec3(0.);
uniform vec3 lamp_2=vec3(0.);
uniform vec3 lamp_3=vec3(0.);
uniform float fog_far=141.;
varying vec3 wp;
varying vec3 lp;
varying vec3 sn;
varying vec4 tint;
varying vec3 direct_col;
void vertex(){
	lp=VERTEX;
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float movement=sin(seconds*.75-0.46*wp.z+.32*wp.x)+.31*sin(seconds*1.52-wp.z*.76);
	if(kind==2){
		float h=max(0.,VERTEX.y-1.6);
		VERTEX.x+=.00059*h*h*movement;
		if(UV2.x>.5 && UV2.x<1.5){
			VERTEX.y+=.038*UV2.y*movement;
			VERTEX.z+=.024*UV2.y*movement;
		}
	}
	if(kind==3){VERTEX.x+=max(0.,VERTEX.y)*.112*movement;}
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	sn=normalize(mat3(MODEL_MATRIX)*NORMAL);
	tint=COLOR;
}
float illumination(vec3 q,float limit,float decay){
	vec3 delta=q-wp;
	float d2=dot(delta,delta);
	float a=clamp(1.-d2/limit,0.,1.);
	return a*a/(1.+d2*decay);
}
float ridges(vec2 q){
	return .51*noise_n(q)+.279*noise_n(q*2.39+14.28)+.15*noise_n(q*5.13)+.061*noise_n(q*10.4);
}
void fragment(){
	if(CAMERA_POSITION_WORLD.y<-.01 && wp.y<.012){discard;}
	vec3 sun=daylight>.25?sun_vector:moon_vector;
	vec3 key=normalize(vec3(sun.x,.62,sun.z));
	vec3 view_vec=CAMERA_POSITION_WORLD-wp;
	float dist=length(view_vec);
	vec3 view_dir=normalize(view_vec);
	float fog=smoothstep(6.,fog_far,dist);
	fog+=.076*(1.-fog)*smoothstep(3.,48.,dist)*(1.-smoothstep(1.,9.,wp.y));
	vec3 pigment=tint.rgb;
	vec3 light_color=sky_tint();
	float inside=0.;
	vec3 n=normalize(sn);
	float spec=0.;
	float shade=1.;
	float snow=0.;
	if(kind==2){
		if(UV2.x>.5 && UV2.x<1.5){
			vec4 tex=texture(bough,UV);
			float cutoff=mix(.43,.21,smoothstep(5.,91.,dist));
			if(tex.a<cutoff){discard;}
			pigment=tex.rgb*tint.rgb*1.15;
			snow=smoothstep(.32,.65,tex.b);
			pigment=mix(pigment*vec3(.69,.84,.83),pigment*vec3(.96,1.,1.04),snow);
			shade=.78+.22*smoothstep(0.,8.,lp.y)+.08*noise_n(wp.xz+wp.y);
			shade+=.19*pow(max(0.,dot(-key,view_dir)),4.)*(1.-snow);
		}else if(UV2.x>1.5){
			pigment*=.83+.14*sin(301.*length(lp.xz)+8.*noise_n(lp.xz*16.));
		}else{
			vec2 uv=lp.xz*vec2(48.,-45.)+vec2(lp.y*.85,lp.y*.37);
			float corr=noise_n(uv+lp.y*1.2);
			vec2 bark=vec2(uv.x+uv.y+corr*1.65,lp.y*4.4+corr);
			float grain=ridges(bark);
			float flake=noise_n(bark*4.38+grain*5.);
			pigment=mix(vec3(.128,.089,.065),vec3(.49,.383,.301),smoothstep(.2,.82,grain));
			pigment*=.76+.35*flake+.22*corr;
			pigment+=smoothstep(.63,.78,noise_n(bark*.36))*vec3(.077,.127,.106);
			snow=smoothstep(.68,.89,flake*.45+grain*.36+.37*max(0.,n.y)+.24*max(0.,n.z));
			pigment=mix(pigment,vec3(.79,.871,.92),snow);
			shade=.61+.34*smoothstep(.0,.48,lp.y);
		}
	}else if(kind==1){
		vec2 grid=wp.xz;
		float detail=1.-smoothstep(8.,39.,dist);
		float drift=ridges(grid*vec2(.45,1.3)+wp.y);
		float dust=hash_n(floor(grid*161.));
		float crust=noise_n(grid*24.);
		float streaks=noise_n(grid*vec2(.66,6.8)+drift*3.1);
		float icy=pow(dust,56.)*max(0.,sin(dot(view_dir,vec3(47.,11.,26.))+drift*92.));
		float breeze=1.+.117*(drift-.5)+detail*(.078*(streaks-.5)+.062*(crust-.5)+.046*(dust-.5));
		float ao=tint.r;
		pigment=vec3(.795,.87,.956)*breeze*(.86+.14*n.y)*ao;
		pigment=mix(pigment,vec3(.245,.263,.252)+.13*crust,smoothstep(.53,.69,1.-ao+.35*drift+.105*streaks));
		spec=.31*icy*detail;
		snow=1.;
	}else if(kind==4 || kind==5 || kind==6){
		vec2 grid=vec2(wp.x-wp.z*.78,wp.y*1.3+wp.z*.53);
		float fracture=ridges(grid*2.74+wp.z*.41);
		float pebble=noise_n(grid*46.+fracture*5.);
		float splits=abs(noise_n(grid*vec2(2.42,4.27)+fracture*1.66)-.5);
		pigment*=.57+.69*fracture+.27*pebble;
		pigment*=.62+.38*smoothstep(.003,.051,splits);
		if(kind==4){
			snow=smoothstep(.29,.64,tint.a*.54+.46*n.y+fracture*.57-.34);
			pigment=mix(pigment,vec3(.8,.875,.96)*(.853+.216*fracture+.091*pebble),snow);
			shade=.66+.34*smoothstep(.0,.48,lp.y);
		}else{
			inside=max(smoothstep(51.,56.,wp.z),smoothstep(435.,441.,-wp.z))*(1.-smoothstep(12.,15.,wp.y));
			light_color=mix(light_color,vec3(.61,.67,.76),inside);
			if(kind==6){pigment=pigment*1.36+.055;}
			if(kind==5 && tint.r>.95 && tint.g>.57 && tint.b<.57){pigment=vec3(1.95,1.31,.48);}
		}
	}else if(kind==8){
		// Natural winter coat. The fur follows the skin through the skeleton.
		vec2 fur=UV*vec2(1.,1.43);
		float strands=noise_n(vec2(fur.x*242.,fur.y*38.+.81*sin(18.*fur.x)));
		float clump=noise_n(vec2(fur.x*65.+fur.y*9.,fur.y*13.));
		float guard=noise_n(vec2(fur.x*453.,fur.y*75.));
		float hair=1.-smoothstep(4.,15.,dist);
		if(UV2.x<.5){
			pigment*=1.+hair*(.164*(clump-.5)+.269*(strands-.5)+.148*(guard-.5));
			float rim=pow(1.-abs(dot(n,view_dir)),3.);
			spec=.09*rim*(.7+strands);
		}
		else if(UV2.x>1.5){
			spec=pow(max(0.,dot(n,normalize(view_dir+key))),78.)*.91;
			if(UV2.x>2.5){pigment+=vec3(.89,.51,.084)*(1.-daylight)*.69;}
		}
	}else if(kind==10 || kind==7){
		vec2 st=vec2(lp.x-lp.z*.93,lp.y+lp.z*.54);
		float macro=noise_n(st*16.);
		float grain=noise_n(vec2(st.x*232.+macro*6.,st.y*35.));
		pigment*=.86+.108*macro+.179*grain;
		if(kind==10){
			light_color=light_color*.79+.237;
			if(pigment.b>pigment.r*.99 && pigment.g>.28){
				spec=.37*pow(max(0.,dot(n,normalize(view_dir+key))),14.)+.11*max(0.,n.y);
			}
		}
	}
	if(kind==3){shade=.57+.62*smoothstep(.0,.28,lp.y);}
	float incidence=clamp(dot(n,key),0.,1.);
	float up=clamp(.5+.5*n.y,0.,1.);
	vec3 ambient=mix(vec3(.33,.413,.531),vec3(.636,.727,.82),up);
	vec3 winter=mix(vec3(.48,.62,.768),vec3(.72,.81,.92),up);
	ambient=mix(ambient,winter,snow);
	vec3 sunlit=mix(vec3(.43,.682,.94),vec3(1.,.876,.69),daylight)+vec3(.28,.023,-.087)*twilight();
	vec3 c=pigment*shade*light_color*ambient+vec3(.006,.014,.026)*(1.-daylight);
	float heat=fire_a.w*illumination(fire_a.xyz,48.,.36)+fire_b.w*illumination(fire_b.xyz,48.,.36);
	c+=(.13+pigment)*vec3(1.37,.521,.096)*heat;
	if(kind==5 || kind==6 || kind==10 || kind==8){
		float fire=illumination(lamp_0,40.,.43)+illumination(lamp_1,40.,.43)+illumination(lamp_2,40.,.43)+illumination(lamp_3,40.,.43);
		c+=(.11+pigment)*vec3(1.28,.65,.205)*fire;
	}
	direct_col=light_color*sunlit*(.15+.46*incidence)*(pigment*shade+spec)*(1.-fog)*(1.-inside);
	if(kind==10){c+=pigment*.18;direct_col*=.72;}
	ALBEDO=vec3(1.);
	EMISSION=mix(c,mist(),fog);
}
void light(){
	if(LIGHT_IS_DIRECTIONAL){DIFFUSE_LIGHT+=direct_col*ATTENUATION;}
}
