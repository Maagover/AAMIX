shader_type canvas_item;
render_mode unshaded;
uniform vec2 angles = vec2(0.0);
varying vec3 projected;
varying vec4 tint;

void vertex() {
	// Project the four corners of a rigid 296 x 402 card. Pass u/z, v/z
	// and 1/z to keep the print continuous across the triangle diagonal.
	vec2 half_size = vec2(148.0,201.0);
	vec2 p = VERTEX - half_size;
	float yaw = angles.x;
	float pitch = angles.y;
	float depth = -sin(yaw)*p.x;
	vec3 rotated = vec3(cos(yaw)*p.x,cos(pitch)*p.y-sin(pitch)*depth,
	                    sin(pitch)*p.y+cos(pitch)*depth);
	float q = 930.0 / (930.0 + rotated.z);
	VERTEX = half_size + rotated.xy * q;
	projected = vec3(UV,1.0)*q;
	tint = COLOR;
}

void fragment() {
	vec2 st = projected.xy/projected.z;
	if (cos(angles.x)<0.0) {st.x=1.0-st.x;}
	vec2 edge=abs(st-0.5)*vec2(1.0,1.358)-vec2(0.465,0.644);
	float d=length(max(edge,vec2(0.0)))+min(max(edge.x,edge.y),0.0)-0.035;
	vec4 ink=texture(TEXTURE,st)*tint;
	float sweep = st.x + st.y*0.32 - 0.66 - sin(angles.x)*0.88 + angles.y*0.23;
	float sheen=(1.0-smoothstep(0.0,0.23,abs(sweep))) * min(length(angles)*0.32,0.23);
	ink.rgb=ink.rgb*(0.77+0.23*abs(cos(angles.x)))+vec3(1.0,0.93,0.68)*sheen;
	ink.a*=1.0-smoothstep(-0.002,0.002,d);
	COLOR=ink;
}
