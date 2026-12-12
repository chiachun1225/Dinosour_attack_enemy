shader_type canvas_item;
render_mode blend_mix;

varying vec4 v_col;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float rune_spokes : hint_range(4.0, 16.0) = 8.0;

void vertex() {
	v_col = COLOR;
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float dist = length(p);
	float ang = atan(p.y, p.x) + progress * 3.14159;
	float fade = sin(clamp(progress, 0.0, 1.0) * 3.14159);
	float expand = mix(0.65, 0.94, sqrt(clamp(progress, 0.0, 1.0)));

	float outer_ring = 1.0 - smoothstep(0.0, 0.065, abs(dist - expand));
	float inner_ring = 1.0 - smoothstep(0.0, 0.055, abs(dist - expand * 0.62));

	// Rotating star polygon & rune ticks between inner and outer rings
	float star_r = expand * (0.68 + 0.16 * cos(ang * rune_spokes * 0.5));
	float star_line = (1.0 - smoothstep(0.0, 0.05, abs(dist - star_r))) * 0.85;
	float ticks = step(0.45, cos(ang * rune_spokes * 2.0)) * (1.0 - smoothstep(0.0, 0.09, abs(dist - expand * 0.82))) * 0.65;
	float aura = (1.0 - smoothstep(0.0, expand, dist)) * 0.22;

	float intensity = clamp((outer_ring + inner_ring + star_line + ticks + aura) * fade * 1.25, 0.0, 1.0);
	float hot = clamp((outer_ring + star_line) * 0.65, 0.0, 1.0);
	vec3 rgb = mix(v_col.rgb * 1.25, vec3(1.0), hot);
	float clip = 1.0 - smoothstep(0.96, 1.0, dist);
	COLOR = vec4(rgb, intensity * clip * v_col.a);
}
