shader_type canvas_item;

varying vec4 v_col;

uniform float core_whiteness : hint_range(0.0, 1.0) = 0.68;
uniform float glow_boost : hint_range(0.5, 2.5) = 1.2;

void vertex() {
	v_col = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float core = smoothstep(0.52, 0.96, tex.a) * core_whiteness;
	vec3 rgb = mix(v_col.rgb * glow_boost, vec3(1.0), core);
	COLOR = vec4(rgb, tex.a * v_col.a);
}
