shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled;
uniform vec3 focus;
uniform float wind;
uniform vec3 tint : source_color;
varying float opacity;
void vertex(){
	vec4 a = INSTANCE_CUSTOM;
	vec3 p = MODEL_MATRIX[3].xyz;
	float t = TIME*(1.+a.y*.62);
	p.x += t*wind + .65*sin(1.8*t+a.x*19.);
	p.y = mod(p.y-t*(.93+wind*.44),14.);
	p.z += .52*cos(2.2*t+a.z*12.);
	p.xz = mod(p.xz-focus.xz+vec2(17.),vec2(34.))+focus.xz-vec2(17.);
	vec3 q = (VIEW_MATRIX*vec4(p,1.)).xyz;
	opacity = smoothstep(.0,.32,p.y)*smoothstep(.5,2.5,-q.z)*(1.-smoothstep(13.,19.,length(p.xz-focus.xz)));
	q.xy += VERTEX.xy*(.032+.066*a.w)*vec2(1.,1.+wind*.30);
	POSITION = PROJECTION_MATRIX*vec4(q,1.);
}
void fragment(){
	float d = length(UV-.5);
	ALBEDO = tint;
	ALPHA = opacity*(1.-smoothstep(.16,.5,d))*.89;
}
