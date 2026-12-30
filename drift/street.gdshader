shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D pavement : source_color, repeat_enable, filter_linear_mipmap;
uniform float half_road;
uniform float lane_width;
uniform float line_inset;
uniform vec2 car;
uniform vec2 forward_dir;
varying vec3 world;

void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment(){
	vec3 asphalt = texture(pavement, vec2(UV.x, -UV.y * 0.0225)).rgb;
	float x = abs(UV.x - 0.5)*2.0*half_road;
	float y = UV.y;
	float from_curb = half_road - x;
	float blur = min(0.12, fwidth(x)*0.43);
	float stripe = 1.0 - smoothstep(0.065,0.095+blur,abs(x-0.5*lane_width));
	float broken = 1.0-smoothstep(0.97,1.03,abs(mod(y,5.1)-2.55));
	float paint = max(stripe*broken,1.0-smoothstep(0.08,0.12+blur,abs(from_curb-line_inset)));
	float edge = 1.0-smoothstep(0.0,0.20,from_curb);
	vec3 road = mix(asphalt*1.14,vec3(0.62,0.6,0.66),paint*0.79);
	float grit = clamp((asphalt.g-0.045)*10.0,0.0,1.0);
	float color_mix = smoothstep(-0.15,0.3,sin(y*0.17+UV.x*3.0));
	vec3 neon = mix(vec3(0.055,0.65,0.97),vec3(1.0,0.065,0.39),color_mix);
	float bands = pow(abs(sin(y*0.23+UV.x*3.1)),6.0);
	float reflection = smoothstep(0.37*lane_width,half_road,x)*0.28*(bands+0.21);
	road += neon * reflection * (0.25+1.15*grit);
	road += edge*vec3(0.33,0.17,0.035);
	vec2 d=world.xz-car;
	float z=dot(d,forward_dir);
	float w=abs(dot(d,vec2(-forward_dir.y,forward_dir.x)));
	float cones=1.0-smoothstep(0.23,1.1+max(z,0.0)*0.29,abs(w-0.65));
	float lights=cones*smoothstep(1.68,2.1,z)*(1.0-smoothstep(2.0,13.7,z));
	road += vec3(0.22,0.31,0.38)*lights*(0.6+grit*0.45);
	float rear = (1.0-smoothstep(0.05,0.66,abs(w-0.71))) * smoothstep(1.34,2.0,-z)*(1.0-smoothstep(2.0,4.7,-z));
	road += vec3(0.62,0.015,0.005)*rear*grit;
	ALBEDO = road;
}
