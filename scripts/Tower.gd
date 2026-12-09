extends Node2D

## Fixed defensive weapon placed on a grid cell.
## Types: crossbow (single rapid), catapult (AoE splash), barricade (blocks & thorns), totem (heal & haste).

signal destroyed(cell: Vector2i)

var tower_id: String = "crossbow"
var cell: Vector2i = Vector2i.ZERO
var max_hp: float = 220.0
var hp: float = 220.0
var damage: float = 22.0
var attack_range: float = 240.0
var cooldown: float = 0.65
var aoe_radius: float = 0.0
var cd_timer: float = 0.0

var shield_timer: float = 0.0
var sprite: Sprite2D
var main_ref: Node = null

func setup(p_tower_id: String, p_cell: Vector2i, p_main: Node) -> void:
	tower_id = p_tower_id
	cell = p_cell
	main_ref = p_main
	var data: Dictionary = GameData.TOWERS[tower_id]
	max_hp = data["max_hp"]
	hp = max_hp
	damage = data["damage"]
	attack_range = data["range"]
	cooldown = data["cooldown"]
	aoe_radius = data["aoe"]

func _ready() -> void:
	var data: Dictionary = GameData.TOWERS[tower_id]
	sprite = Sprite2D.new()
	if ResourceLoader.exists(data["sprite_path"]):
		sprite.texture = load(data["sprite_path"])
	sprite.scale = Vector2(0.8, 0.8)
	add_child(sprite)

func _process(delta: float) -> void:
	if shield_timer > 0.0:
		shield_timer -= delta
	if main_ref == null or main_ref.current_phase != GameData.Phase.COMBAT:
		return

	var haste: float = main_ref.get_ally_haste_mult(position)
	cd_timer -= delta * haste
	if cd_timer > 0.0:
		return

	if tower_id == "crossbow":
		var target = main_ref.find_nearest_enemy(position, attack_range)
		if target != null:
			cd_timer = cooldown
			target.take_damage(damage)
			main_ref.spawn_fx(target.position, Color(1.0, 0.9, 0.45), 16.0)
	elif tower_id == "catapult":
		var target = main_ref.find_nearest_enemy(position, attack_range)
		if target != null:
			cd_timer = cooldown
			var hit_pos: Vector2 = target.position
			for enemy in main_ref.get_enemies_in_radius(hit_pos, aoe_radius):
				enemy.take_damage(damage)
			main_ref.spawn_fx(hit_pos, Color(0.95, 0.55, 0.25), aoe_radius, true)
	elif tower_id == "barricade":
		var nearby: Array = main_ref.get_enemies_in_radius(position, attack_range)
		if nearby.size() > 0:
			cd_timer = cooldown
			for enemy in nearby:
				enemy.take_damage(damage)
				enemy.apply_slow(1.2)
			main_ref.spawn_fx(position, Color(0.85, 0.65, 0.35), attack_range * 0.8)
	elif tower_id == "totem":
		cd_timer = cooldown
		main_ref.heal_allies_in_radius(position, attack_range, damage)
		main_ref.spawn_fx(position, Color(0.3, 1.0, 0.75), attack_range * 0.45, true)

func take_damage(amount: float, attacker: Node = null) -> void:
	var dmg: float = amount * (0.65 if shield_timer > 0.0 else 1.0)
	hp = maxf(0.0, hp - dmg)
	if tower_id == "barricade" and attacker != null and is_instance_valid(attacker) and attacker.has_method("take_damage"):
		attacker.take_damage(amount * 0.3)
	if hp <= 0.0:
		emit_signal("destroyed", cell)
		queue_free()
		return
	queue_redraw()

func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)
	queue_redraw()

func apply_shield(duration: float) -> void:
	shield_timer = maxf(shield_timer, duration)
	queue_redraw()

func _draw() -> void:
	if shield_timer > 0.0:
		draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 20, Color(0.35, 0.8, 1.0, 0.85), 2.5)
	var bar_w: float = 40.0
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(-bar_w * 0.5, -28.0, bar_w, 4.0), Color(0.1, 0.1, 0.1, 0.85))
	draw_rect(Rect2(-bar_w * 0.5, -28.0, bar_w * ratio, 4.0), Color(0.35, 0.78, 1.0))
