extends Node2D

## Limited-time resource node spawned during combat.
## Disappears if its lifetime expires or when the combat round ends.

signal collected(res_type: String, amount: int)
signal expired

var res_type: String = "wood" # "wood" or "ore"
var amount: int = 18
var lifetime: float = 14.0
var max_lifetime: float = 14.0
var gather_progress: float = 0.0
const GATHER_TIME: float = 0.55
const PICKUP_RADIUS: float = 44.0

var sprite: Sprite2D
var starter_ref: Node2D = null

func setup(p_type: String, p_amount: int, p_lifetime: float, p_starter: Node2D) -> void:
	res_type = p_type
	amount = p_amount
	lifetime = p_lifetime
	max_lifetime = p_lifetime
	starter_ref = p_starter

func _ready() -> void:
	sprite = Sprite2D.new()
	var tex_path := "res://assets/sprites/res_wood.png" if res_type == "wood" else "res://assets/sprites/res_ore.png"
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
	sprite.scale = Vector2(0.75, 0.75)
	add_child(sprite)

func _process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		emit_signal("expired")
		queue_free()
		return

	if starter_ref != null and not starter_ref.is_resting:
		var dist: float = position.distance_to(starter_ref.position)
		var eff_radius: float = PICKUP_RADIUS * (1.45 if starter_ref.is_dashing() else 1.0)
		if dist <= eff_radius:
			var speed_mult: float = 2.5 if starter_ref.is_dashing() else 1.0
			gather_progress += delta * speed_mult
			if gather_progress >= GATHER_TIME:
				emit_signal("collected", res_type, amount)
				queue_free()
				return
		else:
			gather_progress = maxf(0.0, gather_progress - delta * 0.8)

	queue_redraw()

func _draw() -> void:
	if sprite == null or sprite.texture == null:
		var col := Color(0.65, 0.42, 0.18) if res_type == "wood" else Color(0.35, 0.72, 0.95)
		draw_circle(Vector2.ZERO, 15.0, col)

	# Remaining lifetime ring
	var life_ratio: float = clampf(lifetime / max_lifetime, 0.0, 1.0)
	var ring_col := Color(0.95, 0.82, 0.25, 0.9) if life_ratio > 0.3 else Color(1.0, 0.25, 0.25, 0.95)
	draw_arc(Vector2.ZERO, 24.0, -PI * 0.5, -PI * 0.5 + TAU * life_ratio, 24, ring_col, 2.5)

	# Gather progress bar
	if gather_progress > 0.0:
		var gp: float = clampf(gather_progress / GATHER_TIME, 0.0, 1.0)
		draw_rect(Rect2(-20.0, -30.0, 40.0, 5.0), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(-20.0, -30.0, 40.0 * gp, 5.0), Color(0.3, 1.0, 0.6))
