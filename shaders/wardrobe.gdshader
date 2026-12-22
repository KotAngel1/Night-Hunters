shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
void fragment(){
	vec3 n=normalize(NORMAL);
	float incidence=abs(dot(n,normalize(VIEW)));
	float key=clamp(dot(n,normalize(vec3(-.44,.68,.59))),0.,1.);
	float rim=pow(1.-incidence,3.)*smoothstep(.0,.68,n.x);
	vec3 fabric=mix(texture(cloth,UV).rgb,texture(cloth,UV2).rgb,COLOR.a)*COLOR.rgb;
	ALBEDO=fabric*(.86+.25*key)+vec3(.11,.18,.21)*rim;
}
