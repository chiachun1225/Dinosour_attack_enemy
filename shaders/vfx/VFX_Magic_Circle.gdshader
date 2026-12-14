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

	// Stage 1 (0..0.25): rapid arcane seal deployment; Stage 2 (0.28..0.65): eruption flash; Stage 3: dissolve
	float deploy = smoothstep(0.0, 0.22, progress);
	float fade = 1.0 - smoothstep(0.70, 1.0, progress);
	float seal_r = mix(0.28, 0.90, sqrt(clamp(progress * 1.35, 0.0, 1.0)));

	float ang_cw = atan(p.y, p.x) + progress * 4.2;
	float ang_ccw = atan(p.y, p.x) - progress * 3.4;

	float outer_ring = 1.0 - smoothstep(0.0, 0.055, abs(dist - seal_r));
	float mid_ring = 1.0 - smoothstep(0.0, 0.042, abs(dist - seal_r * 0.72));
	float inner_ring = 1.0 - smoothstep(0.0, 0.038, abs(dist - seal_r * 0.36));

	// Counter-rotating dual star polygons inside magic seal
	float star1_r = seal_r * (0.58 + 0.16 * cos(ang_cw * rune_spokes * 0.5));
	float star2_r = seal_r * (0.58 + 0.16 * cos(ang_ccw * rune_spokes * 0.5 + 3.14159 / rune_spokes));
	float stars = max(
		1.0 - smoothstep(0.0, 0.042, abs(dist - star1_r)),
		1.0 - smoothstep(0.0, 0.042, abs(dist - star2_r))
	) * 0.88;

	// Arcane rune ticks between mid_ring and outer_ring
	float rune_band = 1.0 - smoothstep(0.0, 0.075, abs(dist - seal_r * 0.81));
	float rune_ticks = step(0.30, cos(ang_cw * rune_spokes * 2.5)) * rune_band * 0.75;

	// Eruption flash at center around progress ~ 0.32
	float erupt_pulse = exp(-pow((progress - 0.34) * 5.5, 2.0));
	float core_flash = (1.0 - smoothstep(0.0, seal_r * 0.55, dist)) * erupt_pulse * 0.95;
	float base_aura = (1.0 - smoothstep(0.0, seal_r, dist)) * 0.22;

	float intensity = clamp((outer_ring + mid_ring + inner_ring + stars + rune_ticks + core_flash + base_aura) * deploy * fade * 1.25, 0.0, 1.0);
	float hot = clamp((outer_ring + stars) * 0.65 + core_flash, 0.0, 1.0);
	vec3 rgb = mix(v_col.rgb * 1.3, vec3(1.0), hot);
	float clip = 1.0 - smoothstep(0.96, 1.0, dist);
	COLOR = vec4(rgb, intensity * clip * v_col.a);
}
