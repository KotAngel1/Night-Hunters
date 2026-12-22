#include "res://shaders/north.gdshaderinc"
uniform sampler2D ridge : filter_linear, repeat_enable;
vec3 aurora(float angle,float h){
	float a=angle+.045*sin(7.*angle+seconds*.18)+.009*sin(23.*angle-seconds*.21);
	float strand=sin(13.*a-.13*seconds);
	float level=.307+.074*sin(a*5.+seconds*.11)+.038*strand+.008*sin(41.*a+.16*seconds)+.044*sin(3.*a+.14*seconds);
	float span=.195+.054*sin(7.*a-.06*seconds)+.038*strand;
	float d=(h-level)/span;
	float upper=max(d,0.);
	float intensity=(.7+.35*sin(a*4.+1.6+seconds*.07)+.24*sin(8.*a+.2*seconds)+.12*strand);
	intensity*=.81+.083*sin(190.*angle+.42*seconds)+.065*sin(530.*angle+.5*seconds)+.085*sin(a*79.-.72*seconds)+.07*sin(119.*a);
	float k=intensity*smoothstep(-.19,.018,d)*(1.-smoothstep(1.22,2.6,d))/(1.+upper*(2.5+upper*3.1));
	float purple=clamp(.24+.218*sin(a*4.+strand+seconds*.067-1.6)+.66*upper,0.,1.);
	vec3 color=k*vec3(.055+.48*purple*purple,.855-.53*purple,.36+.48*purple);
	float line=d+.62;
	color+=vec3(.055,.242,.265)*intensity*smoothstep(-.07,.06,line)*pow(max(0.,1.-line),2.);
	return color*(1.-smoothstep(.85,1.46,h));
}
vec3 horizon(vec3 r){
	float el=asin(clamp(r.y,-1.,1.));
	float az=atan(r.x,-r.z);
	float h=clamp(el,0.,1.);
	float night=1.-smoothstep(.04,.48,daylight);
	vec3 day=mix(vec3(1.,.927,.778),vec3(.413,.68,.801),smoothstep(.09,.46,h));
	day=mix(day,vec3(.091,.278,.46),smoothstep(.4,1.32,h));
	vec3 dark=mix(vec3(.14,.337,.452),vec3(.031,.105,.23),smoothstep(.01,.47,h));
	dark=mix(dark,vec3(.015,.032,.105),smoothstep(.43,1.12,h));
	vec3 dusk=mix(vec3(1.,.734,.419),vec3(.76,.379,.465),smoothstep(.12,.29,h));
	dusk=mix(dusk,vec3(.175,.226,.398),smoothstep(.19,.62,h));
	vec3 c=mix(mix(dark,day,daylight),dusk,twilight());
	if(el>.025 && daylight>.035){
		vec2 drift=r.xz/max(.06,r.y)*vec2(1.37,2.62)+vec2(.008*seconds,.001*seconds);
		float cloud=.54*noise_n(drift)+.294*noise_n(2.31*drift+.3)+.112*noise_n(5.52*drift)+.064*noise_n(10.03*drift);
		float wisp=smoothstep(.446,.746,cloud)*smoothstep(.025,.176,el);
		vec3 puff=mix(vec3(.92,.508,.307),vec3(.959,.975,.983),daylight);
		c=mix(c,puff*(1.16-.37*cloud),wisp*.69*(1.-night));
	}
	float sd=max(0.,1.-dot(r,sun_vector));
	float md=max(0.,1.-dot(r,moon_vector));
	if(night>.004 && el>.04){
		c+=night*aurora(az,el);
		vec2 grid=vec2(az*142.,el*144.);
		vec2 tile=floor(grid);
		float rand=hash_n(tile);
		vec2 off=vec2(hash_n(tile+12.),hash_n(tile+46.))*.69+.155;
		float star=smoothstep(.932,.995,rand)*(1.-smoothstep(.016,.185,length(fract(grid)-off)));
		c+=vec3(.855,.92,1.)*night*star*(.87+.13*sin(1.74*seconds+rand*380.))*smoothstep(.11,.34,el);
		c+=night*vec3(.71,.95,1.19)*(.19*exp(-md*38.)+.42/(1.+md*1290.));
		if(md<.00081){
			float cr=noise_n(r.xy*97.)*noise_n(r.xy*211.);
			c=mix(c,vec3(1.,1.,.987)-vec3(.32,.23,.17)*cr,night*(1.-smoothstep(.00068,.00081,md)));
		}
	}
	c+=(1.-night)*(vec3(.65,.18,-.21)*exp(-17.*sd)+vec3(.63,.53,.27)*exp(-sd*490.));
	c=mix(c,vec3(1.,1.,.945),(1.-night)*(1.-smoothstep(.00051,.00064,sd)));
	vec4 layers=textureLod(ridge,vec2(az/6.2831853+.5,clamp((1.-el)/1.26,.001,.999)),0.);
	vec3 peaks=layers.rgb*(mix(vec3(.17,.33,.495),vec3(1.),daylight)+twilight()*vec3(.29,-.031,-.055));
	peaks+=vec3(.004,.023,.055)*(1.-daylight);
	peaks=mix(mist(),peaks,smoothstep(-.01,.067,el));
	return mix(mist(),mix(c,peaks,layers.a),smoothstep(-.05,.023,el));
}
