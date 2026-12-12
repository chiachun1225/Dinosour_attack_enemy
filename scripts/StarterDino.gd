extends Node2D

## Player-controlled starter dinosaur (Velociraptor) in 2.5D isometric space:
## Up/Down/Left/Right movement (keyboard + mobile touch D-pad), auto melee bite, and gathering.

signal hp_changed(hp: float, max_hp: float)
signal rest_state_changed(is_resting: bool, remaining: float)

var dino_id: String = "velociraptor"
var max_hp: float = 190.0
var hp: float = 190.0
var base_speed: float = 230.0
var attack_damage: float = 18.0
var attack_range: float = 58.0
var attack_cd: float = 0.65
var attack_timer: float = 0.0

var has_move_target: bool = false
var move_target: Vector2 = Vector2.ZERO
var path_points: Array[Vector2] = []
var is_resting: bool = false
var rest_timer: float = 0.0
const REST_DURATION: float = 5.0

var sprite: Sprite2D
var anim_timer: float = 0.0
var idle_timer: float = 0.0
var attack_anim_timer: float = 0.0
var hit_anim_timer: float = 0.0
var last_dir: Vector2 = Vector2(0.7, 0.7)
var main_ref: Node = null

func _ready() -> void:
	var data: Dictionary = GameData.DINOS[dino_id]
	max_hp = data["max_hp"]
	hp = max_hp
	base_speed = data["speed"]
	attack_damage = data["attack"]
	attack_range = data["attack_range"]
	attack_cd = data["attack_cd"]

	sprite = Sprite2D.new()
	var tex: Texture2D = GameData.get_tex(data["sheet_path"])
	if tex != null:
		sprite.texture = tex
		sprite.hframes = 6
		sprite.vframes = 8
		sprite.frame = 0
	sprite.scale = Vector2(0.90, 0.90)
	sprite.position = Vector2(0, -26)
	add_child(sprite)
	emit_signal("hp_changed", hp, max_hp)

func set_move_target(world_pos: Vector2) -> void:
	var c := GameData.world_to_cell(world_pos)
	if GameData.is_walkable_cell(c):
		move_target = world_pos
	else:
		var best_c := GameData.get_core_cell()
		var best_d: float = 1e9
		for x in range(GameData.GRID_SIZE):
			for y in range(GameData.GRID_SIZE):
				var wc := Vector2i(x, y)
				if GameData.is_walkable_cell(wc):
					var d := world_pos.distance_squared_to(GameData.cell_to_world(wc))
					if d < best_d:
						best_d = d
						best_c = wc
		move_target = GameData.cell_to_world(best_c)
	if main_ref and main_ref.has_method("find_road_path"):
		path_points = main_ref.find_road_path(position, move_target)
	else:
		path_points = [move_target]
	has_move_target = true
	queue_redraw()

func reset_for_prep(home_pos: Vector2) -> void:
	position = home_pos
	hp = max_hp
	is_resting = false
	rest_timer = 0.0
	has_move_target = false
	path_points.clear()
	modulate = Color.WHITE
	if sprite:
		sprite.frame = 0
	emit_signal("hp_changed", hp, max_hp)
	emit_signal("rest_state_changed", false, 0.0)
	queue_redraw()

func _process(delta: float) -> void:
	if main_ref == null or main_ref.current_phase != GameData.Phase.COMBAT:
		return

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

	var move_vec: Vector2 = Vector2.ZERO
	if has_move_target:
		while not path_points.is_empty() and position.distance_to(path_points[0]) <= 14.0:
			path_points.remove_at(0)
		if path_points.is_empty():
			has_move_target = false
			queue_redraw()
		else:
			var diff: Vector2 = path_points[0] - position
			move_vec = diff.normalized()
			last_dir = move_vec
			queue_redraw()

	var cur_cell := GameData.world_to_cell(position)
	var currently_stuck: bool = not GameData.is_walkable_cell(cur_cell)
	var next_pos: Vector2 = position + move_vec * base_speed * delta
	var iso_try_xy: Vector2 = GameData.screen_to_iso(next_pos)
	var cell_xy := Vector2i(roundi(iso_try_xy.x), roundi(iso_try_xy.y))
	if currently_stuck or GameData.is_walkable_cell(cell_xy):
		position = next_pos
	else:
		var iso_try_x: Vector2 = GameData.screen_to_iso(Vector2(next_pos.x, position.y))
		var cell_x := Vector2i(roundi(iso_try_x.x), roundi(iso_try_x.y))
		if GameData.is_walkable_cell(cell_x):
			position.x = next_pos.x

		var iso_try_y: Vector2 = GameData.screen_to_iso(Vector2(position.x, next_pos.y))
		var cell_y := Vector2i(roundi(iso_try_y.x), roundi(iso_try_y.y))
		if GameData.is_walkable_cell(cell_y):
			position.y = next_pos.y

	attack_timer = maxf(0.0, attack_timer - delta)
	if attack_timer <= 0.0:
		var target = main_ref.find_nearest_enemy(position, attack_range)
		if target != null:
			attack_timer = attack_cd
			attack_anim_timer = 0.42
			last_dir = (target.position - position).normalized()
			target.take_damage(attack_damage)
			if main_ref.has_method("spawn_fx"):
				main_ref.spawn_fx(target.position, Color(0.4, 1.0, 0.7), 20.0)

	if sprite and sprite.hframes == 6:
		if hit_anim_timer > 0.0:
			hit_anim_timer = maxf(0.0, hit_anim_timer - delta)
			var p: float = 1.0 - (hit_anim_timer / 0.38)
			sprite.flip_h = last_dir.x < 0.0
			sprite.frame = 30 + clampi(int(p * 6.0), 0, 5)
		elif attack_anim_timer > 0.0:
			attack_anim_timer = maxf(0.0, attack_anim_timer - delta)
			var p: float = 1.0 - (attack_anim_timer / 0.42)
			sprite.flip_h = last_dir.x < 0.0
			sprite.frame = 24 + clampi(int(p * 6.0), 0, 5)
		elif move_vec.length_squared() > 0.0:
			anim_timer += delta * 11.0
			if absf(last_dir.x) < 0.32:
				sprite.flip_h = false
				var row_base: int = 36 if last_dir.y >= 0.0 else 42
				sprite.frame = row_base + 3 + (int(anim_timer) % 3)
			else:
				sprite.flip_h = last_dir.x < 0.0
				var row_base: int = 6 if last_dir.y >= -0.15 else 18
				sprite.frame = row_base + (int(anim_timer) % 6)
		else:
			idle_timer += delta * 6.0
			if absf(last_dir.x) < 0.32:
				sprite.flip_h = false
				var row_base: int = 36 if last_dir.y >= 0.0 else 42
				sprite.frame = row_base + (int(idle_timer) % 3)
			else:
				sprite.flip_h = last_dir.x < 0.0
				var row_base: int = 0 if last_dir.y >= -0.15 else 12
				sprite.frame = row_base + (int(idle_timer) % 6)

func is_dashing() -> bool:
	return false

func take_damage(amount: float, _attacker: Node = null) -> void:
	if is_resting or main_ref == null or main_ref.current_phase != GameData.Phase.COMBAT:
		return
	hp = maxf(0.0, hp - amount)
	hit_anim_timer = 0.38
	emit_signal("hp_changed", hp, max_hp)
	if hp <= 0.0:
		is_resting = true
		has_move_target = false
		rest_timer = REST_DURATION
		position = GameData.cell_to_world(GameData.get_core_cell()) + Vector2(0, 26)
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
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 42.0, Color(0.03, 0.03, 0.03, 0.48))
	var ring_color := Color(0.25, 0.98, 0.72, 0.9) if not is_resting else Color(0.9, 0.3, 0.3, 0.75)
	draw_arc(Vector2.ZERO, 40.0, 0.0, TAU, 24, ring_color, 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if has_move_target and not is_resting:
		var local_tgt := to_local(move_target)
		draw_line(Vector2.ZERO, local_tgt, Color(0.35, 0.98, 0.72, 0.35), 2.5)
		draw_arc(local_tgt, 18.0, 0.0, TAU, 20, Color(0.35, 0.98, 0.72, 0.9), 3.0)
		draw_circle(local_tgt, 5.0, Color(0.65, 1.0, 0.82, 0.95))

	var bar_w: float = 68.0
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(-bar_w * 0.5, -76.0, bar_w, 8.0), Color(0.1, 0.1, 0.1, 0.8))
	draw_rect(Rect2(-bar_w * 0.5, -76.0, bar_w * ratio, 8.0), Color(0.25, 0.95, 0.55))
