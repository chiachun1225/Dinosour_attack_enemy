shader_type canvas_item;
render_mode blend_mix;

varying vec4 v_col;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float facet_density : hint_range(4.0, 18.0) = 9.0;

void vertex() {
	v_col = COLOR;
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);

	// Stage 1 (0..0.24): light streams rise to condense dome; Stage 2 (0.24..0.78): crystalline barrier + orbiting stars
	float pop = smoothstep(0.10, 0.30, progress);
	float fade = 1.0 - smoothstep(0.72, 1.0, progress);
	float dome_r = mix(0.55, 0.88, sqrt(clamp((progress - 0.08) * 1.4, 0.0, 1.0)));

	float inside = 1.0 - smoothstep(dome_r - 0.04, dome_r, r);
	float rim = smoothstep(dome_r * 0.48, dome_r, r) * inside;

	vec2 sp = p / max(0.001, dome_r);
	float z = sqrt(max(0.0, 1.0 - dot(sp, sp)));
	vec2 sph = sp / (0.62 + z * 0.55) * facet_density;
	float g1 = abs(fract(sph.x + sph.y * 0.577 + progress * 0.7) - 0.5);
	float g2 = abs(fract(sph.x - sph.y * 0.577 - progress * 0.5) - 0.5);
	float lattice = (1.0 - smoothstep(0.0, 0.095, min(g1, g2))) * inside * 0.62;

	float spec = smoothstep(0.42, 0.0, length(sp - vec2(-0.30, -0.34))) * inside * 0.75;

	// 3 Orbiting guardian star motes circling the barrier dome!
	float orbit_glow = 0.0;
	for (int i = 0; i < 3; i++) {
		float a = progress * 7.5 + float(i) * 2.094395;
		vec2 op = vec2(cos(a) * dome_r * 0.98, sin(a) * dome_r * 0.38);
		orbit_glow += smoothstep(0.16, 0.0, length(p - op));
	}
	orbit_glow = clamp(orbit_glow, 0.0, 1.0) * smoothstep(0.05, 0.25, progress);

	float alpha = clamp(((rim * 0.88 + lattice + spec + inside * 0.16) * pop + orbit_glow) * fade, 0.0, 1.0);
	float hot = clamp(spec + orbit_glow + smoothstep(0.70, 0.98, rim) * 0.68 + lattice * 0.5, 0.0, 1.0);
	vec3 rgb = mix(v_col.rgb * 1.25, vec3(1.0), hot);
	COLOR = vec4(rgb, alpha * v_col.a);
}
