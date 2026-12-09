extends Node2D

## Main 2.5D Isometric game controller:
## Isometric diamond grid, Y-sorted entities, Prep/Combat phases,
## Tower & Dino placement, Wave spawning, Boss recruitment, and Storybook HUD.

const StarterDinoScript = preload("res://scripts/StarterDino.gd")
const EnemyDinoScript = preload("res://scripts/EnemyDino.gd")
const TowerScript = preload("res://scripts/Tower.gd")
const AllyDinoScript = preload("res://scripts/AllyDino.gd")
const ResourceNodeScript = preload("res://scripts/ResourceNode.gd")
const EffectPulseScript = preload("res://scripts/EffectPulse.gd")

var current_phase: int = GameData.Phase.PREP
var current_round: int = 1
var wood: int = GameData.INITIAL_WOOD
var ore: int = GameData.INITIAL_ORE
var core_hp: float = GameData.CORE_MAX_HP

var placed_towers: Dictionary = {}
var placed_dinos: Dictionary = {}
var recruited_dinos: Array[String] = []

var selected_tool: String = ""
var hover_cell: Vector2i = Vector2i(-1, -1)

var enemies_remaining_to_spawn: Array[Dictionary] = []
var spawn_timer: float = 0.0
var spawn_interval: float = 1.4
var resource_spawn_queue: Array[String] = []
var resource_spawn_timer: float = 0.0
var active_enemies: Array[Node2D] = []
var active_resources: Array[Node2D] = []

var ground_layer: Node2D
var entities_layer: Node2D
var fx_layer: Node2D
var starter_dino: Node2D
var core_node: Node2D

var lbl_round: Label
var lbl_phase: Label
var lbl_resources: Label
var lbl_core_hp: Label
var lbl_starter_status: Label
var lbl_hint: Label
var btn_start_wave: Button
var build_list_vbox: VBoxContainer
var dino_list_vbox: VBoxContainer
var modal_panel: PanelContainer
var modal_title: Label
var modal_body: Label
var modal_btn: Button

func _ready() -> void:
	randomize()
	_build_hud()
	_build_scene_layers()
	_init_new_game()

func _build_scene_layers() -> void:
	ground_layer = Node2D.new()
	add_child(ground_layer)
	_populate_iso_ground()

	entities_layer = Node2D.new()
	entities_layer.y_sort_enabled = true
	add_child(entities_layer)

	core_node = Node2D.new()
	core_node.position = GameData.cell_to_world(GameData.CORE_CELL)
	var core_sprite := Sprite2D.new()
	if ResourceLoader.exists("res://assets/sprites_25d/homeland_core.png"):
		core_sprite.texture = load("res://assets/sprites_25d/homeland_core.png")
	core_sprite.scale = Vector2(0.65, 0.65)
	core_sprite.position = Vector2(0, -18)
	core_node.add_child(core_sprite)
	entities_layer.add_child(core_node)

	fx_layer = Node2D.new()
	add_child(fx_layer)

	starter_dino = StarterDinoScript.new()
	starter_dino.main_ref = self
	starter_dino.hp_changed.connect(_on_starter_hp_changed)
	starter_dino.rest_state_changed.connect(_on_starter_rest_changed)
	starter_dino.dash_cd_changed.connect(_on_starter_dash_changed)
	entities_layer.add_child(starter_dino)

func _populate_iso_ground() -> void:
	var tex_grass: Texture2D = load("res://assets/sprites_25d/tile_grass.png") if ResourceLoader.exists("res://assets/sprites_25d/tile_grass.png") else null
	var tex_dirt: Texture2D = load("res://assets/sprites_25d/tile_dirt.png") if ResourceLoader.exists("res://assets/sprites_25d/tile_dirt.png") else null
	var tex_stone: Texture2D = load("res://assets/sprites_25d/tile_stone.png") if ResourceLoader.exists("res://assets/sprites_25d/tile_stone.png") else null

	# Draw isometric tiles back-to-front by (x + y)
	for sum_xy in range(GameData.GRID_SIZE * 2 - 1):
		for x in range(GameData.GRID_SIZE):
			var y: int = sum_xy - x
			if y < 0 or y >= GameData.GRID_SIZE:
				continue
			var c := Vector2i(x, y)
			var spr := Sprite2D.new()
			if c == GameData.CORE_CELL:
				spr.texture = tex_stone
			elif GameData.is_buildable_cell(c):
				spr.texture = tex_dirt if (x == GameData.CORE_CELL.x or y == GameData.CORE_CELL.y) else tex_grass
			else:
				spr.texture = tex_grass
			spr.position = GameData.cell_to_world(c) + Vector2(0, 10)
			if spr.texture:
				var tw: float = float(spr.texture.get_width())
				var s: float = (GameData.ISO_TILE_W + 4.0) / maxf(1.0, tw)
				spr.scale = Vector2(s, s)
			ground_layer.add_child(spr)

	# Decorative outer jungle props outside the diamond
	var props := [
		{"tex": "res://assets/sprites_25d/prop_palm.png", "pos": Vector2(265, 165), "scale": 0.72},
		{"tex": "res://assets/sprites_25d/prop_pine.png", "pos": Vector2(1015, 170), "scale": 0.75},
		{"tex": "res://assets/sprites_25d/prop_fern.png", "pos": Vector2(265, 585), "scale": 0.68},
		{"tex": "res://assets/sprites_25d/prop_palm.png", "pos": Vector2(1015, 580), "scale": 0.72},
		{"tex": "res://assets/sprites_25d/prop_fern.png", "pos": Vector2(340, 120), "scale": 0.55},
		{"tex": "res://assets/sprites_25d/prop_fern.png", "pos": Vector2(945, 620), "scale": 0.58},
	]
	for p in props:
		if ResourceLoader.exists(p["tex"]):
			var ps := Sprite2D.new()
			ps.texture = load(p["tex"])
			ps.position = p["pos"]
			ps.scale = Vector2(p["scale"], p["scale"])
			ground_layer.add_child(ps)

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var top_bar := PanelContainer.new()
	top_bar.position = Vector2(0, 0)
	top_bar.size = Vector2(1280, 54)
	canvas.add_child(top_bar)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 24)
	top_bar.add_child(top_hbox)

	lbl_round = Label.new()
	lbl_round.add_theme_font_size_override("font_size", 20)
	top_hbox.add_child(lbl_round)

	lbl_phase = Label.new()
	lbl_phase.add_theme_font_size_override("font_size", 18)
	top_hbox.add_child(lbl_phase)

	lbl_resources = Label.new()
	lbl_resources.add_theme_font_size_override("font_size", 18)
	top_hbox.add_child(lbl_resources)

	lbl_core_hp = Label.new()
	lbl_core_hp.add_theme_font_size_override("font_size", 18)
	top_hbox.add_child(lbl_core_hp)

	lbl_starter_status = Label.new()
	lbl_starter_status.add_theme_font_size_override("font_size", 15)
	top_hbox.add_child(lbl_starter_status)

	var left_panel := PanelContainer.new()
	left_panel.position = Vector2(8, 62)
	left_panel.size = Vector2(204, 616)
	canvas.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vbox)

	var build_title := Label.new()
	build_title.text = "固定式武器建造"
	build_title.add_theme_font_size_override("font_size", 18)
	left_vbox.add_child(build_title)

	build_list_vbox = VBoxContainer.new()
	build_list_vbox.add_theme_constant_override("separation", 6)
	left_vbox.add_child(build_list_vbox)

	var btn_sell := Button.new()
	btn_sell.text = "拆除武器 (退還70%)"
	btn_sell.pressed.connect(func(): _select_tool("sell"))
	left_vbox.add_child(btn_sell)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vbox.add_child(spacer)

	btn_start_wave = Button.new()
	btn_start_wave.custom_minimum_size = Vector2(0, 52)
	btn_start_wave.add_theme_font_size_override("font_size", 18)
	btn_start_wave.pressed.connect(_start_combat_wave)
	left_vbox.add_child(btn_start_wave)

	var right_panel := PanelContainer.new()
	right_panel.position = Vector2(1068, 62)
	right_panel.size = Vector2(204, 616)
	canvas.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 6)
	right_panel.add_child(right_vbox)

	var dino_title := Label.new()
	dino_title.text = "恐龍軍團 (點擊佈陣)"
	dino_title.add_theme_font_size_override("font_size", 17)
	right_vbox.add_child(dino_title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_child(scroll)

	dino_list_vbox = VBoxContainer.new()
	dino_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dino_list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(dino_list_vbox)

	lbl_hint = Label.new()
	lbl_hint.position = Vector2(220, 682)
	lbl_hint.size = Vector2(840, 32)
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_hint.add_theme_font_size_override("font_size", 15)
	canvas.add_child(lbl_hint)

	modal_panel = PanelContainer.new()
	modal_panel.position = Vector2(360, 190)
	modal_panel.size = Vector2(560, 300)
	modal_panel.visible = false
	canvas.add_child(modal_panel)

	var m_vbox := VBoxContainer.new()
	m_vbox.add_theme_constant_override("separation", 14)
	modal_panel.add_child(m_vbox)

	modal_title = Label.new()
	modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_title.add_theme_font_size_override("font_size", 24)
	m_vbox.add_child(modal_title)

	modal_body = Label.new()
	modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_body.add_theme_font_size_override("font_size", 16)
	m_vbox.add_child(modal_body)

	modal_btn = Button.new()
	modal_btn.custom_minimum_size = Vector2(0, 44)
	modal_btn.add_theme_font_size_override("font_size", 18)
	modal_btn.pressed.connect(_on_modal_btn_pressed)
	m_vbox.add_child(modal_btn)

func _init_new_game() -> void:
	for t in placed_towers.values():
		if is_instance_valid(t): t.queue_free()
	placed_towers.clear()

	for d in placed_dinos.values():
		if is_instance_valid(d): d.queue_free()
	placed_dinos.clear()

	for e in active_enemies:
		if is_instance_valid(e): e.queue_free()
	active_enemies.clear()

	for r in active_resources:
		if is_instance_valid(r): r.queue_free()
	active_resources.clear()

	current_round = 1
	wood = GameData.INITIAL_WOOD
	ore = GameData.INITIAL_ORE
	core_hp = GameData.CORE_MAX_HP
	recruited_dinos.clear()
	selected_tool = "tower:crossbow"
	modal_panel.visible = false

	_enter_prep_phase()

func _enter_prep_phase() -> void:
	current_phase = GameData.Phase.PREP
	starter_dino.reset_for_prep(GameData.cell_to_world(GameData.CORE_CELL))
	for t in placed_towers.values():
		if is_instance_valid(t):
			t.heal(t.max_hp * 0.35)
	for d in placed_dinos.values():
		if is_instance_valid(d):
			d.revive_for_prep()
	_refresh_ui()
	queue_redraw()

func _refresh_ui() -> void:
	lbl_round.text = "第 %d / 10 回合" % current_round
	if current_phase == GameData.Phase.PREP:
		lbl_phase.text = "[備戰階段]"
		lbl_phase.modulate = Color(0.55, 0.95, 0.65)
		btn_start_wave.disabled = false
		btn_start_wave.text = "開始第 %d 波攻勢" % current_round
		lbl_hint.text = "左鍵：建造武器或放置恐龍 | 右鍵：拆除/收回 | 選好陣容後按左側開始戰鬥"
	elif current_phase == GameData.Phase.COMBAT:
		lbl_phase.text = "[戰鬥守衛中]"
		lbl_phase.modulate = Color(1.0, 0.55, 0.42)
		btn_start_wave.disabled = true
		btn_start_wave.text = "戰鬥進行中..."
		lbl_hint.text = "WASD 操控迅猛龍採集外圍限時素材！Space 衝刺加速！回合結束未採集素材會消失！"

	lbl_resources.text = "木材: %d  |  礦石: %d" % [wood, ore]
	lbl_core_hp.text = "家園核心 HP: %d/%d" % [ceili(core_hp), int(GameData.CORE_MAX_HP)]
	_rebuild_build_buttons()
	_rebuild_dino_buttons()

func _rebuild_build_buttons() -> void:
	for c in build_list_vbox.get_children():
		c.queue_free()
	for tid in ["crossbow", "catapult", "barricade", "totem"]:
		var td: Dictionary = GameData.TOWERS[tid]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%s\n木:%d 礦:%d - %s" % [td["name_zh"], td["wood"], td["ore"], td["desc_zh"]]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.disabled = (current_phase != GameData.Phase.PREP)
		if selected_tool == "tower:" + tid:
			btn.modulate = Color(0.75, 1.0, 0.78)
		btn.pressed.connect(func(): _select_tool("tower:" + tid))
		build_list_vbox.add_child(btn)

func _rebuild_dino_buttons() -> void:
	for c in dino_list_vbox.get_children():
		c.queue_free()

	var st: Dictionary = GameData.DINOS["velociraptor"]
	var st_lbl := Label.new()
	st_lbl.text = "★ %s (最初恐龍)\n戰鬥中 WASD 操控採集\n特性：%s" % [st["name_zh"], st["trait_zh"]]
	st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st_lbl.add_theme_font_size_override("font_size", 13)
	dino_list_vbox.add_child(st_lbl)

	for did in recruited_dinos:
		var dd: Dictionary = GameData.DINOS[did]
		var is_placed := _is_dino_placed(did)
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var status_str := "[已佈陣]" if is_placed else "[待命]"
		btn.text = "%s %s\n%s\n技:%s" % [dd["name_zh"], status_str, dd["trait_zh"].split("：")[0], dd["skill_zh"].split("：")[0]]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.disabled = (current_phase != GameData.Phase.PREP)
		if selected_tool == "dino:" + did:
			btn.modulate = Color(0.75, 0.92, 1.0)
		btn.pressed.connect(func(): _select_tool("dino:" + did))
		dino_list_vbox.add_child(btn)

func _is_dino_placed(dino_id: String) -> bool:
	for d in placed_dinos.values():
		if is_instance_valid(d) and d.dino_id == dino_id:
			return true
	return false

func _select_tool(tool_id: String) -> void:
	if current_phase != GameData.Phase.PREP:
		return
	selected_tool = tool_id
	_rebuild_build_buttons()
	_rebuild_dino_buttons()
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if current_phase != GameData.Phase.PREP or modal_panel.visible:
		return

	if event is InputEventMouseMotion:
		var cell := GameData.world_to_cell(event.position)
		if cell != hover_cell:
			hover_cell = cell
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		var cell := GameData.world_to_cell(event.position)
		if not GameData.is_buildable_cell(cell):
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_handle_cell_left_click(cell)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_handle_cell_right_click(cell)

func _handle_cell_left_click(cell: Vector2i) -> void:
	if selected_tool == "sell":
		_handle_cell_right_click(cell)
		return

	if selected_tool.begins_with("tower:"):
		if placed_towers.has(cell) or placed_dinos.has(cell):
			return
		var tid := selected_tool.substr(6)
		var td: Dictionary = GameData.TOWERS[tid]
		if wood < td["wood"] or ore < td["ore"]:
			lbl_hint.text = "素材不足！需要 木材:%d 礦石:%d" % [td["wood"], td["ore"]]
			return
		wood -= td["wood"]
		ore -= td["ore"]
		var tower := TowerScript.new()
		tower.setup(tid, cell, self)
		tower.position = GameData.cell_to_world(cell)
		tower.destroyed.connect(_on_tower_destroyed)
		entities_layer.add_child(tower)
		placed_towers[cell] = tower
		_refresh_ui()
		queue_redraw()
	elif selected_tool.begins_with("dino:"):
		if placed_towers.has(cell) or placed_dinos.has(cell):
			return
		var did := selected_tool.substr(5)
		for old_cell in placed_dinos.keys():
			if placed_dinos[old_cell].dino_id == did:
				placed_dinos[old_cell].queue_free()
				placed_dinos.erase(old_cell)
				break
		var ally := AllyDinoScript.new()
		ally.setup(did, cell, self)
		ally.position = GameData.cell_to_world(cell)
		entities_layer.add_child(ally)
		placed_dinos[cell] = ally
		_refresh_ui()
		queue_redraw()

func _handle_cell_right_click(cell: Vector2i) -> void:
	if placed_towers.has(cell):
		var t = placed_towers[cell]
		var td: Dictionary = GameData.TOWERS[t.tower_id]
		wood += int(td["wood"] * 0.7)
		ore += int(td["ore"] * 0.7)
		t.queue_free()
		placed_towers.erase(cell)
		_refresh_ui()
		queue_redraw()
	elif placed_dinos.has(cell):
		placed_dinos[cell].queue_free()
		placed_dinos.erase(cell)
		_refresh_ui()
		queue_redraw()

func _start_combat_wave() -> void:
	if current_phase != GameData.Phase.PREP:
		return
	current_phase = GameData.Phase.COMBAT
	selected_tool = ""
	hover_cell = Vector2i(-1, -1)

	var wave: Dictionary = GameData.WAVES[current_round - 1]
	enemies_remaining_to_spawn.clear()
	var minions: Array = wave["minions"]
	for i in range(wave["count"]):
		var m_id: String = minions[i % minions.size()]
		enemies_remaining_to_spawn.append({
			"id": m_id,
			"is_boss": false,
			"hp_mult": wave["hp_mult"],
			"boss_hp": wave["boss_hp"]
		})
	enemies_remaining_to_spawn.append({
		"id": wave["boss"],
		"is_boss": true,
		"hp_mult": wave["hp_mult"],
		"boss_hp": wave["boss_hp"]
	})
	spawn_interval = wave["interval"]
	spawn_timer = 0.6

	resource_spawn_queue.clear()
	for i in range(wave["wood_nodes"]):
		resource_spawn_queue.append("wood")
	for i in range(wave["ore_nodes"]):
		resource_spawn_queue.append("ore")
	resource_spawn_queue.shuffle()
	resource_spawn_timer = 1.2

	_refresh_ui()
	queue_redraw()

func _process(delta: float) -> void:
	if current_phase != GameData.Phase.COMBAT:
		return

	if not enemies_remaining_to_spawn.is_empty():
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_timer = spawn_interval
			var info: Dictionary = enemies_remaining_to_spawn.pop_front()
			_spawn_enemy(info)

	if not resource_spawn_queue.is_empty():
		resource_spawn_timer -= delta
		if resource_spawn_timer <= 0.0:
			resource_spawn_timer = 2.6
			var r_type: String = resource_spawn_queue.pop_front()
			_spawn_resource_node(r_type)

	if enemies_remaining_to_spawn.is_empty() and active_enemies.is_empty():
		_on_wave_cleared()

func _spawn_enemy(info: Dictionary) -> void:
	var enemy := EnemyDinoScript.new()
	enemy.setup(info["id"], info["is_boss"], info["hp_mult"], info["boss_hp"], self)
	enemy.position = _random_edge_position()
	enemy.died.connect(_on_enemy_died)
	entities_layer.add_child(enemy)
	active_enemies.append(enemy)

func _random_edge_position() -> Vector2:
	var max_idx: float = float(GameData.GRID_SIZE - 1)
	var side: int = randi() % 4
	var gx: float = 0.0
	var gy: float = 0.0
	match side:
		0:
			gx = randf_range(0.0, max_idx)
			gy = 0.0
		1:
			gx = randf_range(0.0, max_idx)
			gy = max_idx
		2:
			gx = 0.0
			gy = randf_range(0.0, max_idx)
		_:
			gx = max_idx
			gy = randf_range(0.0, max_idx)
	return GameData.iso_to_screen(Vector2(gx, gy))

func _spawn_resource_node(res_type: String) -> void:
	var candidates: Array[Vector2i] = []
	for x in range(GameData.GRID_SIZE):
		for y in range(GameData.GRID_SIZE):
			var c := Vector2i(x, y)
			if not GameData.is_buildable_cell(c) and c != GameData.CORE_CELL:
				candidates.append(c)
	if candidates.is_empty():
		return
	var chosen: Vector2i = candidates[randi() % candidates.size()]
	var node := ResourceNodeScript.new()
	var amount := 22 if res_type == "wood" else 16
	node.setup(res_type, amount, 15.0, starter_dino)
	node.position = GameData.cell_to_world(chosen)
	node.collected.connect(_on_resource_collected)
	node.expired.connect(func(): active_resources.erase(node))
	entities_layer.add_child(node)
	active_resources.append(node)

func _on_resource_collected(res_type: String, amount: int) -> void:
	if res_type == "wood":
		wood += amount
		spawn_fx(starter_dino.position, Color(0.85, 0.6, 0.25), 32.0)
	else:
		ore += amount
		spawn_fx(starter_dino.position, Color(0.35, 0.85, 1.0), 32.0)
	lbl_resources.text = "木材: %d  |  礦石: %d" % [wood, ore]

func _on_enemy_died(enemy: Node2D) -> void:
	active_enemies.erase(enemy)

func _on_tower_destroyed(cell: Vector2i) -> void:
	placed_towers.erase(cell)

func _on_wave_cleared() -> void:
	for r in active_resources:
		if is_instance_valid(r):
			r.queue_free()
	active_resources.clear()

	var wave: Dictionary = GameData.WAVES[current_round - 1]
	var boss_id: String = wave["boss"]
	if not recruited_dinos.has(boss_id):
		recruited_dinos.append(boss_id)
	var bd: Dictionary = GameData.DINOS[boss_id]

	if current_round >= 10:
		current_phase = GameData.Phase.VICTORY
		modal_title.text = "勝利！成功守衛恐龍家園！"
		modal_body.text = "你成功撐過了全部 10 回合攻勢，並收編了終極霸主【%s】！\n全 11 種恐龍已全數齊聚於你的麾下。" % bd["name_zh"]
		modal_btn.text = "再玩一局"
		modal_panel.visible = true
	else:
		current_phase = GameData.Phase.PREP
		modal_title.text = "第 %d 回合守衛成功！收編頭目：【%s】" % [current_round, bd["name_zh"]]
		modal_body.text = "%s\n\n被動特性：%s\n主動技能：%s\n\n下一回合備戰階段已準備就緒，可在右側恐龍軍團選擇並佈陣！" % [bd["role_zh"], bd["trait_zh"], bd["skill_zh"]]
		modal_btn.text = "進入第 %d 回合備戰" % (current_round + 1)
		modal_panel.visible = true
		current_round += 1
		_enter_prep_phase()

func _on_modal_btn_pressed() -> void:
	modal_panel.visible = false
	if current_phase == GameData.Phase.VICTORY or current_phase == GameData.Phase.DEFEAT:
		_init_new_game()

func damage_core(amount: float) -> void:
	if current_phase != GameData.Phase.COMBAT:
		return
	core_hp = maxf(0.0, core_hp - amount)
	lbl_core_hp.text = "家園核心 HP: %d/%d" % [ceili(core_hp), int(GameData.CORE_MAX_HP)]
	queue_redraw()
	if core_hp <= 0.0:
		current_phase = GameData.Phase.DEFEAT
		modal_title.text = "家園陷落..."
		modal_body.text = "家園核心在第 %d 回合被摧毀了。\n調整固定式武器配置與恐龍防線，再次挑戰吧！" % current_round
		modal_btn.text = "重新開始"
		modal_panel.visible = true

func heal_core(amount: float) -> void:
	core_hp = minf(GameData.CORE_MAX_HP, core_hp + amount)
	lbl_core_hp.text = "家園核心 HP: %d/%d" % [ceili(core_hp), int(GameData.CORE_MAX_HP)]
	queue_redraw()

func find_nearest_enemy(pos: Vector2, max_range: float) -> Node2D:
	var best: Node2D = null
	var best_dist: float = max_range
	for e in active_enemies:
		if not is_instance_valid(e) or e.hp <= 0.0:
			continue
		var d: float = pos.distance_to(e.position)
		if d <= best_dist:
			best_dist = d
			best = e
	return best

func get_enemies_in_radius(pos: Vector2, radius: float) -> Array:
	var out: Array = []
	for e in active_enemies:
		if is_instance_valid(e) and e.hp > 0.0 and pos.distance_to(e.position) <= radius:
			out.append(e)
	return out

func find_enemy_target(enemy_pos: Vector2, _is_boss: bool) -> Dictionary:
	var core_pos: Vector2 = GameData.cell_to_world(GameData.CORE_CELL)
	var best_node: Node = null
	var best_pos: Vector2 = core_pos
	var best_score: float = enemy_pos.distance_to(core_pos)
	var is_core: bool = true

	if starter_dino != null and not starter_dino.is_resting:
		var sd: float = enemy_pos.distance_to(starter_dino.position)
		if sd < 90.0 and sd < best_score:
			best_score = sd
			best_node = starter_dino
			best_pos = starter_dino.position
			is_core = false

	for ally in placed_dinos.values():
		if is_instance_valid(ally) and not ally.is_ko:
			var ad: float = enemy_pos.distance_to(ally.position)
			if ad < 125.0 and ad < best_score:
				best_score = ad
				best_node = ally
				best_pos = ally.position
				is_core = false

	for t in placed_towers.values():
		if is_instance_valid(t) and t.hp > 0.0:
			var td: float = enemy_pos.distance_to(t.position)
			var aggro: float = 110.0 if t.tower_id == "barricade" else 78.0
			if td < aggro and td < best_score:
				best_score = td
				best_node = t
				best_pos = t.position
				is_core = false

	return {"node": best_node, "pos": best_pos, "is_core": is_core}

func get_ally_haste_mult(pos: Vector2) -> float:
	var mult: float = 1.0
	for ally in placed_dinos.values():
		if is_instance_valid(ally) and not ally.is_ko and ally.dino_id == "parasaurolophus":
			if pos.distance_to(ally.position) <= 185.0:
				mult += 0.18
				break
	for t in placed_towers.values():
		if is_instance_valid(t) and t.tower_id == "totem":
			if pos.distance_to(t.position) <= t.attack_range:
				mult += 0.12
				break
	return mult

func get_enemy_debuff_mult(pos: Vector2) -> float:
	for ally in placed_dinos.values():
		if is_instance_valid(ally) and not ally.is_ko and ally.dino_id == "tyrannosaurus":
			if pos.distance_to(ally.position) <= 170.0:
				return 0.80
	return 1.0

func heal_allies_in_radius(pos: Vector2, radius: float, amount: float) -> void:
	if starter_dino and not starter_dino.is_resting and pos.distance_to(starter_dino.position) <= radius:
		starter_dino.heal(amount)
	for ally in placed_dinos.values():
		if is_instance_valid(ally) and not ally.is_ko and pos.distance_to(ally.position) <= radius:
			ally.heal(amount)
	for t in placed_towers.values():
		if is_instance_valid(t) and pos.distance_to(t.position) <= radius:
			t.heal(amount * 0.65)

func shield_allies_in_radius(pos: Vector2, radius: float, duration: float) -> void:
	for ally in placed_dinos.values():
		if is_instance_valid(ally) and not ally.is_ko and pos.distance_to(ally.position) <= radius:
			ally.apply_shield(duration)
	for t in placed_towers.values():
		if is_instance_valid(t) and pos.distance_to(t.position) <= radius:
			t.apply_shield(duration)

func spawn_fx(pos: Vector2, col: Color, radius: float, filled: bool = false) -> void:
	var fx := EffectPulseScript.new()
	fx.setup(col, radius, 0.28, filled)
	fx.position = pos
	fx_layer.add_child(fx)

func _on_starter_hp_changed(hp: float, max_hp: float) -> void:
	if lbl_starter_status and not starter_dino.is_resting:
		lbl_starter_status.text = "迅猛龍 HP:%d/%d" % [ceili(hp), int(max_hp)]

func _on_starter_rest_changed(is_resting: bool, remaining: float) -> void:
	if not lbl_starter_status:
		return
	if is_resting:
		lbl_starter_status.text = "迅猛龍休養中 (%.1fs)" % remaining
	else:
		lbl_starter_status.text = "迅猛龍 HP:%d/%d" % [ceili(starter_dino.hp), int(starter_dino.max_hp)]

func _on_starter_dash_changed(_remaining: float, _max_cd: float) -> void:
	pass

func _iso_diamond_points(center: Vector2) -> PackedVector2Array:
	var hw: float = GameData.ISO_TILE_W * 0.5
	var hh: float = GameData.ISO_TILE_H * 0.5
	return PackedVector2Array([
		center + Vector2(0, -hh),
		center + Vector2(hw, 0),
		center + Vector2(0, hh),
		center + Vector2(-hw, 0),
	])

func _draw() -> void:
	# Warm prehistoric jungle backdrop
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.15, 0.22, 0.16))

	# Draw buildable diamond outlines during PREP
	if current_phase == GameData.Phase.PREP:
		for x in range(GameData.GRID_SIZE):
			for y in range(GameData.GRID_SIZE):
				var c := Vector2i(x, y)
				if GameData.is_buildable_cell(c):
					var pts := _iso_diamond_points(GameData.cell_to_world(c))
					draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.95, 0.90, 0.65, 0.35), 1.5)

		if GameData.is_buildable_cell(hover_cell):
			var h_pts := _iso_diamond_points(GameData.cell_to_world(hover_cell))
			draw_colored_polygon(h_pts, Color(1.0, 0.92, 0.45, 0.32))
			draw_polyline(PackedVector2Array([h_pts[0], h_pts[1], h_pts[2], h_pts[3], h_pts[0]]), Color(1.0, 0.92, 0.45, 0.95), 2.5)

	# Core HP Bar
	var core_pos := GameData.cell_to_world(GameData.CORE_CELL)
	var ratio: float = clampf(core_hp / GameData.CORE_MAX_HP, 0.0, 1.0)
	draw_rect(Rect2(core_pos.x - 32.0, core_pos.y - 54.0, 64.0, 6.0), Color(0.08, 0.06, 0.05, 0.9))
	draw_rect(Rect2(core_pos.x - 32.0, core_pos.y - 54.0, 64.0 * ratio, 6.0), Color(0.32, 0.95, 0.48))
