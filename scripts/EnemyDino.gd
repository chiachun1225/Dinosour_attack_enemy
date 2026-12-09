extends Node2D

## Enemy dinosaur (and Round Boss) AI: advances from arena edges toward Homeland Core,
## engaging blocking barricades, ally dinos, or the starter dino along the way.

signal died(enemy: Node2D)

var dino_id: String = "dilophosaurus"
var is_boss: bool = false
var max_hp: float = 120.0
var hp: float = 120.0
var attack_damage: float = 14.0
var attack_range: float = 52.0
var attack_cd: float = 1.1
var attack_timer: float = 0.0
var base_speed: float = 68.0

# Status effects
var poison_timer: float = 0.0
var poison_dps: float = 0.0
var slow_timer: float = 0.0
var stun_timer: float = 0.0

var sprite: Sprite2D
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

	hp = max_hp
	attack_range = 62.0 if data["is_ranged"] else 48.0
	attack_cd = data["attack_cd"] * 1.15

func _ready() -> void:
	var data: Dictionary = GameData.DINOS[dino_id]
	sprite = Sprite2D.new()
	if ResourceLoader.exists(data["sprite_path"]):
		sprite.texture = load(data["sprite_path"])
	var s: float = 1.15 if is_boss else 0.72
	sprite.scale = Vector2(s, s)
	sprite.modulate = Color(1.0, 0.72, 0.72) if not is_boss else Color(1.0, 0.85, 0.45)
	add_child(sprite)

func _process(delta: float) -> void:
	if main_ref == null or main_ref.current_phase != GameData.Phase.COMBAT:
		return

	# Status ticks
	if poison_timer > 0.0:
		poison_timer -= delta
		take_damage(poison_dps * delta, true)
		if hp <= 0.0:
			return
	if slow_timer > 0.0:
		slow_timer -= delta
	if stun_timer > 0.0:
		stun_timer -= delta
		queue_redraw()
		return

	attack_timer = maxf(0.0, attack_timer - delta)

	# Tyrant aura check from nearby T-Rex ally
	var aura_mult: float = main_ref.get_enemy_debuff_mult(position)
	var eff_speed: float = base_speed * (0.55 if slow_timer > 0.0 else 1.0) * aura_mult
	var eff_dmg: float = attack_damage * aura_mult

	# Pick target: nearest ally/tower blocking within aggro radius, or starter dino if very close, else Homeland Core
	var target_info: Dictionary = main_ref.find_enemy_target(position, is_boss)
	var target_node: Node = target_info.get("node", null)
	var target_pos: Vector2 = target_info.get("pos", GameData.cell_to_world(GameData.CORE_CELL))
	var is_core: bool = target_info.get("is_core", true)

	var dist: float = position.distance_to(target_pos)
	var stop_dist: float = attack_range + (18.0 if is_core else 6.0)

	if dist > stop_dist:
		var dir: Vector2 = (target_pos - position).normalized()
		position += dir * eff_speed * delta
		if sprite and absf(dir.x) > 0.05:
			sprite.flip_h = dir.x < 0.0
	else:
		if attack_timer <= 0.0:
			attack_timer = attack_cd
			if is_core:
				main_ref.damage_core(eff_dmg)
			elif target_node != null and is_instance_valid(target_node) and target_node.has_method("take_damage"):
				target_node.take_damage(eff_dmg, self)
			main_ref.spawn_fx(target_pos, Color(1.0, 0.35, 0.25), 18.0)

	queue_redraw()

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
	if not silent and sprite:
		sprite.modulate = Color(1.6, 0.5, 0.5)
		var tw := create_tween()
		var base_col := Color(1.0, 0.72, 0.72) if not is_boss else Color(1.0, 0.85, 0.45)
		tw.tween_property(sprite, "modulate", base_col, 0.12)
	if hp <= 0.0:
		hp = 0.0
		emit_signal("died", self)
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	if is_boss:
		draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 28, Color(1.0, 0.8, 0.15, 0.9), 3.0)
	if stun_timer > 0.0:
		draw_arc(Vector2(0, -24), 10.0, 0.0, TAU, 12, Color(1.0, 0.95, 0.3), 2.0)

	var bar_w: float = 54.0 if is_boss else 32.0
	var bar_y: float = -38.0 if is_boss else -26.0
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w, 5.0), Color(0.08, 0.08, 0.08, 0.85))
	var fill_col := Color(1.0, 0.65, 0.1) if is_boss else Color(0.95, 0.25, 0.25)
	draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w * ratio, 5.0), fill_col)
