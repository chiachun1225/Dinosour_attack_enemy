extends Node2D

## Floating damage / heal / status number in 2K space.

var label: Label
var elapsed: float = 0.0
var duration: float = 0.85
var velocity: Vector2 = Vector2(0, -75)

func setup(text_str: String, col: Color, font_size: int = 26) -> void:
	label = Label.new()
	label.text = text_str
	label.modulate = col
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.95))
	label.add_theme_constant_override("outline_size", 5)
	label.position = Vector2(-40, -20)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(80, 32)
	add_child(label)
	velocity = Vector2(randf_range(-18.0, 18.0), -85.0)

func _process(delta: float) -> void:
	elapsed += delta
	position += velocity * delta
	velocity.y += 45.0 * delta
	if label:
		var a: float = clampf(1.0 - (elapsed / duration), 0.0, 1.0)
		label.modulate.a = a
	if elapsed >= duration:
		queue_free()
