extends Node2D

## Enemy dinosaur (and Round Boss) AI in 2.5D isometric space.

signal died(enemy: Node2D)

var dino_id: String = "pachycephalosaurus"
var is_boss: bool = false
var max_hp: float = 120.0
var hp: float = 120.0
var attack_damage: float = 14.0
var attack_range: float = 52.0
var attack_cd: float = 1.1
var attack_timer: float = 0.0
var base_speed: float = 68.0

var poison_timer: float = 0.0
var poison_dps: float = 0.0
var slow_timer: float = 0.0
var stun_timer: float = 0.0

var sprite: Sprite2D
var anim_timer: float = 0.0
var attack_anim_timer: float = 0.0
var main_ref: Node = null

func setup(p_dino_id: String, p_is_boss: bool, p_hp_mult: float, p_boss_hp: float, p_main: Node) -> void:
	dino_id = p_dino_id
	is_boss = p_is_boss
	main_ref = p_main

	var data: Dictionary = GameData.DINOS[dino_id]
	if is_boss:
		max_hp = p_boss_hp
		attack_damage = data["attack"] * 1.45
		base_speed = data["speed"] * 0.72
	else:
		max_hp = data["max_hp"] * 0.48 * p_hp_mult
		attack_damage = data["attack"] * 0.58 * (0.85 + 0.1 * p_hp_mult)
		base_speed = data["speed"] * 0.78

	var diff: Dictionary = GameData.get_diff()
	max_hp *= float(diff["hp_mult"])
	attack_damage *= float(diff["dmg_mult"])
	hp = max_hp
	attack_range = 60.0 if data["is_ranged"] else 48.0
	attack_cd = data["attack_cd"] * 1.15

func _ready() -> void:
	var data: Dictionary = GameData.DINOS[dino_id]
	sprite = Sprite2D.new()
	var tex: Texture2D = GameData.get_tex(data["sheet_path"])
	if tex != null:
		sprite.texture = tex
		sprite.hframes = 6
		sprite.vframes = 2
		sprite.frame = 0
	var s: float = 1.14 if is_boss else 0.78
	sprite.scale = Vector2(s, s)
	sprite.position = Vector2(0, -38 if is_boss else -26)
	sprite.modulate = Color(1.0, 0.75, 0.75) if not is_boss else Color(1.0, 0.88, 0.52)
	add_child(sprite)

func _process(delta: float) -> void:
	if main_ref == null or main_ref.current_phase != GameData.Phase.COMBAT:
		return

	if poison_timer > 0.0:
		poison_timer -= delta
		take_damage(poison_dps * delta, true)
		if hp <= 0.0:
			return
	if slow_timer > 0.0:
		slow_timer -= delta
	if stun_timer > 0.0:
		stun_timer -= delta
		return

	attack_timer = maxf(0.0, attack_timer - delta)

	var aura_mult: float = main_ref.get_enemy_debuff_mult(position)
	var eff_speed: float = base_speed * (0.55 if slow_timer > 0.0 else 1.0) * aura_mult
	var eff_dmg: float = attack_damage * aura_mult

	var target_info: Dictionary = main_ref.find_enemy_target(position, is_boss)
	var target_node: Node = target_info.get("node", null)
	var target_pos: Vector2 = target_info.get("pos", GameData.cell_to_world(GameData.get_core_cell()))
	var is_core: bool = target_info.get("is_core", true)

	var dist: float = position.distance_to(target_pos)
	var stop_dist: float = attack_range + (18.0 if is_core else 6.0)

	if dist > stop_dist:
		var steer_pos: Vector2 = main_ref.get_flow_next_pos(position) if is_core else target_pos
		var dir: Vector2 = (steer_pos - position).normalized()
		position += dir * eff_speed * delta
		if sprite and absf(dir.x) > 0.05:
			sprite.flip_h = dir.x < 0.0
	else:
		if attack_timer <= 0.0:
			attack_timer = attack_cd
			attack_anim_timer = 0.42
			if is_core:
				main_ref.damage_core(eff_dmg)
			elif target_node != null and is_instance_valid(target_node) and target_node.has_method("take_damage"):
				target_node.take_damage(eff_dmg, self)
			main_ref.spawn_fx(target_pos, Color(1.0, 0.35, 0.25), 18.0)

	if sprite and sprite.hframes == 6:
		if attack_anim_timer > 0.0:
			attack_anim_timer = maxf(0.0, attack_anim_timer - delta)
			var p: float = 1.0 - (attack_anim_timer / 0.42)
			sprite.frame = 6 + clampi(int(p * 6.0), 0, 5)
		else:
			anim_timer += delta * 9.0
			sprite.frame = int(anim_timer) % 6

func apply_poison(dps: float, duration: float) -> void:
	poison_dps = maxf(poison_dps, dps)
	poison_timer = maxf(poison_timer, duration)

func apply_slow(duration: float) -> void:
	slow_timer = maxf(slow_timer, duration)

func apply_stun(duration: float) -> void:
	stun_timer = maxf(stun_timer, duration)

func apply_knockback(from_pos: Vector2, force: float) -> void:
	var dir: Vector2 = (position - from_pos).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	position += dir * force

func take_damage(amount: float, silent: bool = false) -> void:
	if hp <= 0.0:
		return
	hp -= amount
	if not silent:
		if main_ref and main_ref.has_method("play_sfx"):
			main_ref.play_sfx("hit", -5.0)
		if main_ref and main_ref.has_method("spawn_floating_text"):
			var is_big: bool = amount >= 45.0
			main_ref.spawn_floating_text(position, "-%d" % ceili(amount), Color(1.0, 0.85, 0.3) if is_big else Color(1.0, 1.0, 1.0), 30 if is_big else 24)
		if sprite:
			sprite.modulate = Color(1.8, 0.6, 0.6)
			var tw := create_tween()
			var base_col := Color(1.0, 0.75, 0.75) if not is_boss else Color(1.0, 0.88, 0.52)
			tw.tween_property(sprite, "modulate", base_col, 0.12)
	if hp <= 0.0:
		hp = 0.0
		if main_ref and main_ref.has_method("spawn_fx"):
			main_ref.spawn_fx(position, Color(1.0, 0.45, 0.2), 82.0 if is_boss else 48.0, true, "VFX_Explosion_Medium")
		if main_ref and main_ref.has_method("play_sfx"):
			main_ref.play_sfx("explosion", 1.0 if is_boss else -3.0)
		if is_boss and main_ref and main_ref.has_method("shake_camera"):
			main_ref.shake_camera(14.0)
		emit_signal("died", self)
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 54.0 if is_boss else 35.0, Color(0.03, 0.03, 0.03, 0.48))
	if is_boss:
		draw_arc(Vector2.ZERO, 52.0, 0.0, TAU, 28, Color(1.0, 0.8, 0.15, 0.95), 4.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if stun_timer > 0.0:
		draw_arc(Vector2(0, -82), 16.0, 0.0, TAU, 12, Color(1.0, 0.95, 0.3), 3.5)

	var bar_w: float = 88.0 if is_boss else 56.0
	var bar_y: float = -90.0 if is_boss else -64.0
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w, 8.0), Color(0.08, 0.08, 0.08, 0.85))
	var fill_col := Color(1.0, 0.65, 0.1) if is_boss else Color(0.95, 0.25, 0.25)
	draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w * ratio, 8.0), fill_col)
