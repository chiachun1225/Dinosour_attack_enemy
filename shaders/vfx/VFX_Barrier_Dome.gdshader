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
	float pop = smoothstep(0.0, 0.16, progress);
	float fade = 1.0 - smoothstep(0.68, 1.0, progress);
	float dome_r = mix(0.62, 0.92, sqrt(clamp(progress * 1.4, 0.0, 1.0)));

	float inside = 1.0 - smoothstep(dome_r - 0.04, dome_r, r);
	float rim = smoothstep(dome_r * 0.52, dome_r, r) * inside;

	// Diamond / hexagonal lattice lines across spherical dome surface
	vec2 sp = p / max(0.001, dome_r);
	float z = sqrt(max(0.0, 1.0 - dot(sp, sp)));
	vec2 sph = sp / (0.65 + z * 0.55) * facet_density;
	float g1 = abs(fract(sph.x + sph.y * 0.577 + progress * 0.6) - 0.5);
	float g2 = abs(fract(sph.x - sph.y * 0.577 - progress * 0.4) - 0.5);
	float lattice = (1.0 - smoothstep(0.0, 0.09, min(g1, g2))) * inside * 0.55;

	// Top-left specular highlight
	float spec = smoothstep(0.42, 0.0, length(sp - vec2(-0.32, -0.36))) * inside * 0.7;

	float alpha = clamp((rim * 0.85 + lattice + spec + inside * 0.14) * pop * fade, 0.0, 1.0);
	float hot = clamp(spec + smoothstep(0.72, 0.98, rim) * 0.65 + lattice * 0.5, 0.0, 1.0);
	vec3 rgb = mix(v_col.rgb * 1.2, vec3(1.0), hot);
	COLOR = vec4(rgb, alpha * v_col.a);
}
