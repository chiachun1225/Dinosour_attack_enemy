extends Node2D

## High-visibility 2.5D resource node with glowing beacon, bobbing animation,
## and crisp nameplate so it stands out clearly against illustrated maps.

signal collected(res_type: String, amount: int)
signal expired

var res_type: String = "wood"
var amount: int = 18
var lifetime: float = 15.0
var max_lifetime: float = 15.0
var gather_progress: float = 0.0
var pulse_time: float = 0.0
const GATHER_TIME: float = 0.45
const PICKUP_RADIUS: float = 84.0

var sprite: Sprite2D
var lbl_tag: Label
var starter_ref: Node2D = null

func setup(p_type: String, p_amount: int, p_lifetime: float, p_starter: Node2D) -> void:
	res_type = p_type
	amount = p_amount
	lifetime = p_lifetime
	max_lifetime = p_lifetime
	starter_ref = p_starter

func _ready() -> void:
	sprite = Sprite2D.new()
	var tex_path := "res://assets/sprites_25d/res_wood.png" if res_type == "wood" else "res://assets/sprites_25d/res_ore.png"
	var tex: Texture2D = GameData.get_tex(tex_path)
	if tex != null:
		sprite.texture = tex
	sprite.scale = Vector2(1.08, 1.08)
	sprite.position = Vector2(0, -20)
	add_child(sprite)

	lbl_tag = Label.new()
	lbl_tag.text = ("木材 +%d" % amount) if res_type == "wood" else ("礦石 +%d" % amount)
	lbl_tag.add_theme_font_size_override("font_size", 22)
	lbl_tag.modulate = Color(1.0, 0.88, 0.45) if res_type == "wood" else Color(0.45, 0.92, 1.0)
	lbl_tag.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.98))
	lbl_tag.add_theme_constant_override("outline_size", 6)
	lbl_tag.position = Vector2(-56, -88)
	lbl_tag.custom_minimum_size = Vector2(112, 28)
	lbl_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(lbl_tag)

func _process(delta: float) -> void:
	pulse_time += delta
	lifetime -= delta
	if lifetime <= 0.0:
		emit_signal("expired")
		queue_free()
		return

	if sprite:
		sprite.position.y = -22.0 + sin(pulse_time * 4.2) * 7.0

	if starter_ref != null and not starter_ref.is_resting:
		var dist: float = position.distance_to(starter_ref.position)
		if dist <= PICKUP_RADIUS:
			gather_progress += delta
			if gather_progress >= GATHER_TIME:
				emit_signal("collected", res_type, amount)
				queue_free()
				return
		else:
			gather_progress = maxf(0.0, gather_progress - delta * 0.8)

	queue_redraw()

func _draw() -> void:
	var base_col := Color(1.0, 0.78, 0.25) if res_type == "wood" else Color(0.32, 0.88, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(pulse_time * 5.5)

	# Vertical light beacon pillar so node is immediately spotted anywhere on map
	draw_rect(Rect2(-18.0, -140.0, 36.0, 140.0), Color(base_col.r, base_col.g, base_col.b, 0.14 + pulse * 0.10))
	draw_rect(Rect2(-6.0, -155.0, 12.0, 155.0), Color(1.0, 1.0, 1.0, 0.18 + pulse * 0.12))

	# Pulsing glowing ground halo
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 44.0 + pulse * 8.0, Color(base_col.r, base_col.g, base_col.b, 0.25 + pulse * 0.15))
	var life_ratio: float = clampf(lifetime / max_lifetime, 0.0, 1.0)
	var ring_col := base_col if life_ratio > 0.3 else Color(1.0, 0.25, 0.25)
	draw_arc(Vector2.ZERO, 48.0, -PI * 0.5, -PI * 0.5 + TAU * life_ratio, 28, ring_col, 5.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if gather_progress > 0.0:
		var gp: float = clampf(gather_progress / GATHER_TIME, 0.0, 1.0)
		draw_rect(Rect2(-36.0, -56.0, 72.0, 10.0), Color(0, 0, 0, 0.85))
		draw_rect(Rect2(-36.0, -56.0, 72.0 * gp, 10.0), Color(0.3, 1.0, 0.6))
