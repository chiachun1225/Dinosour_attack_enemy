extends Node2D

## Recruited Boss Dinosaur stationed on a 2.5D isometric grid cell during Prep phase.

var dino_id: String = "pachycephalosaurus"
var cell: Vector2i = Vector2i.ZERO
var max_hp: float = 260.0
var hp: float = 260.0
var attack_damage: float = 22.0
var attack_range: float = 140.0
var attack_cd: float = 1.0
var attack_timer: float = 0.0
var skill_cd: float = 6.0
var skill_timer: float = 1.5
var is_ko: bool = false
var shield_timer: float = 0.0

var sprite: Sprite2D
var anim_timer: float = 0.0
var attack_anim_timer: float = 0.0
var main_ref: Node = null

func setup(p_dino_id: String, p_cell: Vector2i, p_main: Node) -> void:
	dino_id = p_dino_id
	cell = p_cell
	main_ref = p_main
	var data: Dictionary = GameData.DINOS[dino_id]
	max_hp = data["max_hp"]
	hp = max_hp
	attack_damage = data["attack"]
	attack_range = data["attack_range"]
	attack_cd = data["attack_cd"]
	skill_cd = data["skill_cd"]
	skill_timer = skill_cd * 0.4

func _ready() -> void:
	var data: Dictionary = GameData.DINOS[dino_id]
	sprite = Sprite2D.new()
	var tex: Texture2D = GameData.get_tex(data["sheet_path"])
	if tex != null:
		sprite.texture = tex
		sprite.hframes = 6
		sprite.vframes = 2
		sprite.frame = 0
	sprite.scale = Vector2(0.90, 0.90)
	sprite.position = Vector2(0, -26)
	add_child(sprite)

func revive_for_prep() -> void:
	is_ko = false
	hp = max_hp
	shield_timer = 0.0
	skill_timer = skill_cd * 0.35
	modulate = Color.WHITE
	queue_redraw()

func _process(delta: float) -> void:
	if shield_timer > 0.0:
		shield_timer -= delta
	if main_ref == null or main_ref.current_phase != GameData.Phase.COMBAT or is_ko:
		return

	var haste: float = main_ref.get_ally_haste_mult(position)
	var dmg_mult: float = 1.0
	if dino_id == "spinosaurus" and hp < max_hp * 0.5:
		haste *= 1.35
		dmg_mult = 1.35

	attack_timer = maxf(0.0, attack_timer - delta * haste)
	skill_timer = maxf(0.0, skill_timer - delta * haste)

	if skill_timer <= 0.0:
		if _try_cast_skill(dmg_mult):
			skill_timer = skill_cd
			attack_anim_timer = 0.48

	if attack_timer <= 0.0:
		var target = main_ref.find_nearest_enemy(position, attack_range)
		if target != null:
			attack_timer = attack_cd
			attack_anim_timer = 0.42
			if sprite:
				sprite.flip_h = target.position.x < position.x
			var dealt: float = attack_damage * dmg_mult
			if dino_id == "spinosaurus" and target.hp < target.max_hp * 0.4:
				dealt *= 1.25
			var d_id: String = dino_id
			var d_col: Color = GameData.DINOS[dino_id]["color"]
			if GameData.DINOS[dino_id]["is_ranged"]:
				main_ref.spawn_projectile(position + Vector2(0, -24), target, target.position, 880.0, 25.0, d_col, 11.0, dino_id == "pteranodon", func(hit_pos: Vector2, hit_node: Node2D):
					if hit_node != null and is_instance_valid(hit_node) and hit_node.hp > 0.0:
						hit_node.take_damage(dealt)
						if d_id == "dilophosaurus":
							hit_node.apply_poison(9.0, 3.0)
					main_ref.spawn_fx(hit_pos, d_col, 32.0)
				)
			else:
				target.take_damage(dealt)
				if dino_id == "pachycephalosaurus":
					target.apply_knockback(position, 36.0)
				main_ref.spawn_fx(target.position, d_col, 34.0)

	if sprite and sprite.hframes == 6:
		if attack_anim_timer > 0.0:
			attack_anim_timer = maxf(0.0, attack_anim_timer - delta)
			var p: float = 1.0 - (attack_anim_timer / 0.48)
			sprite.frame = 6 + clampi(int(p * 6.0), 0, 5)
		else:
			anim_timer += delta * 5.0
			sprite.frame = int(anim_timer) % 6

func _try_cast_skill(dmg_mult: float) -> bool:
	var target = main_ref.find_nearest_enemy(position, maxf(attack_range, 160.0))
	match dino_id:
		"dilophosaurus":
			if target == null: return false
			for e in main_ref.get_enemies_in_radius(target.position, 85.0):
				e.take_damage(attack_damage * 1.45 * dmg_mult)
				e.apply_poison(12.0, 3.5)
				e.apply_slow(2.2)
			main_ref.spawn_fx(target.position, Color(0.75, 0.35, 0.92), 85.0, true)
			return true
		"pachycephalosaurus":
			if target == null: return false
			for e in main_ref.get_enemies_in_radius(target.position, 75.0):
				e.take_damage(attack_damage * 1.8 * dmg_mult)
				e.apply_stun(1.5)
				e.apply_knockback(position, 34.0)
			main_ref.spawn_fx(target.position, Color(1.0, 0.65, 0.2), 75.0, true, "VFX_Explosion_Medium")
			return true
		"brachiosaurus":
			main_ref.heal_allies_in_radius(position, 200.0, 36.0)
			main_ref.heal_core(15.0)
			main_ref.spawn_fx(position, Color(0.38, 0.85, 0.68), 150.0, true)
			return true
		"triceratops":
			main_ref.shield_allies_in_radius(position, 175.0, 4.0)
			main_ref.spawn_fx(position, Color(0.35, 0.75, 0.95), 140.0, true)
			return true
		"stegosaurus":
			var near: Array = main_ref.get_enemies_in_radius(position, 105.0)
			if near.is_empty(): return false
			for e in near:
				e.take_damage(attack_damage * 1.7 * dmg_mult)
			main_ref.spawn_fx(position, Color(0.3, 0.9, 0.4), 105.0, true)
			return true
		"pteranodon":
			if target == null: return false
			for e in main_ref.get_enemies_in_radius(target.position, 90.0):
				e.take_damage(attack_damage * 2.2 * dmg_mult)
			main_ref.spawn_fx(target.position, Color(0.8, 0.5, 0.95), 90.0, true)
			return true
		"ankylosaurus":
			var near: Array = main_ref.get_enemies_in_radius(position, 125.0)
			if near.is_empty(): return false
			for e in near:
				e.take_damage(attack_damage * 1.5 * dmg_mult)
				e.apply_stun(2.0)
			main_ref.spawn_fx(position, Color(0.85, 0.68, 0.35), 125.0, true)
			return true
		"parasaurolophus":
			main_ref.heal_allies_in_radius(position, 220.0, 45.0)
			main_ref.heal_core(18.0)
			main_ref.spawn_fx(position, Color(0.4, 1.0, 0.7), 160.0, true)
			return true
		"spinosaurus":
			if target == null: return false
			for e in main_ref.get_enemies_in_radius(target.position, 95.0):
				e.take_damage(attack_damage * 2.3 * dmg_mult)
			main_ref.spawn_fx(target.position, Color(0.2, 0.85, 0.95), 95.0, true)
			return true
		"tyrannosaurus":
			if target == null: return false
			for e in main_ref.get_enemies_in_radius(target.position, 130.0):
				e.take_damage(attack_damage * 2.6 * dmg_mult)
				e.apply_stun(1.2)
			main_ref.spawn_fx(target.position, Color(0.95, 0.25, 0.2), 130.0, true, "VFX_Explosion_Medium")
			return true
	return false

func take_damage(amount: float, attacker: Node = null) -> void:
	if is_ko:
		return
	var mult: float = 1.0
	if dino_id == "triceratops":
		mult *= 0.70
	elif dino_id == "ankylosaurus":
		mult *= 0.60
	if shield_timer > 0.0:
		mult *= 0.65

	hp = maxf(0.0, hp - amount * mult)
	if dino_id == "stegosaurus" and attacker != null and is_instance_valid(attacker) and attacker.has_method("take_damage"):
		attacker.take_damage(amount * 0.25)

	if hp <= 0.0:
		is_ko = true
		modulate = Color(0.5, 0.5, 0.5, 0.45)
	queue_redraw()

func heal(amount: float) -> void:
	if is_ko:
		return
	hp = minf(max_hp, hp + amount)
	queue_redraw()

func apply_shield(duration: float) -> void:
	if is_ko:
		return
	shield_timer = maxf(shield_timer, duration)
	queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 42.0, Color(0.03, 0.03, 0.03, 0.48))
	if shield_timer > 0.0:
		draw_arc(Vector2.ZERO, 42.0, 0.0, TAU, 20, Color(0.35, 0.85, 1.0, 0.85), 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var bar_w: float = 68.0
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(-bar_w * 0.5, -76.0, bar_w, 8.0), Color(0.1, 0.1, 0.1, 0.85))
	draw_rect(Rect2(-bar_w * 0.5, -76.0, bar_w * ratio, 8.0), Color(0.35, 0.95, 0.45))
