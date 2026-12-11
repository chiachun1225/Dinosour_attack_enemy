extends Node2D

## Fixed 2.5D defensive weapon placed on an isometric grid cell.

signal destroyed(cell: Vector2i)

var tower_id: String = "crossbow"
var cell: Vector2i = Vector2i.ZERO
var max_hp: float = 220.0
var hp: float = 220.0
var damage: float = 22.0
var attack_range: float = 230.0
var cooldown: float = 0.65
var aoe_radius: float = 0.0
var cd_timer: float = 0.0

var shield_timer: float = 0.0
var fire_anim_timer: float = 0.0
var idle_anim_timer: float = 0.0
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
	if ResourceLoader.exists(data["sheet_path"]):
		sprite.texture = load(data["sheet_path"])
		sprite.hframes = 6
		sprite.vframes = 1
		sprite.frame = 0
	sprite.scale = Vector2(0.90, 0.90)
	sprite.position = Vector2(0, -28)
	add_child(sprite)

func _process(delta: float) -> void:
	if shield_timer > 0.0:
		shield_timer -= delta
	if sprite and sprite.hframes == 6:
		if fire_anim_timer > 0.0:
			fire_anim_timer = maxf(0.0, fire_anim_timer - delta)
			var p: float = 1.0 - (fire_anim_timer / 0.48)
			sprite.frame = clampi(int(p * 6.0), 0, 5)
		elif tower_id == "totem":
			idle_anim_timer += delta * 4.0
			sprite.frame = int(idle_anim_timer) % 3
		else:
			sprite.frame = 0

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
			fire_anim_timer = 0.42
			if sprite:
				sprite.flip_h = target.position.x < position.x
			main_ref.play_sfx("shoot_sniper", -3.0)
			main_ref.spawn_fx(position + Vector2(0, -28), Color(1.0, 0.95, 0.55), 24.0, true)
			var dmg_val: float = damage
			main_ref.spawn_projectile(position + Vector2(0, -28), target, target.position, 1050.0, 0.0, Color(1.0, 0.92, 0.45), 9.0, true, func(hit_pos: Vector2, hit_node: Node2D):
				if hit_node != null and is_instance_valid(hit_node) and hit_node.hp > 0.0:
					hit_node.take_damage(dmg_val)
				main_ref.spawn_fx(hit_pos, Color(1.0, 0.9, 0.45), 26.0)
			)
	elif tower_id == "catapult":
		var target = main_ref.find_nearest_enemy(position, attack_range)
		if target != null:
			cd_timer = cooldown
			fire_anim_timer = 0.55
			if sprite:
				sprite.flip_h = target.position.x < position.x
			main_ref.play_sfx("shoot_cannon", 0.0)
			main_ref.spawn_fx(position + Vector2(0, -34), Color(1.0, 0.65, 0.25), 32.0, true)
			var dmg_val: float = damage
			var aoe_val: float = aoe_radius
			main_ref.spawn_projectile(position + Vector2(0, -34), target, target.position, 680.0, 130.0, Color(0.95, 0.58, 0.22), 18.0, true, func(hit_pos: Vector2, _hit_node: Node2D):
				for enemy in main_ref.get_enemies_in_radius(hit_pos, aoe_val):
					enemy.take_damage(dmg_val)
				main_ref.spawn_fx(hit_pos, Color(1.0, 0.52, 0.18), aoe_val, true)
				main_ref.play_sfx("explosion", 0.0)
				main_ref.shake_camera(10.0)
			)
	elif tower_id == "barricade":
		var nearby: Array = main_ref.get_enemies_in_radius(position, attack_range)
		if nearby.size() > 0:
			cd_timer = cooldown
			fire_anim_timer = 0.48
			for enemy in nearby:
				enemy.take_damage(damage)
				enemy.apply_slow(1.2)
			main_ref.spawn_fx(position, Color(0.92, 0.68, 0.32), attack_range * 0.9)
			main_ref.play_sfx("hit", -3.0)
	elif tower_id == "totem":
		cd_timer = cooldown
		fire_anim_timer = 0.52
		main_ref.heal_allies_in_radius(position, attack_range, damage)
		main_ref.spawn_fx(position, Color(0.3, 1.0, 0.75), attack_range * 0.5, true)
		main_ref.play_sfx("heal", -5.0)
		main_ref.spawn_floating_text(position, "+%d 治療" % int(damage), Color(0.35, 1.0, 0.65), 24)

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
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 44.0, Color(0.03, 0.03, 0.03, 0.48))
	if shield_timer > 0.0:
		draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 20, Color(0.35, 0.8, 1.0, 0.85), 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var bar_w: float = 68.0
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(-bar_w * 0.5, -76.0, bar_w, 8.0), Color(0.1, 0.1, 0.1, 0.85))
	draw_rect(Rect2(-bar_w * 0.5, -76.0, bar_w * ratio, 8.0), Color(0.35, 0.78, 1.0))
