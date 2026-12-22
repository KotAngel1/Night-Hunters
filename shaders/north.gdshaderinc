uniform float daylight=1.0;
uniform float hour=11.0;
uniform float seconds=0.0;
uniform vec3 sun_vector=vec3(0.26,0.27,-0.91);
uniform vec3 moon_vector=vec3(0.14,0.29,-0.92);
float hash_n(vec2 p){
	vec3 p3=fract(p.xyx*vec3(.1031,.103,.0973));
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float noise_n(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash_n(i),hash_n(i+vec2(1.,0.)),f.x),mix(hash_n(i+vec2(0.,1.)),hash_n(i+vec2(1.)),f.x),f.y);
}
float twilight(){return 4.*daylight*(1.-daylight);}
vec3 mist(){
	return mix(mix(vec3(.107,.193,.325),vec3(.683,.789,.871),daylight),vec3(.98,.68,.5),twilight()*.75);
}
vec3 sky_tint(){
	return mix(vec3(.31,.462,.66),vec3(1.),daylight)+vec3(.157,-.025,-.072)*twilight();
}

