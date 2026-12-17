shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform bool snow;
uniform vec2 roof;

void vertex() {
	// Instance seeds are local to the lot. Keep the roof dry at any expansion.
	vec3 p = INSTANCE_CUSTOM.xyz;
	p.y = mod(p.y - TIME * (snow ? 1.25 : 8.4), 14.0) - 0.38;
	p.x += snow ? sin(TIME + p.z) * 0.48 : p.y * 0.11;
	if (abs(p.x) < roof.x + 0.18 && abs(p.z) < roof.y + 0.18) {
		p.x += p.x < 0.0 ? 14.0 : -14.0;
	}
	MODELVIEW_MATRIX = mat4(vec4(1.,0.,0.,0.),vec4(0.,1.,0.,0.),vec4(0.,0.,1.,0.),
		VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + p, 1.0));
}

void fragment() {
	ALBEDO = snow ? vec3(1.,0.98,1.) : vec3(0.74,0.90,1.);
	ALPHA = snow ? 0.93 : 0.67;
}
