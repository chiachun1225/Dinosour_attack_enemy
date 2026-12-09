extends Node2D

## Lightweight expanding ring / flash effect for attacks, skills, and pickups.

var color: Color = Color.WHITE
var max_radius: float = 36.0
var duration: float = 0.28
var elapsed: float = 0.0
var filled: bool = false

func setup(p_color: Color, p_radius: float, p_duration: float = 0.28, p_filled: bool = false) -> void:
	color = p_color
	max_radius = p_radius
	duration = p_duration
	filled = p_filled

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var t: float = clampf(elapsed / duration, 0.0, 1.0)
	var r: float = lerpf(6.0, max_radius, t)
	var c := color
	c.a = (1.0 - t) * 0.85
	if filled:
		draw_circle(Vector2.ZERO, r, Color(c.r, c.g, c.b, c.a * 0.35))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, c, 2.5)
