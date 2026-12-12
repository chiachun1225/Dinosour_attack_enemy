shader_type canvas_item;
render_mode blend_mix;

varying vec4 v_col;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float ring_width : hint_range(0.02, 0.30) = 0.11;
uniform float inner_fill : hint_range(0.0, 1.0) = 0.26;
uniform float spoke_count : hint_range(0.0, 24.0) = 10.0;

void vertex() {
	v_col = COLOR;
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float dist = length(p);
	float eased = sqrt(clamp(progress, 0.0, 1.0));
	float outer_r = mix(0.18, 0.94, eased);
	float fade = 1.0 - smoothstep(0.45, 1.0, progress);

	float w = ring_width * mix(1.15, 0.55, progress);
	float main_ring = 1.0 - smoothstep(0.0, w, abs(dist - outer_r));

	float inner_r = outer_r * 0.66;
	float sub_ring = (1.0 - smoothstep(0.0, w * 0.65, abs(dist - inner_r))) * 0.65;

	float angle = atan(p.y, p.x);
	float spokes = 0.8 + 0.2 * cos(angle * spoke_count + progress * 8.0);

	float disc = (1.0 - smoothstep(outer_r * 0.85, outer_r, dist)) * inner_fill;
	float intensity = clamp((main_ring * spokes + sub_ring + disc) * fade, 0.0, 1.0);

	float hot = smoothstep(0.55, 0.98, main_ring) * 0.72;
	vec3 rgb = mix(v_col.rgb * 1.25, vec3(1.0), hot);
	float edge_clip = 1.0 - smoothstep(0.95, 1.0, dist);
	COLOR = vec4(rgb, intensity * edge_clip * v_col.a);
}
