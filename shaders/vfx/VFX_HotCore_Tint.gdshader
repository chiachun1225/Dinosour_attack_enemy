shader_type canvas_item;

varying vec4 v_col;

uniform float core_whiteness : hint_range(0.0, 1.0) = 0.70;
uniform float glow_boost : hint_range(0.5, 2.5) = 1.28;

void vertex() {
	v_col = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float lum = dot(tex.rgb, vec3(0.3333));

	// Dark grayscale (< 0.55) renders brooding storm clouds / dark vortex depth tinted subtly by v_col
	vec3 dark_cloud = mix(vec3(0.10, 0.12, 0.16), v_col.rgb * 0.42, clamp(lum / 0.55, 0.0, 1.0));
	// Bright grayscale (>= 0.55) renders vibrant elemental magic + blazing white-hot core
	float bright_t = smoothstep(0.50, 0.88, lum);
	float core = smoothstep(0.56, 0.96, tex.a) * smoothstep(0.82, 0.99, lum) * core_whiteness;
	vec3 magic_rgb = mix(v_col.rgb * glow_boost, vec3(1.0), core);

	vec3 final_rgb = mix(dark_cloud, magic_rgb, bright_t);
	COLOR = vec4(final_rgb, tex.a * v_col.a);
}
