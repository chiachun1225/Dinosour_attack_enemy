extends Node2D

## Player-controlled starter dinosaur (Velociraptor): WASD movement, Spacebar Dash,
## automatic melee bite on nearby enemies, and resource gathering.

signal hp_changed(hp: float, max_hp: float)
signal rest_state_changed(is_resting: bool, remaining: float)
signal dash_cd_changed(remaining: float, max_cd: float)

var dino_id: String = "velociraptor"
var max_hp: float = 180.0
var hp: float = 180.0
var base_speed: float = 235.0
var attack_damage: float = 18.0
var attack_range: float = 62.0
var attack_cd: float = 0.65
var attack_timer: float = 0.0

var dash_cd: float = 3.5
var dash_timer: float = 0.0
var dash_active_timer: float = 0.0
var dash_dir: Vector2 = Vector2.RIGHT

var is_resting: bool = false
var rest_timer: float = 0.0
const REST_DURATION: float = 5.0

var sprite: Sprite2D
var arena_bounds: Rect2 = Rect2(
	GameData.ARENA_ORIGIN,
	Vector2(GameData.GRID_COLS * GameData.CELL_SIZE, GameData.GRID_ROWS * GameData.CELL_SIZE)
)
var main_ref: Node = null

func _ready() -> void:
	var data: Dictionary = GameData.DINOS[dino_id]
	max_hp = data["max_hp"]
	hp = max_hp
	base_speed = data["speed"]
	attack_damage = data["attack"]
	attack_range = data["attack_range"]
	attack_cd = data["attack_cd"]
	dash_cd = data["skill_cd"]

	sprite = Sprite2D.new()
	if ResourceLoader.exists(data["sprite_path"]):
		sprite.texture = load(data["sprite_path"])
	sprite.scale = Vector2(0.85, 0.85)
	add_child(sprite)
	emit_signal("hp_changed", hp, max_hp)

func reset_for_prep(home_pos: Vector2) -> void:
	position = home_pos + Vector2(0, 48)
	hp = max_hp
	is_resting = false
	rest_timer = 0.0
	dash_timer = 0.0
	dash_active_timer = 0.0
	modulate = Color.WHITE
	emit_signal("hp_changed", hp, max_hp)
	emit_signal("rest_state_changed", false, 0.0)
	emit_signal("dash_cd_changed", 0.0, dash_cd)
	queue_redraw()

func _process(delta: float) -> void:
	if main_ref == null or main_ref.current_phase != GameData.Phase.COMBAT:
		return

	if dash_timer > 0.0:
		dash_timer = maxf(0.0, dash_timer - delta)
		emit_signal("dash_cd_changed", dash_timer, dash_cd)

	if is_resting:
		rest_timer -= delta
		emit_signal("rest_state_changed", true, maxf(0.0, rest_timer))
		if rest_timer <= 0.0:
			is_resting = false
			hp = max_hp
			modulate = Color.WHITE
			emit_signal("hp_changed", hp, max_hp)
			emit_signal("rest_state_changed", false, 0.0)
		queue_redraw()
		return

	# Movement input
	var move_vec: Vector2 = Vector2.ZERO
	if Input.is_action_pressed("move_up"):
		move_vec.y -= 1.0
	if Input.is_action_pressed("move_down"):
		move_vec.y += 1.0
	if Input.is_action_pressed("move_left"):
		move_vec.x -= 1.0
	if Input.is_action_pressed("move_right"):
		move_vec.x += 1.0

	if move_vec.length_squared() > 0.0:
		move_vec = move_vec.normalized()
		if absf(move_vec.x) > 0.05 and sprite:
			sprite.flip_h = move_vec.x < 0.0

	if Input.is_action_just_pressed("dash") and dash_timer <= 0.0:
		dash_timer = dash_cd
		dash_active_timer = 0.35
		dash_dir = move_vec if move_vec.length_squared() > 0.0 else (Vector2.LEFT if (sprite and sprite.flip_h) else Vector2.RIGHT)
		emit_signal("dash_cd_changed", dash_timer, dash_cd)
		if main_ref.has_method("spawn_fx"):
			main_ref.spawn_fx(position, Color(0.3, 1.0, 0.8), 36.0)

	var current_speed: float = base_speed
	if dash_active_timer > 0.0:
		dash_active_timer -= delta
		position += dash_dir * (base_speed * 2.55) * delta
	else:
		position += move_vec * current_speed * delta

	position.x = clampf(position.x, arena_bounds.position.x + 20.0, arena_bounds.end.x - 20.0)
	position.y = clampf(position.y, arena_bounds.position.y + 20.0, arena_bounds.end.y - 20.0)

	# Auto melee bite nearby enemies
	attack_timer = maxf(0.0, attack_timer - delta)
	if attack_timer <= 0.0:
		var target = main_ref.find_nearest_enemy(position, attack_range)
		if target != null:
			attack_timer = attack_cd
			target.take_damage(attack_damage)
			if main_ref.has_method("spawn_fx"):
				main_ref.spawn_fx(target.position, Color(0.4, 1.0, 0.7), 20.0)

	queue_redraw()

func is_dashing() -> bool:
	return dash_active_timer > 0.0

func take_damage(amount: float, _attacker: Node = null) -> void:
	if is_resting or main_ref == null or main_ref.current_phase != GameData.Phase.COMBAT:
		return
	hp = maxf(0.0, hp - amount)
	emit_signal("hp_changed", hp, max_hp)
	if hp <= 0.0:
		is_resting = true
		rest_timer = REST_DURATION
		position = GameData.cell_to_world(GameData.CORE_CELL) + Vector2(0, 48)
		modulate = Color(0.6, 0.6, 0.6, 0.55)
		emit_signal("rest_state_changed", true, rest_timer)
	queue_redraw()

func heal(amount: float) -> void:
	if is_resting:
		return
	hp = minf(max_hp, hp + amount)
	emit_signal("hp_changed", hp, max_hp)
	queue_redraw()

func _draw() -> void:
	if sprite == null or sprite.texture == null:
		draw_circle(Vector2.ZERO, 18.0, Color(0.25, 0.85, 0.65))
	# Selection / Player indicator ring
	var ring_color := Color(0.2, 1.0, 0.75, 0.85) if not is_resting else Color(0.8, 0.3, 0.3, 0.7)
	draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 24, ring_color, 2.5)
	# HP bar
	var bar_w: float = 40.0
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(-bar_w * 0.5, -32.0, bar_w, 5.0), Color(0.1, 0.1, 0.1, 0.8))
	draw_rect(Rect2(-bar_w * 0.5, -32.0, bar_w * ratio, 5.0), Color(0.2, 0.95, 0.55))
