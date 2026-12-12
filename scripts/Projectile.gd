extends Node2D

## Flying combat projectile (arrow/bolt, arcing boulder, venom orb, fireball, heal pulse).

var start_pos: Vector2 = Vector2.ZERO
var target_pos: Vector2 = Vector2.ZERO
var target_node: Node2D = null
var duration: float = 0.25
var elapsed: float = 0.0
var arc_height: float = 0.0
var color: Color = Color(1.0, 0.9, 0.4)
var radius: float = 8.0
var is_arrow: bool = false
var on_hit: Callable

func setup(p_start: Vector2, p_target: Node2D, p_fallback_pos: Vector2, p_speed: float, p_arc: float, p_color: Color, p_radius: float, p_is_arrow: bool, p_on_hit: Callable) -> void:
	start_pos = p_start
	position = p_start
	target_node = p_target
	target_pos = p_target.position if (p_target != null and is_instance_valid(p_target)) else p_fallback_pos
	var dist: float = maxf(20.0, start_pos.distance_to(target_pos))
	duration = clampf(dist / maxf(100.0, p_speed), 0.12, 0.75)
	arc_height = p_arc
	color = p_color
	radius = p_radius
	is_arrow = p_is_arrow
	on_hit = p_on_hit

func _process(delta: float) -> void:
	elapsed += delta
	if target_node != null and is_instance_valid(target_node) and target_node.hp > 0.0:
		target_pos = target_node.position

	var t: float = clampf(elapsed / duration, 0.0, 1.0)
	var base_pos: Vector2 = start_pos.lerp(target_pos, t)
	var arc_y: float = -4.0 * arc_height * t * (1.0 - t)
	var next_pos := Vector2(base_pos.x, base_pos.y + arc_y)
	if is_arrow:
		rotation = (next_pos - position).angle()
	position = next_pos
	queue_redraw()

	if t >= 1.0:
		if on_hit.is_valid():
			var valid_target: Node2D = target_node if (target_node != null and is_instance_valid(target_node)) else null
			on_hit.call(target_pos, valid_target)
		queue_free()

func _draw() -> void:
	if is_arrow:
		draw_line(Vector2(-24, 0), Vector2(16, 0), color, 6.0)
		draw_polygon(PackedVector2Array([Vector2(20, 0), Vector2(7, -7), Vector2(7, 7)]), PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE]))
	else:
		draw_circle(Vector2.ZERO, radius + 6.0, Color(color.r, color.g, color.b, 0.42))
		draw_circle(Vector2.ZERO, radius, color)
		draw_circle(Vector2(-radius * 0.25, -radius * 0.25), radius * 0.38, Color(1, 1, 1, 0.85))
