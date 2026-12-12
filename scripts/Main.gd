extends Node2D

## Main 2.5D Isometric game controller:
## Post-human Hsinchu prehistoric ruins aesthetic, Y-sorted entities,
## icon-rich HUD cards, Core/Starter HP bars, and Boss Recruitment modal.

const StarterDinoScript = preload("res://scripts/StarterDino.gd")
const EnemyDinoScript = preload("res://scripts/EnemyDino.gd")
const TowerScript = preload("res://scripts/Tower.gd")
const AllyDinoScript = preload("res://scripts/AllyDino.gd")
const ResourceNodeScript = preload("res://scripts/ResourceNode.gd")
const EffectPulseScript = preload("res://scripts/EffectPulse.gd")
const VFXPoolScript = preload("res://scripts/vfx/VFX_Pool.gd")
const ProjectileScript = preload("res://scripts/Projectile.gd")
const FloatingTextScript = preload("res://scripts/FloatingText.gd")
const SfxScript = preload("res://scripts/Sfx.gd")

var current_phase: int = GameData.Phase.PREP
var current_round: int = 1
var wood: int = GameData.INITIAL_WOOD
var ore: int = GameData.INITIAL_ORE
var core_hp: float = GameData.CORE_MAX_HP

var placed_towers: Dictionary = {}
var placed_dinos: Dictionary = {}
var recruited_dinos: Array[String] = []
var blocked_cells: Dictionary = {}
var obstacle_nodes: Array[Node2D] = []
var flow_dist: Dictionary = {}
var cam: Camera2D
var cam_dragging: bool = false
var user_zoom_set: bool = false
var touch_points: Dictionary = {}
var last_pinch_dist: float = 0.0
var was_pinching: bool = false
var press_screen_pos: Vector2 = Vector2.ZERO
var press_dragged: bool = false
var left_mouse_down: bool = false
var touch_had_multi: bool = false

var selected_tool: String = ""
var hover_cell: Vector2i = Vector2i(-1, -1)

var enemies_remaining_to_spawn: Array[Dictionary] = []
var spawn_timer: float = 0.0
var spawn_interval: float = 1.4
var resource_spawn_queue: Array[String] = []
var resource_spawn_timer: float = 0.0
var active_enemies: Array[Node2D] = []
var active_resources: Array[Node2D] = []

var map_sprite: Sprite2D
var prep_overlay: Node2D
var entities_layer: Node2D
var fx_layer: Node2D
var vfx_pool: Node2D
var starter_dino: Node2D
var core_node: Node2D
var core_sprite: Sprite2D

var lbl_world: Label
var lbl_round: Label
var lbl_phase: Label
var lbl_wood: Label
var lbl_ore: Label
var pb_core_hp: ProgressBar
var lbl_core_hp: Label
var pb_starter_hp: ProgressBar
var lbl_starter_status: Label
var lbl_hint: Label
var btn_start_wave: Button
var build_list_vbox: VBoxContainer
var dino_list_vbox: VBoxContainer
var ui_root: Control
var top_bar: PanelContainer
var left_panel: PanelContainer
var right_panel: PanelContainer
var hint_panel: PanelContainer
var modal_panel: PanelContainer
var modal_unlock_time: int = 0
var modal_portrait: TextureRect
var modal_title: Label
var modal_body: Label
var modal_btn: Button
var confirm_panel: PanelContainer
var confirm_body: Label
var zoom_box: VBoxContainer
var btn_speed: Button
var btn_sell: Button
var game_speed: float = 1.0
var sfx: SfxPlayer
var overworld_overlay: Control
var overworld_map_rect: TextureRect
var overworld_btns: Array[Button] = []
var overworld_info_lbl: Label
var overworld_play_btn: Button
var overworld_norm_btn: Button
var overworld_hard_btn: Button
var overworld_selected_idx: int = 0
var overworld_sel_card: PanelContainer
var overworld_sel_title: Label
var overworld_sel_norm: Label
var overworld_sel_hard: Label
var intro_overlay: ColorRect
var intro_page: int = 0
var intro_page_lbl: Label
var intro_title_lbl: Label
var intro_body_lbl: RichTextLabel
var intro_prev_btn: Button
var intro_next_btn: Button
var wave_end_pending: bool = false
var warmup_queue: Array[String] = []
var warmup_sprite: Sprite2D = null
var rotate_overlay: ColorRect

func _ready() -> void:
	randomize()
	cam = Camera2D.new()
	cam.position = Vector2(1280, 720)
	cam.zoom = Vector2(1.0, 1.0)
	add_child(cam)
	sfx = SfxScript.new()
	add_child(sfx)
	_build_hud()
	_build_scene_layers()
	_init_new_game()
	_init_texture_warmup()
	get_viewport().size_changed.connect(_apply_responsive_layout)

func _init_texture_warmup() -> void:
	warmup_queue.clear()
	for d in GameData.DINOS.values():
		warmup_queue.append(str(d.get("sheet_path", "")))
		warmup_queue.append(str(d.get("sprite_path", "")))
	for t in GameData.TOWERS.values():
		warmup_queue.append(str(t.get("sheet_path", "")))
		warmup_queue.append(str(t.get("sprite_path", "")))
	for st in GameData.STAGES:
		if bool(st.get("implemented", false)):
			warmup_queue.append(str(st.get("map_path", "")))
	warmup_queue.append("res://assets/sprites_25d/res_wood.png")
	warmup_queue.append("res://assets/sprites_25d/res_ore.png")
	warmup_sprite = Sprite2D.new()
	warmup_sprite.scale = Vector2(0.02, 0.02)
	warmup_sprite.modulate = Color(1.0, 1.0, 1.0, 0.01)
	warmup_sprite.position = Vector2(20, 20)
	add_child(warmup_sprite)
	_apply_responsive_layout()
	_refresh_overworld()

func _build_scene_layers() -> void:
	map_sprite = Sprite2D.new()
	map_sprite.position = Vector2(1280, 720)
	add_child(map_sprite)

	prep_overlay = Node2D.new()
	prep_overlay.draw.connect(_draw_prep_overlay)
	add_child(prep_overlay)

	entities_layer = Node2D.new()
	entities_layer.y_sort_enabled = true
	add_child(entities_layer)

	_populate_iso_ground()

	core_node = Node2D.new()
	core_node.position = GameData.cell_to_world(GameData.get_core_cell())
	core_sprite = Sprite2D.new()
	if ResourceLoader.exists("res://assets/sprites_25d/homeland_core.png"):
		core_sprite.texture = load("res://assets/sprites_25d/homeland_core.png")
	core_sprite.scale = Vector2(0.85, 0.85)
	core_sprite.position = Vector2(0, -64)
	core_sprite.visible = false
	core_node.add_child(core_sprite)
	entities_layer.add_child(core_node)

	fx_layer = Node2D.new()
	add_child(fx_layer)
	vfx_pool = VFXPoolScript.new()
	fx_layer.add_child(vfx_pool)
	_spawn_hsinchu_wind_particles()

	starter_dino = StarterDinoScript.new()
	starter_dino.main_ref = self
	starter_dino.hp_changed.connect(_on_starter_hp_changed)
	starter_dino.rest_state_changed.connect(_on_starter_rest_changed)
	entities_layer.add_child(starter_dino)

func _spawn_hsinchu_wind_particles() -> void:
	var wind := CPUParticles2D.new()
	wind.position = Vector2(260, 720)
	wind.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	wind.emission_rect_extents = Vector2(80, 680)
	wind.direction = Vector2(1.0, 0.18)
	wind.spread = 10.0
	wind.gravity = Vector2(0, 6)
	wind.initial_velocity_min = 120.0
	wind.initial_velocity_max = 220.0
	wind.scale_amount_min = 3.0
	wind.scale_amount_max = 6.0
	wind.color = Color(0.75, 0.92, 0.62, 0.35)
	wind.lifetime = 9.0
	wind.amount = 32
	fx_layer.add_child(wind)

func _populate_iso_ground() -> void:
	var st: Dictionary = GameData.get_stage()
	var map_path: String = st.get("map_path", "res://assets/maps/stage01_chenghuang.jpg")
	if not ResourceLoader.exists(map_path):
		map_path = "res://assets/maps/stage01_chenghuang.jpg"
	if map_sprite and ResourceLoader.exists(map_path):
		map_sprite.texture = load(map_path)
		if map_sprite.texture:
			var tw: float = float(map_sprite.texture.get_width())
			var th: float = float(map_sprite.texture.get_height())
			var s: float = maxf(3400.0 / maxf(1.0, tw), 1920.0 / maxf(1.0, th))
			map_sprite.scale = Vector2(s, s)
	_generate_chokepoints_and_flow(st.get("name_zh", ""))
	_clamp_camera()

func _generate_chokepoints_and_flow(_biome: String) -> void:
	for ob in obstacle_nodes:
		if is_instance_valid(ob):
			ob.queue_free()
	obstacle_nodes.clear()
	blocked_cells.clear()

	# Road-only BFS flow field toward all homeland core cells (sidewalks/buildings are sealed)
	var core_cells: Array[Vector2i] = GameData.get_core_cells()
	flow_dist.clear()
	var queue: Array[Vector2i] = []
	for cc in core_cells:
		flow_dist[cc] = 0
		queue.append(cc)
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		var d: int = flow_dist[cur]
		for dir in dirs:
			var nxt: Vector2i = cur + dir
			if GameData.is_walkable_cell(nxt) and not blocked_cells.has(nxt) and not flow_dist.has(nxt):
				flow_dist[nxt] = d + 1
				queue.append(nxt)

func is_cell_blocked(cell: Vector2i) -> bool:
	return blocked_cells.has(cell) or not GameData.is_walkable_cell(cell)

func get_flow_next_pos(world_pos: Vector2) -> Vector2:
	var cell: Vector2i = GameData.world_to_cell(world_pos)
	if not GameData.is_valid_cell(cell):
		return GameData.get_nearest_core_world(world_pos)
	var best_cell: Vector2i = cell
	var best_d: int = flow_dist.get(cell, 9999)
	for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		var nxt: Vector2i = cell + dir
		if flow_dist.has(nxt):
			var nd: int = flow_dist[nxt]
			if nd < best_d:
				best_d = nd
				best_cell = nxt
	return GameData.cell_to_world(best_cell)

func find_road_path(from_world: Vector2, to_world: Vector2) -> Array[Vector2]:
	var start_c := GameData.world_to_cell(from_world)
	var end_c := GameData.world_to_cell(to_world)
	if not GameData.is_walkable_cell(start_c):
		var best_d: float = 1e9
		for x in range(GameData.GRID_SIZE):
			for y in range(GameData.GRID_SIZE):
				var wc := Vector2i(x, y)
				if GameData.is_walkable_cell(wc):
					var d := from_world.distance_squared_to(GameData.cell_to_world(wc))
					if d < best_d:
						best_d = d
						start_c = wc
	if not GameData.is_walkable_cell(end_c):
		return [to_world]
	if start_c == end_c:
		return [to_world]
	var prev: Dictionary = {}
	var q: Array[Vector2i] = [start_c]
	prev[start_c] = start_c
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var head: int = 0
	var found: bool = false
	while head < q.size():
		var cur: Vector2i = q[head]
		head += 1
		if cur == end_c:
			found = true
			break
		for dir in dirs:
			var nxt: Vector2i = cur + dir
			if GameData.is_walkable_cell(nxt) and not prev.has(nxt):
				prev[nxt] = cur
				q.append(nxt)
	if not found:
		return [to_world]
	var rev: Array[Vector2] = []
	var c: Vector2i = end_c
	while c != start_c:
		rev.append(to_world if c == end_c else GameData.cell_to_world(c))
		c = prev[c]
	rev.reverse()
	return rev

func _pick_biome_tile(c: Vector2i, biome: String, grass: Texture2D, dirt: Texture2D, stone: Texture2D, asphalt: Texture2D, asphalt_moss: Texture2D, railway: Texture2D, sidewalk: Texture2D, water: Texture2D, sand: Texture2D, rubble: Texture2D) -> Texture2D:
	var h: int = absi(c.x * 31 + c.y * 17) % 10
	match biome:
		"station", "railway":
			if c.y == 3 or (biome == "railway" and c.y == 9):
				return railway
			if (c.x >= 5 and c.x <= 7) or (c.y >= 8 and c.y <= 10):
				return asphalt if h < 7 else asphalt_moss
			if GameData.is_buildable_cell(c):
				return sidewalk if h < 6 else (rubble if h < 9 else asphalt_moss)
			# 85% urban ruins (asphalt, rubble, sidewalk), 15% overgrown grass
			if h < 4: return asphalt
			if h < 6: return asphalt_moss
			if h < 8: return rubble
			if h < 9: return sidewalk
			return grass
		"eastgate", "temple":
			if c == GameData.CORE_CELL or GameData.is_buildable_cell(c):
				return stone if h < 6 else sidewalk
			if c.x == 6 or c.y == 6 or h < 5:
				return asphalt_moss if h < 3 else asphalt
			return rubble if h < 8 else grass
		"sciencepark":
			if c.x >= 5 and c.x <= 7:
				return asphalt if h < 7 else asphalt_moss
			if GameData.is_buildable_cell(c):
				return sidewalk if h < 6 else rubble
			return asphalt_moss if h < 5 else (rubble if h < 8 else grass)
		"lake":
			if c.x <= 1 or c.y >= 11:
				return water
			if c.x == 2 or c.y == 10:
				return sand
			return sidewalk if GameData.is_buildable_cell(c) else (rubble if h < 5 else grass)
		"harbor":
			if c.y <= 1 or c.x >= 11:
				return water
			if GameData.is_buildable_cell(c):
				return stone if h < 5 else sand
			return asphalt if h < 4 else sand
		_:
			if c == GameData.CORE_CELL:
				return stone
			if GameData.is_buildable_cell(c):
				return sidewalk if h < 6 else rubble
			return asphalt_moss if h < 4 else (rubble if h < 8 else grass)

func _pick_biome_prop(biome: String, seed_val: int) -> String:
	match biome:
		"station", "railway":
			if seed_val < 5: return "res://assets/sprites_25d/prop_rock.png"
			if seed_val < 9: return "res://assets/sprites_25d/prop_fossil.png"
			if seed_val < 13: return "res://assets/sprites_25d/prop_log.png"
			return "res://assets/sprites_25d/prop_fern.png"
		"sciencepark":
			if seed_val < 5: return "res://assets/sprites_25d/prop_tarpit.png"
			if seed_val < 10: return "res://assets/sprites_25d/prop_fossil.png"
			return "res://assets/sprites_25d/prop_rock.png"
		"lake", "harbor":
			if seed_val < 5: return "res://assets/sprites_25d/prop_palm.png"
			if seed_val < 10: return "res://assets/sprites_25d/prop_log.png"
			return "res://assets/sprites_25d/prop_rock.png"
		_:
			if seed_val < 4: return "res://assets/sprites_25d/prop_pine.png"
			if seed_val < 8: return "res://assets/sprites_25d/prop_fern.png"
			if seed_val < 12: return "res://assets/sprites_25d/prop_fossil.png"
			return "res://assets/sprites_25d/prop_rock.png"

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(ui_root)

	# --- TOP COMMAND BANNER ---
	top_bar = PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 94.0
	var top_sb := StyleBoxFlat.new()
	top_sb.bg_color = Color(0.07, 0.09, 0.10, 0.78)
	top_sb.border_width_bottom = 5
	top_sb.border_color = Color(0.42, 0.76, 0.56, 0.9)
	top_sb.content_margin_left = 24.0
	top_sb.content_margin_right = 24.0
	top_sb.content_margin_top = 10.0
	top_sb.content_margin_bottom = 10.0
	top_bar.add_theme_stylebox_override("panel", top_sb)
	ui_root.add_child(top_bar)

	var top_hbox := HFlowContainer.new()
	top_hbox.add_theme_constant_override("h_separation", 24)
	top_hbox.add_theme_constant_override("v_separation", 6)
	top_bar.add_child(top_hbox)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 2)
	top_hbox.add_child(title_box)

	lbl_world = Label.new()
	lbl_world.text = "新竹遺址 · 龍族復興紀元"
	lbl_world.add_theme_font_size_override("font_size", 20)
	lbl_world.modulate = Color(0.65, 0.85, 0.72)
	title_box.add_child(lbl_world)

	lbl_round = Label.new()
	lbl_round.add_theme_font_size_override("font_size", 32)
	lbl_round.modulate = Color(0.98, 0.86, 0.52)
	title_box.add_child(lbl_round)

	lbl_phase = Label.new()
	lbl_phase.add_theme_font_size_override("font_size", 28)
	lbl_phase.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_hbox.add_child(lbl_phase)

	# Wood & Ore with icons inside a recessed pill
	var res_pill := PanelContainer.new()
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color(0.06, 0.08, 0.08, 0.85)
	pill_sb.border_color = Color(0.75, 0.65, 0.42, 0.45)
	pill_sb.set_border_width_all(1)
	pill_sb.set_corner_radius_all(12)
	pill_sb.content_margin_left = 14
	pill_sb.content_margin_right = 14
	pill_sb.content_margin_top = 5
	pill_sb.content_margin_bottom = 5
	res_pill.add_theme_stylebox_override("panel", pill_sb)
	top_hbox.add_child(res_pill)

	var res_hbox := HBoxContainer.new()
	res_hbox.add_theme_constant_override("separation", 18)
	res_pill.add_child(res_hbox)

	if ResourceLoader.exists("res://assets/sprites_25d/res_wood.png"):
		var w_icon := TextureRect.new()
		w_icon.texture = load("res://assets/sprites_25d/res_wood.png")
		w_icon.custom_minimum_size = Vector2(46, 46)
		w_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		w_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		res_hbox.add_child(w_icon)
	lbl_wood = Label.new()
	lbl_wood.add_theme_font_size_override("font_size", 28)
	lbl_wood.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_wood.modulate = Color(0.95, 0.80, 0.55)
	res_hbox.add_child(lbl_wood)

	if ResourceLoader.exists("res://assets/sprites_25d/res_ore.png"):
		var o_icon := TextureRect.new()
		o_icon.texture = load("res://assets/sprites_25d/res_ore.png")
		o_icon.custom_minimum_size = Vector2(46, 46)
		o_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		o_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		res_hbox.add_child(o_icon)
	lbl_ore = Label.new()
	lbl_ore.add_theme_font_size_override("font_size", 28)
	lbl_ore.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_ore.modulate = Color(0.62, 0.88, 1.0)
	res_hbox.add_child(lbl_ore)

	# Core HP ProgressBar
	var core_box := VBoxContainer.new()
	core_box.custom_minimum_size = Vector2(360, 0)
	core_box.add_theme_constant_override("separation", 4)
	top_hbox.add_child(core_box)

	lbl_core_hp = Label.new()
	lbl_core_hp.add_theme_font_size_override("font_size", 22)
	core_box.add_child(lbl_core_hp)

	pb_core_hp = ProgressBar.new()
	pb_core_hp.custom_minimum_size = Vector2(360, 22)
	pb_core_hp.max_value = GameData.CORE_MAX_HP
	pb_core_hp.value = GameData.CORE_MAX_HP
	pb_core_hp.show_percentage = false
	core_box.add_child(pb_core_hp)

	# Starter Dino HP ProgressBar
	var st_box := VBoxContainer.new()
	st_box.custom_minimum_size = Vector2(320, 0)
	st_box.add_theme_constant_override("separation", 4)
	top_hbox.add_child(st_box)

	lbl_starter_status = Label.new()
	lbl_starter_status.add_theme_font_size_override("font_size", 22)
	st_box.add_child(lbl_starter_status)

	pb_starter_hp = ProgressBar.new()
	pb_starter_hp.custom_minimum_size = Vector2(320, 22)
	pb_starter_hp.max_value = 190.0
	pb_starter_hp.value = 190.0
	pb_starter_hp.show_percentage = false
	var st_fill := StyleBoxFlat.new()
	st_fill.bg_color = Color(0.28, 0.78, 0.88, 1)
	st_fill.corner_radius_top_left = 4
	st_fill.corner_radius_top_right = 4
	st_fill.corner_radius_bottom_left = 4
	st_fill.corner_radius_bottom_right = 4
	pb_starter_hp.add_theme_stylebox_override("fill", st_fill)
	st_box.add_child(pb_starter_hp)

	var btn_map := Button.new()
	btn_map.text = "大新竹地圖"
	btn_map.custom_minimum_size = Vector2(140, 50)
	btn_map.add_theme_font_size_override("font_size", 20)
	btn_map.pressed.connect(func():
		if overworld_overlay:
			_refresh_overworld()
			overworld_overlay.visible = true
	)
	top_hbox.add_child(btn_map)

	# --- LEFT PANEL: 遺跡防禦工事 ---
	left_panel = PanelContainer.new()
	left_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left_panel.offset_left = 14.0
	left_panel.offset_top = 110.0
	left_panel.offset_right = 406.0
	left_panel.offset_bottom = -20.0
	ui_root.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 12)
	left_panel.add_child(left_vbox)

	var build_title := Label.new()
	build_title.text = "遺跡防禦工事"
	build_title.add_theme_font_size_override("font_size", 30)
	build_title.modulate = Color(0.96, 0.82, 0.45)
	left_vbox.add_child(build_title)

	var build_sub := Label.new()
	build_sub.text = "竹科殘骸 × 龍族鍛造武器"
	build_sub.add_theme_font_size_override("font_size", 18)
	build_sub.modulate = Color(0.68, 0.82, 0.72)
	left_vbox.add_child(build_sub)
	left_vbox.add_child(HSeparator.new())

	var build_scroll := ScrollContainer.new()
	build_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	build_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	build_scroll.scroll_deadzone = 8
	left_vbox.add_child(build_scroll)

	var build_scroll_vbox := VBoxContainer.new()
	build_scroll_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	build_scroll_vbox.add_theme_constant_override("separation", 10)
	build_scroll.add_child(build_scroll_vbox)

	build_list_vbox = VBoxContainer.new()
	build_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	build_list_vbox.add_theme_constant_override("separation", 10)
	build_scroll_vbox.add_child(build_list_vbox)

	btn_sell = Button.new()
	btn_sell.text = "拆除工事 (全額退還 100%)"
	btn_sell.custom_minimum_size = Vector2(0, 58)
	btn_sell.add_theme_font_size_override("font_size", 20)
	btn_sell.pressed.connect(func(): _select_tool("sell"))
	build_scroll_vbox.add_child(btn_sell)

	btn_start_wave = Button.new()
	btn_start_wave.custom_minimum_size = Vector2(0, 88)
	btn_start_wave.add_theme_font_size_override("font_size", 28)
	var cta_sb := StyleBoxFlat.new()
	cta_sb.bg_color = Color(0.16, 0.44, 0.30, 0.86)
	cta_sb.border_width_left = 2
	cta_sb.border_width_top = 2
	cta_sb.border_width_right = 3
	cta_sb.border_width_bottom = 6
	cta_sb.border_color = Color(0.95, 0.78, 0.35, 1)
	cta_sb.shadow_color = Color(0, 0, 0, 0.45)
	cta_sb.shadow_size = 6
	cta_sb.shadow_offset = Vector2(1, 3)
	cta_sb.corner_radius_top_left = 10
	cta_sb.corner_radius_top_right = 10
	cta_sb.corner_radius_bottom_left = 10
	cta_sb.corner_radius_bottom_right = 10
	btn_start_wave.add_theme_stylebox_override("normal", cta_sb)
	btn_start_wave.pressed.connect(_start_combat_wave)
	left_vbox.add_child(btn_start_wave)

	# --- RIGHT PANEL: 新竹龍族軍團 ---
	right_panel = PanelContainer.new()
	right_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right_panel.offset_left = -406.0
	right_panel.offset_top = 110.0
	right_panel.offset_right = -14.0
	right_panel.offset_bottom = -20.0
	ui_root.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 10)
	right_panel.add_child(right_vbox)

	var dino_title := Label.new()
	dino_title.text = "新竹龍族軍團"
	dino_title.add_theme_font_size_override("font_size", 30)
	dino_title.modulate = Color(0.55, 0.92, 0.72)
	right_vbox.add_child(dino_title)

	var dino_sub := Label.new()
	dino_sub.text = "點擊夥伴卡片後於戰場佈陣"
	dino_sub.add_theme_font_size_override("font_size", 18)
	dino_sub.modulate = Color(0.68, 0.82, 0.72)
	right_vbox.add_child(dino_sub)
	right_vbox.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 8
	right_vbox.add_child(scroll)

	dino_list_vbox = VBoxContainer.new()
	dino_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dino_list_vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(dino_list_vbox)

	# --- BOTTOM HINT PILL ---
	hint_panel = PanelContainer.new()
	hint_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint_panel.offset_left = 430.0
	hint_panel.offset_top = -70.0
	hint_panel.offset_right = -430.0
	hint_panel.offset_bottom = -12.0
	ui_root.add_child(hint_panel)

	lbl_hint = Label.new()
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_hint.add_theme_font_size_override("font_size", 22)
	lbl_hint.modulate = Color(0.92, 0.90, 0.80)
	hint_panel.add_child(lbl_hint)

	# --- MODAL POPUP (Boss Recruited / Victory / Defeat) ---
	modal_panel = PanelContainer.new()
	modal_panel.set_anchors_preset(Control.PRESET_CENTER)
	modal_panel.offset_left = -520.0
	modal_panel.offset_top = -270.0
	modal_panel.offset_right = 520.0
	modal_panel.offset_bottom = 270.0
	modal_panel.visible = false
	ui_root.add_child(modal_panel)

	var m_vbox := VBoxContainer.new()
	m_vbox.add_theme_constant_override("separation", 22)
	modal_panel.add_child(m_vbox)

	modal_title = Label.new()
	modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_title.add_theme_font_size_override("font_size", 36)
	modal_title.modulate = Color(0.98, 0.84, 0.45)
	m_vbox.add_child(modal_title)

	var m_hbox := HBoxContainer.new()
	m_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_hbox.add_theme_constant_override("separation", 28)
	m_vbox.add_child(m_hbox)

	modal_portrait = TextureRect.new()
	modal_portrait.custom_minimum_size = Vector2(190, 190)
	modal_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	modal_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	m_hbox.add_child(modal_portrait)

	modal_body = Label.new()
	modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_body.add_theme_font_size_override("font_size", 24)
	m_hbox.add_child(modal_body)

	modal_btn = Button.new()
	modal_btn.custom_minimum_size = Vector2(0, 76)
	modal_btn.add_theme_font_size_override("font_size", 28)
	modal_btn.pressed.connect(_on_modal_btn_pressed)
	m_vbox.add_child(modal_btn)

	# --- PRE-COMBAT UNPLACED DINO CONFIRMATION DIALOG ---
	confirm_panel = PanelContainer.new()
	confirm_panel.set_anchors_preset(Control.PRESET_CENTER)
	confirm_panel.offset_left = -420.0
	confirm_panel.offset_top = -190.0
	confirm_panel.offset_right = 420.0
	confirm_panel.offset_bottom = 190.0
	confirm_panel.visible = false
	ui_root.add_child(confirm_panel)

	var c_vbox := VBoxContainer.new()
	c_vbox.add_theme_constant_override("separation", 22)
	confirm_panel.add_child(c_vbox)

	var c_title := Label.new()
	c_title.text = "尚有恐龍夥伴未佈陣！"
	c_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c_title.add_theme_font_size_override("font_size", 32)
	c_title.modulate = Color(1.0, 0.78, 0.35)
	c_vbox.add_child(c_title)

	confirm_body = Label.new()
	confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	confirm_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	confirm_body.add_theme_font_size_override("font_size", 24)
	c_vbox.add_child(confirm_body)

	var c_hbox := HBoxContainer.new()
	c_hbox.add_theme_constant_override("separation", 24)
	c_vbox.add_child(c_hbox)

	var btn_confirm_cancel := Button.new()
	btn_confirm_cancel.text = "取消（回去佈陣）"
	btn_confirm_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_confirm_cancel.custom_minimum_size = Vector2(0, 70)
	btn_confirm_cancel.add_theme_font_size_override("font_size", 24)
	btn_confirm_cancel.pressed.connect(func(): confirm_panel.visible = false)
	c_hbox.add_child(btn_confirm_cancel)

	var btn_confirm_go := Button.new()
	btn_confirm_go.text = "繼續開戰"
	btn_confirm_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_confirm_go.custom_minimum_size = Vector2(0, 70)
	btn_confirm_go.add_theme_font_size_override("font_size", 24)
	btn_confirm_go.modulate = Color(1.0, 0.85, 0.65)
	btn_confirm_go.pressed.connect(func():
		confirm_panel.visible = false
		_begin_combat_wave_confirmed()
	)
	c_hbox.add_child(btn_confirm_go)

	# --- ON-SCREEN ZOOM CONTROLS (+ / -) ---
	zoom_box = VBoxContainer.new()
	zoom_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	zoom_box.offset_left = -486.0
	zoom_box.offset_top = 116.0
	zoom_box.offset_right = -420.0
	zoom_box.offset_bottom = 326.0
	zoom_box.add_theme_constant_override("separation", 8)
	ui_root.add_child(zoom_box)

	btn_speed = Button.new()
	btn_speed.text = "1x"
	btn_speed.custom_minimum_size = Vector2(60, 54)
	btn_speed.add_theme_font_size_override("font_size", 24)
	btn_speed.pressed.connect(_toggle_game_speed)
	zoom_box.add_child(btn_speed)

	var btn_zin := Button.new()
	btn_zin.text = "+"
	btn_zin.custom_minimum_size = Vector2(60, 60)
	btn_zin.add_theme_font_size_override("font_size", 32)
	btn_zin.pressed.connect(func(): _adjust_zoom(0.18))
	zoom_box.add_child(btn_zin)

	var btn_zout := Button.new()
	btn_zout.text = "-"
	btn_zout.custom_minimum_size = Vector2(60, 60)
	btn_zout.add_theme_font_size_override("font_size", 32)
	btn_zout.pressed.connect(func(): _adjust_zoom(-0.18))
	zoom_box.add_child(btn_zout)

	# --- 12-STAGE HSINCHU OVERWORLD MAP OVERLAY (Starts here directly!) ---
	overworld_overlay = Control.new()
	overworld_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overworld_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overworld_overlay.visible = true
	ui_root.add_child(overworld_overlay)

	var ov_bg := ColorRect.new()
	ov_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov_bg.color = Color(0.02, 0.03, 0.04, 1.0)
	ov_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overworld_overlay.add_child(ov_bg)

	overworld_map_rect = TextureRect.new()
	overworld_map_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	overworld_map_rect.offset_top = 80.0
	overworld_map_rect.offset_bottom = -132.0
	if ResourceLoader.exists("res://assets/maps/overworld_12.jpg"):
		overworld_map_rect.texture = load("res://assets/maps/overworld_12.jpg")
	overworld_map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overworld_map_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	overworld_map_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overworld_overlay.add_child(overworld_map_rect)

	var ov_top := PanelContainer.new()
	ov_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	ov_top.offset_bottom = 78.0
	overworld_overlay.add_child(ov_top)
	var ov_top_hb := HBoxContainer.new()
	ov_top_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	ov_top_hb.add_theme_constant_override("separation", 24)
	ov_top.add_child(ov_top_hb)
	var ov_title := Label.new()
	ov_title.text = "恐龍家園守衛戰 · 大新竹 12 關卡作戰地圖"
	ov_title.add_theme_font_size_override("font_size", 28)
	ov_title.modulate = Color(0.98, 0.90, 0.62)
	ov_top_hb.add_child(ov_title)

	var ov_intro_btn := Button.new()
	ov_intro_btn.text = "遊戲介紹"
	ov_intro_btn.custom_minimum_size = Vector2(120, 44)
	ov_intro_btn.add_theme_font_size_override("font_size", 18)
	ov_intro_btn.pressed.connect(func():
		play_sfx("ui_click", -2.0, 0.03)
		_show_intro(0)
	)
	ov_top_hb.add_child(ov_intro_btn)

	overworld_btns.clear()
	for i in range(GameData.STAGES.size()):
		var st_d: Dictionary = GameData.STAGES[i]
		var s_btn := Button.new()
		s_btn.text = "%02d" % int(st_d["num"])
		s_btn.custom_minimum_size = Vector2(62, 62)
		s_btn.size = Vector2(62, 62)
		s_btn.add_theme_font_size_override("font_size", 22)
		var idx := i
		s_btn.pressed.connect(func(): _on_overworld_node_pressed(idx))
		overworld_overlay.add_child(s_btn)
		overworld_btns.append(s_btn)

	overworld_sel_card = PanelContainer.new()
	overworld_sel_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overworld_sel_card.custom_minimum_size = Vector2(180, 0)
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.06, 0.10, 0.12, 0.92)
	card_sb.border_color = Color(0.95, 0.82, 0.38, 0.95)
	card_sb.set_border_width_all(2)
	card_sb.set_corner_radius_all(10)
	card_sb.content_margin_left = 12.0
	card_sb.content_margin_right = 12.0
	card_sb.content_margin_top = 8.0
	card_sb.content_margin_bottom = 8.0
	overworld_sel_card.add_theme_stylebox_override("panel", card_sb)
	overworld_overlay.add_child(overworld_sel_card)

	var card_vb := VBoxContainer.new()
	card_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_vb.add_theme_constant_override("separation", 3)
	overworld_sel_card.add_child(card_vb)

	overworld_sel_title = Label.new()
	overworld_sel_title.add_theme_font_size_override("font_size", 17)
	overworld_sel_title.modulate = Color(0.98, 0.90, 0.58)
	card_vb.add_child(overworld_sel_title)

	overworld_sel_norm = Label.new()
	overworld_sel_norm.add_theme_font_size_override("font_size", 16)
	card_vb.add_child(overworld_sel_norm)

	overworld_sel_hard = Label.new()
	overworld_sel_hard.add_theme_font_size_override("font_size", 16)
	card_vb.add_child(overworld_sel_hard)

	var ov_bot := PanelContainer.new()
	ov_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	ov_bot.offset_top = -124.0
	ov_bot.offset_bottom = -12.0
	ov_bot.offset_left = 24.0
	ov_bot.offset_right = -24.0
	overworld_overlay.add_child(ov_bot)
	var ov_bot_hb := HBoxContainer.new()
	ov_bot_hb.add_theme_constant_override("separation", 14)
	ov_bot.add_child(ov_bot_hb)

	overworld_info_lbl = Label.new()
	overworld_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overworld_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overworld_info_lbl.add_theme_font_size_override("font_size", 20)
	ov_bot_hb.add_child(overworld_info_lbl)

	overworld_norm_btn = Button.new()
	overworld_norm_btn.text = "標準守衛\n(一般)"
	overworld_norm_btn.custom_minimum_size = Vector2(138, 76)
	overworld_norm_btn.add_theme_font_size_override("font_size", 19)
	overworld_norm_btn.pressed.connect(func(): _set_overworld_difficulty("normal"))
	ov_bot_hb.add_child(overworld_norm_btn)

	overworld_hard_btn = Button.new()
	overworld_hard_btn.text = "末日生存\n(困難)"
	overworld_hard_btn.custom_minimum_size = Vector2(138, 76)
	overworld_hard_btn.add_theme_font_size_override("font_size", 19)
	overworld_hard_btn.pressed.connect(func(): _set_overworld_difficulty("hard"))
	ov_bot_hb.add_child(overworld_hard_btn)

	overworld_play_btn = Button.new()
	overworld_play_btn.text = "出擊第 01 關"
	overworld_play_btn.custom_minimum_size = Vector2(210, 76)
	overworld_play_btn.add_theme_font_size_override("font_size", 24)
	overworld_play_btn.modulate = Color(0.55, 1.0, 0.72)
	overworld_play_btn.pressed.connect(func(): _launch_stage(overworld_selected_idx))
	ov_bot_hb.add_child(overworld_play_btn)

	# --- 2-PAGE INTRO OVERLAY (Game Background -> How to Play) ---
	intro_overlay = ColorRect.new()
	intro_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro_overlay.color = Color(0.02, 0.04, 0.05, 0.86)
	intro_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	intro_overlay.visible = true
	ui_root.add_child(intro_overlay)

	var intro_center := CenterContainer.new()
	intro_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_overlay.add_child(intro_center)

	var intro_card := PanelContainer.new()
	intro_card.custom_minimum_size = Vector2(920, 520)
	var intro_sb := StyleBoxFlat.new()
	intro_sb.bg_color = Color(0.06, 0.09, 0.11, 0.96)
	intro_sb.border_color = Color(0.88, 0.72, 0.38, 0.95)
	intro_sb.set_border_width_all(3)
	intro_sb.set_corner_radius_all(18)
	intro_sb.content_margin_left = 34.0
	intro_sb.content_margin_right = 34.0
	intro_sb.content_margin_top = 26.0
	intro_sb.content_margin_bottom = 26.0
	intro_card.add_theme_stylebox_override("panel", intro_sb)
	intro_center.add_child(intro_card)

	var intro_vb := VBoxContainer.new()
	intro_vb.add_theme_constant_override("separation", 18)
	intro_card.add_child(intro_vb)

	var intro_hdr := HBoxContainer.new()
	intro_hdr.add_theme_constant_override("separation", 16)
	intro_vb.add_child(intro_hdr)

	intro_title_lbl = Label.new()
	intro_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro_title_lbl.add_theme_font_size_override("font_size", 32)
	intro_title_lbl.modulate = Color(0.98, 0.88, 0.52)
	intro_hdr.add_child(intro_title_lbl)

	intro_page_lbl = Label.new()
	intro_page_lbl.add_theme_font_size_override("font_size", 22)
	intro_page_lbl.modulate = Color(0.65, 0.92, 0.78)
	intro_hdr.add_child(intro_page_lbl)

	intro_body_lbl = RichTextLabel.new()
	intro_body_lbl.bbcode_enabled = true
	intro_body_lbl.fit_content = false
	intro_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	intro_body_lbl.add_theme_font_size_override("normal_font_size", 23)
	intro_body_lbl.add_theme_font_size_override("bold_font_size", 24)
	intro_body_lbl.add_theme_constant_override("line_separation", 8)
	intro_vb.add_child(intro_body_lbl)

	var intro_btns_hb := HBoxContainer.new()
	intro_btns_hb.add_theme_constant_override("separation", 16)
	intro_vb.add_child(intro_btns_hb)

	intro_prev_btn = Button.new()
	intro_prev_btn.custom_minimum_size = Vector2(210, 62)
	intro_prev_btn.add_theme_font_size_override("font_size", 22)
	intro_prev_btn.pressed.connect(_on_intro_prev_pressed)
	intro_btns_hb.add_child(intro_prev_btn)

	var intro_spacer := Control.new()
	intro_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro_btns_hb.add_child(intro_spacer)

	intro_next_btn = Button.new()
	intro_next_btn.custom_minimum_size = Vector2(280, 62)
	intro_next_btn.add_theme_font_size_override("font_size", 24)
	intro_next_btn.modulate = Color(0.55, 1.0, 0.72)
	intro_next_btn.pressed.connect(_on_intro_next_pressed)
	intro_btns_hb.add_child(intro_next_btn)

	_show_intro(0)

	# --- STRICT LANDSCAPE OVERLAY (shown only when screen is portrait) ---
	rotate_overlay = ColorRect.new()
	rotate_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	rotate_overlay.color = Color(0.04, 0.05, 0.06, 0.96)
	rotate_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	rotate_overlay.visible = false
	ui_root.add_child(rotate_overlay)

	var rot_center := CenterContainer.new()
	rot_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	rot_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rotate_overlay.add_child(rot_center)

	var rot_card := PanelContainer.new()
	rot_card.custom_minimum_size = Vector2(560, 320)
	var rot_sb := StyleBoxFlat.new()
	rot_sb.bg_color = Color(0.08, 0.10, 0.11, 0.96)
	rot_sb.border_color = Color(0.82, 0.70, 0.44, 0.90)
	rot_sb.set_border_width_all(3)
	rot_sb.set_corner_radius_all(18)
	rot_sb.content_margin_left = 28
	rot_sb.content_margin_right = 28
	rot_sb.content_margin_top = 28
	rot_sb.content_margin_bottom = 28
	rot_card.add_theme_stylebox_override("panel", rot_sb)
	rot_center.add_child(rot_card)

	var rot_vbox := VBoxContainer.new()
	rot_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	rot_vbox.add_theme_constant_override("separation", 16)
	rot_card.add_child(rot_vbox)

	var rot_icon := Control.new()
	rot_icon.custom_minimum_size = Vector2(120, 92)
	rot_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rot_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rot_icon.draw.connect(_draw_rotate_icon.bind(rot_icon))
	rot_vbox.add_child(rot_icon)

	var rot_title := Label.new()
	rot_title.text = "請將裝置轉為橫向遊玩"
	rot_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rot_title.add_theme_font_size_override("font_size", 34)
	rot_title.modulate = Color(0.98, 0.92, 0.76)
	rot_vbox.add_child(rot_title)

	var rot_desc := Label.new()
	rot_desc.text = "《恐龍家園守衛戰》採用 2.5D 橫向戰術視野\n旋轉螢幕即可進入完整戰場與操作介面"
	rot_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rot_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rot_desc.add_theme_font_size_override("font_size", 22)
	rot_desc.modulate = Color(0.80, 0.86, 0.82)
	rot_vbox.add_child(rot_desc)

func _show_intro(page: int) -> void:
	intro_page = clampi(page, 0, 1)
	if intro_overlay:
		intro_overlay.visible = true
	if intro_page_lbl:
		intro_page_lbl.text = "第 %d / 2 頁" % (intro_page + 1)
	if intro_page == 0:
		intro_title_lbl.text = "恐龍家園守衛戰 · 世界觀背景"
		intro_body_lbl.text = "[color=#F5DF9A][b]人類隱退，恐龍重掌大新竹！[/b][/color]\n\n" + \
			"在未知劇變之後，人類文明在新竹留下一座座長滿青苔的廢墟遺跡——\n" + \
			"從都城隍廟、東門迎曦門、新竹火車站，一路延伸到竹科廠區與南寮漁港，\n" + \
			"如今皆已成為恐龍重新掌權的棲息領地。\n\n" + \
			"你是少數與龍族締結羈絆的[color=#78F5B4][b]「恐龍馴獸師」[/b][/color]，\n" + \
			"帶著最初夥伴迅猛龍[color=#78F5B4][b]「阿泰」[/b][/color]，利用竹科殘骸鍛造防禦工事、收服各地頭目夥伴，\n" + \
			"一步步守住這片屬於你們的 12 座新竹家園！"
		intro_prev_btn.text = "跳過介紹"
		intro_next_btn.text = "下一頁：遊戲玩法"
	else:
		intro_title_lbl.text = "恐龍家園守衛戰 · 遊戲玩法"
		intro_body_lbl.text = "[color=#F5DF9A][b]1. 備戰佈陣[/b][/color]\n" + \
			"    點選左側「遺跡防禦工事」與右側「新竹龍族軍團」夥伴，在中央綠色棋格佈陣（可用左側「拆除工事」按鈕調整陣型），完成後按左下角「吹響號角」開戰。\n\n" + \
			"[color=#F5DF9A][b]2. 戰場指揮與搶收素材[/b][/color]\n" + \
			"    戰鬥中直接[color=#78F5B4][b]點擊地面[/b][/color]即可指揮迅猛龍「阿泰」移動；記得派阿泰衝向路口撿取掉落的[color=#78F5B4][b]木材與礦石[/b][/color]，沒撿到就會消失！\n\n" + \
			"[color=#F5DF9A][b]3. 收編頭目與雙難度挑戰[/b][/color]\n" + \
			"    擊退每關全部波次與頭目即可將牠收編入隊（每關最多可派 3 隻夥伴恐龍同時助陣）；在大新竹地圖可自由切換「標準守衛」與「末日生存（困難）」，雙難度獨立紀錄戰績與解鎖進度！"
		intro_prev_btn.text = "上一頁：遊戲背景"
		intro_next_btn.text = "開始遊戲（進入地圖）"

func _on_intro_prev_pressed() -> void:
	play_sfx("ui_click", -2.0, 0.03)
	if intro_page == 0:
		if intro_overlay:
			intro_overlay.visible = false
	else:
		_show_intro(0)

func _on_intro_next_pressed() -> void:
	play_sfx("ui_click", -2.0, 0.03)
	if intro_page == 0:
		_show_intro(1)
	else:
		if intro_overlay:
			intro_overlay.visible = false

func _set_overworld_difficulty(mode: String) -> void:
	GameData.difficulty_mode = mode
	play_sfx("ui_click", -2.0, 0.03)
	_refresh_overworld()

func _refresh_overworld() -> void:
	_layout_overworld_nodes()
	if overworld_norm_btn:
		if GameData.difficulty_mode == "normal":
			_apply_selected_style(overworld_norm_btn, Color(0.38, 1.0, 0.68, 1.0), Color(0.11, 0.27, 0.20, 0.96))
		else:
			overworld_norm_btn.remove_theme_stylebox_override("normal")
			overworld_norm_btn.remove_theme_stylebox_override("hover")
			overworld_norm_btn.remove_theme_stylebox_override("pressed")
	if overworld_hard_btn:
		if GameData.difficulty_mode == "hard":
			_apply_selected_style(overworld_hard_btn, Color(1.0, 0.42, 0.35, 1.0), Color(0.30, 0.11, 0.11, 0.96))
		else:
			overworld_hard_btn.remove_theme_stylebox_override("normal")
			overworld_hard_btn.remove_theme_stylebox_override("hover")
			overworld_hard_btn.remove_theme_stylebox_override("pressed")
	for i in range(overworld_btns.size()):
		var b := overworld_btns[i]
		var unlocked: bool = GameData.is_stage_unlocked(i, GameData.difficulty_mode)
		var c_norm: bool = GameData.is_stage_cleared(i, "normal")
		var c_hard: bool = GameData.is_stage_cleared(i, "hard")
		var cleared_cur: bool = c_norm if GameData.difficulty_mode == "normal" else c_hard
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(32)
		sb.set_border_width_all(3 if i == overworld_selected_idx else 2)
		if i == overworld_selected_idx:
			sb.bg_color = Color(0.14, 0.42, 0.28, 0.96)
			sb.border_color = Color(0.98, 0.85, 0.35, 1.0)
		elif unlocked:
			sb.bg_color = Color(0.10, 0.28, 0.22, 0.92) if not cleared_cur else Color(0.12, 0.32, 0.38, 0.92)
			sb.border_color = Color(0.45, 0.98, 0.68, 0.95)
		else:
			sb.bg_color = Color(0.12, 0.14, 0.15, 0.82)
			sb.border_color = Color(0.45, 0.48, 0.50, 0.70)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		b.modulate = Color.WHITE if unlocked else Color(0.65, 0.68, 0.70, 0.85)
	_update_overworld_info()
	_layout_overworld_nodes()

func _layout_overworld_nodes() -> void:
	if overworld_btns.is_empty():
		return
	var vis: Vector2 = get_viewport().get_visible_rect().size
	var top_pad: float = 80.0
	var bot_pad: float = 132.0
	var avail_w: float = vis.x
	var avail_h: float = maxf(100.0, vis.y - top_pad - bot_pad)
	var tex_aspect: float = 16.0 / 9.0
	var box_aspect: float = avail_w / avail_h
	var img_h: float = avail_h if box_aspect >= tex_aspect else (avail_w / tex_aspect)
	var img_w: float = img_h * tex_aspect
	var ox: float = (avail_w - img_w) * 0.5
	var oy: float = top_pad + (avail_h - img_h) * 0.5
	for i in range(overworld_btns.size()):
		var p: Vector2 = GameData.STAGES[i]["overworld_pos"]
		var b := overworld_btns[i]
		b.position = Vector2(ox + p.x * img_w - b.size.x * 0.5, oy + p.y * img_h - b.size.y * 0.5)
	if overworld_sel_card and overworld_selected_idx >= 0 and overworld_selected_idx < overworld_btns.size():
		var sel_b := overworld_btns[overworld_selected_idx]
		var card_sz := overworld_sel_card.get_combined_minimum_size()
		var cx: float = sel_b.position.x + sel_b.size.x + 12.0
		if cx + card_sz.x > vis.x - 24.0:
			cx = sel_b.position.x - card_sz.x - 12.0
		var cy: float = clampf(sel_b.position.y + sel_b.size.y * 0.5 - card_sz.y * 0.5, 84.0, vis.y - 140.0 - card_sz.y)
		overworld_sel_card.position = Vector2(cx, cy)

func _on_overworld_node_pressed(idx: int) -> void:
	play_sfx("ui_click", -2.0, 0.03)
	overworld_selected_idx = idx
	_refresh_overworld()

func _update_overworld_info() -> void:
	var st_d: Dictionary = GameData.STAGES[clampi(overworld_selected_idx, 0, GameData.STAGES.size() - 1)]
	var unlocked: bool = GameData.is_stage_unlocked(overworld_selected_idx, GameData.difficulty_mode)
	var impl: bool = bool(st_d.get("implemented", false))
	var c_norm: bool = GameData.is_stage_cleared(overworld_selected_idx, "normal")
	var c_hard: bool = GameData.is_stage_cleared(overworld_selected_idx, "hard")
	var diff_str := "標準守衛" if GameData.difficulty_mode == "normal" else "末日生存（困難）"
	var status_txt := "【已開放】" if unlocked else ("【敬請期待】" if not impl else ("【需先通關前一關（%s）】" % diff_str))
	var clear_txt := ""
	if impl:
		clear_txt = " ｜ 戰績：%s · %s" % ["簡單已破" if c_norm else "簡單未破", "困難已破" if c_hard else "困難未破"]
	if overworld_sel_card:
		overworld_sel_title.text = "第 %02d 關戰績" % int(st_d["num"])
		if impl:
			overworld_sel_norm.visible = true
			overworld_sel_hard.visible = true
			overworld_sel_norm.text = "簡單：%s" % ("已通關" if c_norm else "未通關")
			overworld_sel_norm.modulate = Color(0.48, 1.0, 0.68) if c_norm else Color(0.70, 0.74, 0.76)
			overworld_sel_hard.text = "困難：%s" % ("已通關" if c_hard else "未通關")
			overworld_sel_hard.modulate = Color(1.0, 0.82, 0.35) if c_hard else Color(0.70, 0.74, 0.76)
		else:
			overworld_sel_norm.visible = true
			overworld_sel_hard.visible = false
			overworld_sel_norm.text = "尚未開放"
			overworld_sel_norm.modulate = Color(0.68, 0.70, 0.72)
	if overworld_info_lbl:
		overworld_info_lbl.text = "第 %02d 關 · %s（%s）%s ｜ 難度：%s%s\n%s" % [int(st_d["num"]), st_d["name_zh"], st_d["area_zh"], status_txt, diff_str, clear_txt, st_d["desc_zh"]]
	if overworld_play_btn:
		overworld_play_btn.disabled = not unlocked
		overworld_play_btn.text = "出擊第 %02d 關" % int(st_d["num"]) if unlocked else "尚未開放"

func _launch_stage(idx: int) -> void:
	if not GameData.is_stage_unlocked(idx, GameData.difficulty_mode):
		play_sfx("demolish", -4.0, 0.0)
		_update_overworld_info()
		return
	GameData.current_stage_idx = idx
	if overworld_overlay:
		overworld_overlay.visible = false
	play_sfx("wave_start", -1.0, 0.0)
	_init_new_game()

func _toggle_game_speed() -> void:
	game_speed = 2.0 if game_speed < 1.5 else 1.0
	Engine.time_scale = game_speed
	if btn_speed:
		btn_speed.text = "2x" if game_speed > 1.5 else "1x"
		btn_speed.modulate = Color(1.0, 0.85, 0.40) if game_speed > 1.5 else Color(1.0, 1.0, 1.0)
	play_sfx("build", -4.0, 0.02)

func play_sfx(sound_name: String, vol_offset: float = 0.0, pitch_jitter: float = 0.05) -> void:
	if sfx:
		sfx.play(sound_name, vol_offset, pitch_jitter)

func _clamp_camera() -> void:
	if cam == null or map_sprite == null or map_sprite.texture == null:
		return
	var vis: Vector2 = get_viewport().get_visible_rect().size
	var map_sz: Vector2 = map_sprite.texture.get_size() * map_sprite.scale
	var min_zoom: float = maxf(0.55, maxf(vis.x / maxf(1.0, map_sz.x), vis.y / maxf(1.0, map_sz.y)))
	if cam.zoom.x < min_zoom:
		cam.zoom = Vector2(min_zoom, min_zoom)
	var half_vis: Vector2 = (vis * 0.5) / maxf(0.1, cam.zoom.x)
	var map_half: Vector2 = map_sz * 0.5
	var min_x: float = map_sprite.position.x - map_half.x + half_vis.x
	var max_x: float = map_sprite.position.x + map_half.x - half_vis.x
	var min_y: float = map_sprite.position.y - map_half.y + half_vis.y
	var max_y: float = map_sprite.position.y + map_half.y - half_vis.y
	cam.position.x = map_sprite.position.x if min_x > max_x else clampf(cam.position.x, min_x, max_x)
	cam.position.y = map_sprite.position.y if min_y > max_y else clampf(cam.position.y, min_y, max_y)

func _adjust_zoom(delta_z: float) -> void:
	if cam == null:
		return
	user_zoom_set = true
	var z: float = clampf(cam.zoom.x + delta_z, 0.55, 2.40)
	cam.zoom = Vector2(z, z)
	_clamp_camera()

func _draw_rotate_icon(ctrl: Control) -> void:
	var c := ctrl.size * 0.5
	var gold := Color(0.95, 0.82, 0.46, 0.98)
	var dim := Color(0.55, 0.92, 0.72, 0.85)
	# Landscape phone frame
	var phone := Rect2(c.x - 36.0, c.y - 20.0, 72.0, 44.0)
	ctrl.draw_rect(phone, Color(0.14, 0.22, 0.20, 0.9), true)
	ctrl.draw_rect(phone, gold, false, 3.5)
	# Dynamic island pill inside landscape phone
	ctrl.draw_rect(Rect2(c.x - 28.0, c.y - 8.0, 6.0, 16.0), gold, true)
	# Curved rotation arrow above
	ctrl.draw_arc(c, 42.0, deg_to_rad(-145.0), deg_to_rad(-35.0), 20, dim, 3.5)
	var tip := c + Vector2(cos(deg_to_rad(-35.0)), sin(deg_to_rad(-35.0))) * 42.0
	ctrl.draw_polygon(PackedVector2Array([tip + Vector2(4, 6), tip + Vector2(-9, 1), tip + Vector2(2, -8)]), PackedColorArray([dim, dim, dim]))

func _apply_responsive_layout() -> void:
	var win_sz: Vector2 = Vector2(DisplayServer.window_get_size())
	var is_touch: bool = DisplayServer.is_touchscreen_available() or OS.has_feature("web_android") or OS.has_feature("web_ios")
	var min_dim: float = minf(win_sz.x, win_sz.y)
	var is_portrait_win: bool = win_sz.y > win_sz.x

	var css_min_dim: float = min_dim
	var css_w: float = win_sz.x
	var sai_l_css: float = 0.0
	var sai_r_css: float = 0.0
	var sai_b_css: float = 0.0
	if OS.has_feature("web"):
		var jw = JavaScriptBridge.eval("window.innerWidth || 0")
		var jh = JavaScriptBridge.eval("window.innerHeight || 0")
		if typeof(jw) in [TYPE_INT, TYPE_FLOAT] and typeof(jh) in [TYPE_INT, TYPE_FLOAT] and float(jw) > 0.0 and float(jh) > 0.0:
			css_w = float(jw)
			css_min_dim = minf(float(jw), float(jh))
		var jl = JavaScriptBridge.eval("parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--sai-l')) || 0")
		var jr = JavaScriptBridge.eval("parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--sai-r')) || 0")
		var jb = JavaScriptBridge.eval("parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--sai-b')) || 0")
		if typeof(jl) in [TYPE_INT, TYPE_FLOAT]: sai_l_css = float(jl)
		if typeof(jr) in [TYPE_INT, TYPE_FLOAT]: sai_r_css = float(jr)
		if typeof(jb) in [TYPE_INT, TYPE_FLOAT]: sai_b_css = float(jb)

	var is_phone_landscape: bool = (not is_portrait_win) and (css_min_dim <= 500.0)

	# Scale UI & Camera cleanly for PC (2K/1080p), Tablet, Landscape Mobile, and Portrait Mobile
	var in_combat: bool = (current_phase == GameData.Phase.COMBAT)
	var scale_factor: float = 1.0
	if not user_zoom_set and cam:
		if is_portrait_win:
			cam.zoom = Vector2(1.85, 1.85)
		elif in_combat:
			var cz: float = 0.80 if (is_touch or css_min_dim < 700.0) else 0.76
			cam.zoom = Vector2(cz, cz)
		elif is_phone_landscape:
			cam.zoom = Vector2(1.25, 1.25)
		elif is_touch or css_min_dim < 700.0:
			cam.zoom = Vector2(1.30, 1.30)
		elif css_min_dim < 950.0:
			cam.zoom = Vector2(1.05, 1.05)
		else:
			cam.zoom = Vector2(1.0, 1.0)

	if is_portrait_win:
		scale_factor = 3.1
	elif is_phone_landscape:
		scale_factor = 2.25
	elif is_touch or css_min_dim < 700.0:
		scale_factor = 1.45
	elif css_min_dim < 950.0:
		scale_factor = 1.20
	else:
		scale_factor = 1.0

	get_tree().root.content_scale_factor = scale_factor

	var vis: Vector2 = get_viewport().get_visible_rect().size
	var is_portrait: bool = vis.y > vis.x
	if rotate_overlay:
		rotate_overlay.visible = is_portrait
	_layout_overworld_nodes()
	var ui_per_css: float = vis.x / maxf(1.0, css_w)
	var safe_l: float = sai_l_css * ui_per_css
	var safe_r: float = sai_r_css * ui_per_css
	var safe_b: float = sai_b_css * ui_per_css
	var usable_w: float = maxf(640.0, vis.x - safe_l - safe_r)
	var side_w: float = clampf(usable_w * (0.28 if is_phone_landscape else 0.22), 270.0, 396.0)

	if top_bar:
		top_bar.offset_left = safe_l
		top_bar.offset_right = -safe_r
		top_bar.offset_bottom = 175.0 if is_portrait else 94.0

	if is_portrait:
		# Portrait phone/tablet: compact bottom-split panels so battlefield stays clear in upper-middle
		var half_w: float = vis.x * 0.48
		if left_panel:
			left_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
			left_panel.offset_left = 8.0
			left_panel.offset_right = half_w
			left_panel.offset_top = -470.0
			left_panel.offset_bottom = -74.0
		if right_panel:
			right_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			right_panel.offset_left = -half_w
			right_panel.offset_right = -8.0
			right_panel.offset_top = -470.0
			right_panel.offset_bottom = -74.0
		if hint_panel:
			hint_panel.offset_left = 10.0
			hint_panel.offset_right = -10.0
		if modal_panel:
			modal_panel.offset_left = -(vis.x * 0.46)
			modal_panel.offset_right = (vis.x * 0.46)
			modal_panel.offset_top = -260.0
			modal_panel.offset_bottom = 260.0
		if confirm_panel:
			confirm_panel.offset_left = -(vis.x * 0.44)
			confirm_panel.offset_right = (vis.x * 0.44)
			confirm_panel.offset_top = -200.0
			confirm_panel.offset_bottom = 200.0
		if zoom_box:
			zoom_box.offset_left = -76.0
			zoom_box.offset_right = -12.0
			zoom_box.offset_top = 188.0
			zoom_box.offset_bottom = 326.0
	else:
		if left_panel:
			left_panel.visible = not in_combat
			left_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
			left_panel.offset_left = 12.0 + safe_l
			left_panel.offset_top = 104.0
			left_panel.offset_right = 12.0 + safe_l + side_w
			left_panel.offset_bottom = -(16.0 + safe_b * 0.5)
		if right_panel:
			right_panel.visible = not in_combat
			right_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
			right_panel.offset_left = -(12.0 + safe_r + side_w)
			right_panel.offset_top = 104.0
			right_panel.offset_right = -(12.0 + safe_r)
			right_panel.offset_bottom = -(16.0 + safe_b * 0.5)
		if hint_panel:
			hint_panel.visible = not in_combat
			hint_panel.offset_left = 12.0 + safe_l + side_w + 12.0
			hint_panel.offset_right = -(12.0 + safe_r + side_w + 12.0)
			hint_panel.offset_top = -(70.0 + safe_b * 0.5)
			hint_panel.offset_bottom = -(12.0 + safe_b * 0.5)
		if modal_panel:
			modal_panel.offset_left = -520.0
			modal_panel.offset_right = 520.0
			modal_panel.offset_top = -270.0
			modal_panel.offset_bottom = 270.0
		if confirm_panel:
			confirm_panel.offset_left = -420.0
			confirm_panel.offset_right = 420.0
			confirm_panel.offset_top = -190.0
			confirm_panel.offset_bottom = 190.0
		if zoom_box:
			zoom_box.offset_left = -(safe_r + 84.0) if in_combat else -(safe_r + side_w + 84.0)
			zoom_box.offset_right = -(safe_r + 20.0) if in_combat else -(safe_r + side_w + 20.0)
			zoom_box.offset_top = 108.0
			zoom_box.offset_bottom = 318.0
	_clamp_camera()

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

	var diff: Dictionary = GameData.get_diff()
	current_round = 1
	wood = int(diff["init_wood"])
	ore = int(diff["init_ore"])
	core_hp = GameData.CORE_MAX_HP
	recruited_dinos.clear()
	for i in range(GameData.STAGES.size()):
		if GameData.is_stage_cleared(i, GameData.difficulty_mode):
			var rd: String = str(GameData.STAGES[i].get("recruit_dino", ""))
			if rd != "" and GameData.DINOS.has(rd) and not recruited_dinos.has(rd):
				recruited_dinos.append(rd)
	selected_tool = ""
	wave_end_pending = false
	modal_panel.visible = false
	game_speed = 1.0
	Engine.time_scale = 1.0
	if btn_speed:
		btn_speed.text = "1x"
		btn_speed.modulate = Color.WHITE

	_enter_prep_phase()

func _enter_prep_phase() -> void:
	current_phase = GameData.Phase.PREP
	_populate_iso_ground()
	var st: Dictionary = GameData.get_stage()
	var core_c: Vector2i = GameData.get_core_cell()
	if core_node:
		core_node.position = GameData.cell_to_world(core_c)
	if lbl_world:
		lbl_world.text = "第 %02d 關 · %s" % [int(st["num"]), st["name_zh"]]
	starter_dino.reset_for_prep(GameData.cell_to_world(Vector2i(9, 13)))
	for t in placed_towers.values():
		if is_instance_valid(t):
			t.heal(t.max_hp * 0.35)
	for d in placed_dinos.values():
		if is_instance_valid(d):
			d.revive_for_prep()
	_refresh_ui()
	queue_redraw()
	if prep_overlay:
		prep_overlay.queue_redraw()

func _refresh_ui() -> void:
	var waves: Array = GameData.get_stage().get("waves", GameData.WAVES)
	lbl_round.text = "第 %d / %d 波" % [current_round, waves.size()]

	if current_phase == GameData.Phase.PREP:
		lbl_phase.text = "【備戰整頓】"
		lbl_phase.modulate = Color(0.45, 0.95, 0.65)
		btn_start_wave.disabled = false
		btn_start_wave.text = "吹響號角 · 迎戰第 %d 波" % current_round
		lbl_hint.text = "先點選左側工事或右側恐龍再於菱格佈陣  |  右鍵：全額退還拆除  |  部署完成點擊左側開戰"
		if left_panel:
			left_panel.visible = true
		if right_panel:
			right_panel.visible = true
		if hint_panel:
			hint_panel.visible = true
	elif current_phase == GameData.Phase.COMBAT:
		lbl_phase.text = "【九降風來襲 · 守衛戰】"
		lbl_phase.modulate = Color(1.0, 0.48, 0.38)
		btn_start_wave.disabled = true
		btn_start_wave.text = "龍群交戰中..."
		if left_panel:
			left_panel.visible = false
		if right_panel:
			right_panel.visible = false
		if hint_panel:
			hint_panel.visible = false

	_apply_responsive_layout()

	lbl_wood.text = "%d" % wood
	lbl_ore.text = "%d" % ore
	lbl_core_hp.text = "龍巢核心 HP: %d / %d" % [ceili(core_hp), int(GameData.CORE_MAX_HP)]
	pb_core_hp.value = core_hp
	_rebuild_build_buttons()
	_rebuild_dino_buttons()

func _make_icon_badge(tex: Texture2D, sz: float, border_col: Color) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(sz, sz)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.08, 0.85)
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	frame.add_theme_stylebox_override("panel", sb)

	var icon := TextureRect.new()
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(icon)
	return frame

func _apply_selected_style(btn: Button, border_col: Color, bg_col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(border_col.r, border_col.g, border_col.b, 0.35)
	sb.shadow_size = 8
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)

func _rebuild_build_buttons() -> void:
	if btn_sell:
		if selected_tool == "sell":
			btn_sell.text = "★ 拆除模式中（點擊目標）"
			_apply_selected_style(btn_sell, Color(1.0, 0.68, 0.25, 1.0), Color(0.28, 0.16, 0.08, 0.96))
		else:
			btn_sell.text = "拆除工事 (全額退還 100%)"
			btn_sell.remove_theme_stylebox_override("normal")
			btn_sell.remove_theme_stylebox_override("hover")
			btn_sell.remove_theme_stylebox_override("pressed")
	for c in build_list_vbox.get_children():
		c.queue_free()
	for tid in ["crossbow", "catapult", "barricade", "totem"]:
		var td: Dictionary = GameData.TOWERS[tid]
		var can_afford: bool = (wood >= td["wood"] and ore >= td["ore"])
		var is_selected: bool = (selected_tool == "tower:" + tid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 118)
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.disabled = (current_phase != GameData.Phase.PREP)
		if is_selected:
			if can_afford:
				_apply_selected_style(btn, Color(0.38, 1.0, 0.68, 1.0), Color(0.11, 0.27, 0.20, 0.96))
			else:
				_apply_selected_style(btn, Color(1.0, 0.38, 0.38, 1.0), Color(0.30, 0.11, 0.11, 0.96))
		elif not can_afford:
			btn.modulate = Color(0.76, 0.50, 0.50, 0.88)
		btn.pressed.connect(func(): _select_tool("tower:" + tid))

		var margin := MarginContainer.new()
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override("margin_left", 10)
		margin.add_theme_constant_override("margin_right", 10)
		margin.add_theme_constant_override("margin_top", 8)
		margin.add_theme_constant_override("margin_bottom", 8)
		btn.add_child(margin)

		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 10)
		margin.add_child(hbox)

		if ResourceLoader.exists(td["sprite_path"]):
			var badge_col := Color(0.45, 0.90, 0.62, 0.78) if can_afford else Color(0.88, 0.42, 0.42, 0.75)
			hbox.add_child(_make_icon_badge(load(td["sprite_path"]), 74.0, badge_col))

		var txt_vbox := VBoxContainer.new()
		txt_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		txt_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_vbox.add_theme_constant_override("separation", 2)
		hbox.add_child(txt_vbox)

		var status_tag := ("★ 已選取" if is_selected else "可建造") if can_afford else ("★ 已選取(不足)" if is_selected else "素材不足")
		var lbl_name := Label.new()
		lbl_name.text = "%s · %s" % [td["name_zh"], status_tag]
		lbl_name.add_theme_font_size_override("font_size", 21)
		lbl_name.modulate = Color(0.58, 0.98, 0.70) if can_afford else Color(1.0, 0.46, 0.46)
		lbl_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_vbox.add_child(lbl_name)

		var lbl_cost := Label.new()
		lbl_cost.text = "木材 %d  ｜  礦石 %d" % [td["wood"], td["ore"]]
		lbl_cost.add_theme_font_size_override("font_size", 18)
		lbl_cost.modulate = Color(0.98, 0.85, 0.48) if can_afford else Color(1.0, 0.68, 0.68)
		lbl_cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_vbox.add_child(lbl_cost)

		var lbl_desc := Label.new()
		lbl_desc.text = td["desc_zh"]
		lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_desc.add_theme_font_size_override("font_size", 17)
		lbl_desc.modulate = Color(0.84, 0.88, 0.84)
		lbl_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_vbox.add_child(lbl_desc)

		build_list_vbox.add_child(btn)

func _rebuild_dino_buttons() -> void:
	for c in dino_list_vbox.get_children():
		c.queue_free()

	# Starter Dino card
	var st: Dictionary = GameData.DINOS["velociraptor"]
	var st_card := PanelContainer.new()
	st_card.mouse_filter = Control.MOUSE_FILTER_PASS
	dino_list_vbox.add_child(st_card)
	var st_hbox := HBoxContainer.new()
	st_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_hbox.add_theme_constant_override("separation", 10)
	st_card.add_child(st_hbox)
	if ResourceLoader.exists(st["sprite_path"]):
		st_hbox.add_child(_make_icon_badge(load(st["sprite_path"]), 70.0, Color(0.45, 0.92, 0.76, 0.80)))
	var st_lbl := Label.new()
	st_lbl.text = "最初夥伴 · %s\n點擊／輕點地面移動採集" % st["name_zh"]
	st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_lbl.add_theme_font_size_override("font_size", 19)
	st_lbl.modulate = Color(0.72, 0.96, 0.84)
	st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_hbox.add_child(st_lbl)

	if bool(GameData.get_stage().get("solo_mode", false)):
		var solo_lbl := Label.new()
		solo_lbl.text = "【第 01 關 · 單人試煉】\n本關僅能操控阿泰與現代防禦工事作戰！\n通關後即可收服首位恐龍夥伴。"
		solo_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		solo_lbl.add_theme_font_size_override("font_size", 18)
		solo_lbl.modulate = Color(0.95, 0.85, 0.55)
		dino_list_vbox.add_child(solo_lbl)
		return

	var cap_lbl := Label.new()
	cap_lbl.text = "助陣上限：已部署 %d / %d 隻" % [placed_dinos.size(), GameData.MAX_DEPLOYED_DINOS]
	cap_lbl.add_theme_font_size_override("font_size", 18)
	cap_lbl.modulate = Color(1.0, 0.72, 0.38) if placed_dinos.size() >= GameData.MAX_DEPLOYED_DINOS else Color(0.68, 0.92, 0.82)
	dino_list_vbox.add_child(cap_lbl)

	for did in recruited_dinos:
		var dd: Dictionary = GameData.DINOS[did]
		var is_placed := _is_dino_placed(did)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 114)
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.disabled = (current_phase != GameData.Phase.PREP)
		if selected_tool == "dino:" + did:
			_apply_selected_style(btn, Color(0.45, 0.88, 1.0, 1.0), Color(0.10, 0.22, 0.30, 0.96))
		btn.pressed.connect(func(): _select_tool("dino:" + did))

		var margin := MarginContainer.new()
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override("margin_left", 10)
		margin.add_theme_constant_override("margin_right", 10)
		margin.add_theme_constant_override("margin_top", 8)
		margin.add_theme_constant_override("margin_bottom", 8)
		btn.add_child(margin)

		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 10)
		margin.add_child(hbox)

		if ResourceLoader.exists(dd["sprite_path"]):
			var badge_col := Color(0.45, 0.92, 0.68, 0.80) if is_placed else Color(0.92, 0.76, 0.42, 0.80)
			hbox.add_child(_make_icon_badge(load(dd["sprite_path"]), 74.0, badge_col))

		var txt_vbox := VBoxContainer.new()
		txt_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		txt_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_vbox.add_theme_constant_override("separation", 2)
		hbox.add_child(txt_vbox)

		var status_str := "已駐守" if is_placed else "待命"
		var lbl_name := Label.new()
		lbl_name.text = "%s · %s" % [dd["name_zh"], status_str]
		lbl_name.add_theme_font_size_override("font_size", 21)
		lbl_name.modulate = Color(0.58, 0.96, 0.74) if is_placed else Color(0.98, 0.86, 0.52)
		lbl_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_vbox.add_child(lbl_name)

		var lbl_skill := Label.new()
		lbl_skill.text = "%s\n技：%s" % [dd["trait_zh"].split("：")[0], dd["skill_zh"].split("：")[0]]
		lbl_skill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_skill.add_theme_font_size_override("font_size", 17)
		lbl_skill.modulate = Color(0.86, 0.90, 0.86)
		lbl_skill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_vbox.add_child(lbl_skill)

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
	play_sfx("ui_click", -2.0, 0.03)
	_rebuild_build_buttons()
	_rebuild_dino_buttons()
	queue_redraw()
	if prep_overlay:
		prep_overlay.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touch_points[event.index] = event.position
			if touch_points.size() == 1:
				press_screen_pos = event.position
				press_dragged = false
				touch_had_multi = false
			elif touch_points.size() >= 2:
				was_pinching = true
				touch_had_multi = true
				press_dragged = true
				var pts := touch_points.values()
				last_pinch_dist = pts[0].distance_to(pts[1])
		else:
			touch_points.erase(event.index)
			last_pinch_dist = 0.0
			if touch_points.is_empty():
				was_pinching = false
	elif event is InputEventScreenDrag and cam:
		touch_points[event.index] = event.position
		if touch_points.size() == 2:
			was_pinching = true
			touch_had_multi = true
			press_dragged = true
			var pts := touch_points.values()
			var dist: float = pts[0].distance_to(pts[1])
			if last_pinch_dist > 10.0:
				var factor: float = dist / last_pinch_dist
				user_zoom_set = true
				var z: float = clampf(cam.zoom.x * factor, 0.55, 2.40)
				cam.zoom = Vector2(z, z)
				_clamp_camera()
			last_pinch_dist = dist
		elif touch_points.size() == 1 and not was_pinching and current_phase == GameData.Phase.PREP:
			if event.position.distance_to(press_screen_pos) > 12.0:
				press_dragged = true
			cam.position -= event.relative / cam.zoom.x
			_clamp_camera()
	elif event is InputEventMagnifyGesture and cam:
		user_zoom_set = true
		var z: float = clampf(cam.zoom.x * event.factor, 0.55, 2.40)
		cam.zoom = Vector2(z, z)
		_clamp_camera()
	elif event is InputEventMouseButton and cam:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_adjust_zoom(0.10)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_adjust_zoom(-0.10)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			cam_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				left_mouse_down = true
				press_screen_pos = event.position
				press_dragged = false
			else:
				var dist_ok: bool = (current_phase == GameData.Phase.COMBAT) or (event.position.distance_to(press_screen_pos) <= 14.0)
				var should_click: bool = left_mouse_down and (not press_dragged) and (not was_pinching) and (not touch_had_multi) and dist_ok
				left_mouse_down = false
				press_dragged = false
				if should_click and not (rotate_overlay and rotate_overlay.visible) and not (overworld_overlay and overworld_overlay.visible) and not modal_panel.visible:
					var world_pos: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * event.position
					if current_phase == GameData.Phase.PREP:
						var is_demolish: bool = (selected_tool == "sell")
						var cell := _find_demolish_target_cell(world_pos) if is_demolish else GameData.world_to_cell(world_pos)
						if GameData.is_buildable_cell(cell) and not is_cell_blocked(cell):
							_handle_cell_left_click(cell)
					elif current_phase == GameData.Phase.COMBAT and starter_dino:
						starter_dino.set_move_target(world_pos)
						spawn_fx(starter_dino.move_target, Color(0.35, 0.98, 0.72), 28.0, true, "VFX_AOE_Ring")
	elif event is InputEventMouseMotion and cam and current_phase == GameData.Phase.PREP:
		if cam_dragging:
			cam.position -= event.relative / cam.zoom.x
			_clamp_camera()
		elif left_mouse_down and touch_points.is_empty():
			if press_dragged or event.position.distance_to(press_screen_pos) > 14.0:
				press_dragged = true
				cam.position -= event.relative / cam.zoom.x
				_clamp_camera()

	if (rotate_overlay and rotate_overlay.visible) or (overworld_overlay and overworld_overlay.visible):
		return

	if modal_panel.visible:
		return

	if current_phase == GameData.Phase.COMBAT:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and starter_dino:
			starter_dino.set_move_target(get_global_mouse_position())
			spawn_fx(starter_dino.move_target, Color(0.35, 0.98, 0.72), 28.0, true, "VFX_AOE_Ring")
		return

	if current_phase != GameData.Phase.PREP:
		return

	if event is InputEventMouseMotion:
		var world_pos := get_global_mouse_position()
		var cell := _find_demolish_target_cell(world_pos) if selected_tool == "sell" else GameData.world_to_cell(world_pos)
		if cell != hover_cell:
			hover_cell = cell
			queue_redraw()
			if prep_overlay:
				prep_overlay.queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var world_pos := get_global_mouse_position()
		var cell := _find_demolish_target_cell(world_pos)
		if not GameData.is_buildable_cell(cell) or is_cell_blocked(cell):
			return
		_handle_cell_right_click(cell)

func _find_demolish_target_cell(world_pos: Vector2) -> Vector2i:
	var exact_cell := GameData.world_to_cell(world_pos)
	if placed_towers.has(exact_cell) or placed_dinos.has(exact_cell):
		return exact_cell
	var snap_radius: float = 115.0
	var best_dist: float = snap_radius
	var best_cell: Vector2i = exact_cell
	for c in placed_towers.keys():
		var c_pos := GameData.cell_to_world(c)
		var d: float = minf(world_pos.distance_to(c_pos), world_pos.distance_to(c_pos - Vector2(0, 18)))
		if d < best_dist:
			best_dist = d
			best_cell = c
	for c in placed_dinos.keys():
		var c_pos := GameData.cell_to_world(c)
		var d: float = minf(world_pos.distance_to(c_pos), world_pos.distance_to(c_pos - Vector2(0, 18)))
		if d < best_dist:
			best_dist = d
			best_cell = c
	return best_cell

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
		play_sfx("build")
		spawn_fx(tower.position, Color(0.45, 0.95, 0.65), 38.0, true, "VFX_Loot_Pickup")
		_refresh_ui()
		queue_redraw()
	elif selected_tool.begins_with("dino:"):
		if placed_towers.has(cell) or placed_dinos.has(cell):
			return
		var did := selected_tool.substr(5)
		var already_placed := false
		for old_cell in placed_dinos.keys():
			if placed_dinos[old_cell].dino_id == did:
				already_placed = true
				break
		if not already_placed and placed_dinos.size() >= GameData.MAX_DEPLOYED_DINOS:
			lbl_hint.text = "每關最多只能派 %d 隻恐龍助陣！請先使用「拆除工事」收回一隻" % GameData.MAX_DEPLOYED_DINOS
			play_sfx("demolish", -4.0, 0.0)
			return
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
		play_sfx("build")
		spawn_fx(ally.position, Color(0.45, 0.85, 1.0), 42.0, true, "VFX_Loot_Pickup")
		_refresh_ui()
		queue_redraw()

func _handle_cell_right_click(cell: Vector2i) -> void:
	if placed_towers.has(cell):
		var t = placed_towers[cell]
		var td: Dictionary = GameData.TOWERS[t.tower_id]
		wood += td["wood"]
		ore += td["ore"]
		t.queue_free()
		placed_towers.erase(cell)
		play_sfx("demolish")
		_refresh_ui()
		queue_redraw()
	elif placed_dinos.has(cell):
		placed_dinos[cell].queue_free()
		placed_dinos.erase(cell)
		play_sfx("demolish")
		_refresh_ui()
		queue_redraw()

func _start_combat_wave() -> void:
	if current_phase != GameData.Phase.PREP:
		return
	var is_solo: bool = bool(GameData.get_stage().get("solo_mode", false))
	if not is_solo and placed_dinos.size() < GameData.MAX_DEPLOYED_DINOS:
		var unplaced_names: Array[String] = []
		for did in recruited_dinos:
			if not _is_dino_placed(did):
				unplaced_names.append(GameData.DINOS[did]["name_zh"])
		if not unplaced_names.is_empty():
			confirm_body.text = "以下已收編的恐龍尚未佈陣上場：\n【%s】\n\n確定不佈陣就直接開始第 %d 波戰鬥嗎？" % ["、".join(unplaced_names), current_round]
			confirm_panel.visible = true
			return
	_begin_combat_wave_confirmed()

func _begin_combat_wave_confirmed() -> void:
	if current_phase != GameData.Phase.PREP:
		return
	confirm_panel.visible = false
	wave_end_pending = false
	current_phase = GameData.Phase.COMBAT
	selected_tool = ""
	hover_cell = Vector2i(-1, -1)
	if not user_zoom_set and cam:
		cam.position = Vector2(1280, 720)
	play_sfx("wave_start", 1.0, 0.0)

	var st: Dictionary = GameData.get_stage()
	var waves: Array = st.get("waves", GameData.WAVES)
	var wave: Dictionary = waves[clampi(current_round - 1, 0, waves.size() - 1)]
	var diff: Dictionary = GameData.get_diff()
	enemies_remaining_to_spawn.clear()
	var minions: Array = wave["minions"]
	var total_count: int = maxi(1, roundi(float(wave["count"]) * float(diff["count_mult"])))
	for i in range(total_count):
		var m_id: String = minions[i % minions.size()]
		enemies_remaining_to_spawn.append({
			"id": m_id,
			"is_boss": false,
			"hp_mult": wave["hp_mult"],
			"boss_hp": wave["boss_hp"]
		})
	if str(wave.get("boss", "")) != "":
		enemies_remaining_to_spawn.append({
			"id": wave["boss"],
			"is_boss": true,
			"hp_mult": wave["hp_mult"],
			"boss_hp": wave["boss_hp"]
		})
	spawn_interval = maxf(0.35, float(wave["interval"]) * float(diff["interval_mult"]))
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
	if prep_overlay:
		prep_overlay.queue_redraw()

func _process(delta: float) -> void:
	if not warmup_queue.is_empty():
		var path: String = warmup_queue.pop_front()
		var tex: Texture2D = GameData.get_tex(path)
		if warmup_sprite and tex != null:
			warmup_sprite.texture = tex
	elif warmup_sprite != null:
		warmup_sprite.queue_free()
		warmup_sprite = null

	if current_phase == GameData.Phase.PREP and cam and not modal_panel.visible:
		var pan := Vector2.ZERO
		if Input.is_action_pressed("move_up"): pan.y -= 1.0
		if Input.is_action_pressed("move_down"): pan.y += 1.0
		if Input.is_action_pressed("move_left"): pan.x -= 1.0
		if Input.is_action_pressed("move_right"): pan.x += 1.0
		if pan.length_squared() > 0.0:
			cam.position += pan.normalized() * 600.0 * delta
			cam.position.x = clampf(cam.position.x, 700.0, 1860.0)
			cam.position.y = clampf(cam.position.y, 400.0, 1040.0)
	if current_phase != GameData.Phase.COMBAT:
		return

	# Smoothly follow starter dino on zoomed-in mobile/tablet screens
	if cam and starter_dino and cam.zoom.x > 1.1:
		cam.position = cam.position.lerp(starter_dino.position, minf(1.0, delta * 5.0))
		cam.position.x = clampf(cam.position.x, 700.0, 1860.0)
		cam.position.y = clampf(cam.position.y, 400.0, 1040.0)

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

	if not wave_end_pending and enemies_remaining_to_spawn.is_empty() and active_enemies.is_empty():
		_on_wave_cleared()

func _spawn_enemy(info: Dictionary) -> void:
	var enemy := EnemyDinoScript.new()
	enemy.setup(info["id"], info["is_boss"], info["hp_mult"], info["boss_hp"], self)
	enemy.position = _random_edge_position()
	enemy.died.connect(_on_enemy_died)
	entities_layer.add_child(enemy)
	active_enemies.append(enemy)

func _random_edge_position() -> Vector2:
	var spawns: Array[Vector2i] = GameData.get_spawn_cells()
	var sc: Vector2i = spawns[randi() % spawns.size()]
	return GameData.cell_to_world(sc) + Vector2(randf_range(-24.0, 24.0), randf_range(-12.0, 12.0))

func _spawn_resource_node(res_type: String) -> void:
	var candidates: Array[Vector2i] = []
	for x in range(GameData.GRID_SIZE):
		for y in range(GameData.GRID_SIZE):
			var c := Vector2i(x, y)
			if GameData.is_walkable_cell(c) and not GameData.is_buildable_cell(c) and not GameData.get_core_cells().has(c) and not is_cell_blocked(c):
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
	play_sfx("pickup", 0.0, 0.04)
	if res_type == "wood":
		wood += amount
		spawn_fx(starter_dino.position, Color(1.0, 0.80, 0.28), 48.0, true, "VFX_Loot_Pickup")
	else:
		ore += amount
		spawn_fx(starter_dino.position, Color(0.35, 0.90, 1.0), 48.0, true, "VFX_Loot_Pickup")
	lbl_wood.text = "%d" % wood
	lbl_ore.text = "%d" % ore

func _on_enemy_died(enemy: Node2D) -> void:
	active_enemies.erase(enemy)

func _on_tower_destroyed(cell: Vector2i) -> void:
	placed_towers.erase(cell)

func _on_wave_cleared() -> void:
	if wave_end_pending:
		return
	wave_end_pending = true

	var st: Dictionary = GameData.get_stage()
	var waves: Array = st.get("waves", GameData.WAVES)
	var wave: Dictionary = waves[clampi(current_round - 1, 0, waves.size() - 1)]
	var boss_id: String = str(wave.get("boss", ""))
	var is_final_wave: bool = (current_round >= waves.size())

	if is_final_wave:
		play_sfx("victory", 0.0, 0.0)
		lbl_phase.text = "【★ 頭目擊破 · 家園守衛成功！ ★】"
	else:
		play_sfx("victory", -4.0, 0.12)
		lbl_phase.text = "【★ 第 %d 波敵軍擊退！ ★】" % current_round

	var pause_tw := create_tween()
	pause_tw.set_ignore_time_scale(true)
	pause_tw.tween_interval(1.2)
	pause_tw.tween_callback(func(): _finalize_wave_cleared(st, waves, boss_id, is_final_wave))

func _finalize_wave_cleared(st: Dictionary, waves: Array, boss_id: String, is_final_wave: bool) -> void:
	wave_end_pending = false
	for r in active_resources:
		if is_instance_valid(r):
			r.queue_free()
	active_resources.clear()

	if is_final_wave:
		var recruit_id: String = str(st.get("recruit_dino", boss_id))
		if recruit_id != "" and not recruited_dinos.has(recruit_id):
			recruited_dinos.append(recruit_id)
		var diff_k: String = GameData.difficulty_mode
		if not GameData.cleared_stages.has(diff_k):
			GameData.cleared_stages[diff_k] = {}
		GameData.cleared_stages[diff_k][GameData.current_stage_idx] = true
		GameData.unlocked_by_diff[diff_k] = maxi(int(GameData.unlocked_by_diff.get(diff_k, 0)), GameData.current_stage_idx + 1)
		current_phase = GameData.Phase.VICTORY
		if recruit_id != "" and GameData.DINOS.has(recruit_id):
			var bd: Dictionary = GameData.DINOS[recruit_id]
			if ResourceLoader.exists(bd["sprite_path"]):
				modal_portrait.texture = load(bd["sprite_path"])
				modal_portrait.visible = true
			modal_title.text = "第 %02d 關守衛成功！收編夥伴：【%s】" % [int(st["num"]), bd["name_zh"]]
			modal_body.text = "成功守住【%s】！\n%s\n\n已自動收編【%s】，可在下一關佈陣助戰！" % [st["name_zh"], bd["trait_zh"], bd["name_zh"]]
		else:
			modal_portrait.visible = false
			modal_title.text = "第 %02d 關守衛成功！" % int(st["num"])
			modal_body.text = "成功守住【%s】！" % st["name_zh"]
		modal_btn.text = "返回大新竹地圖（挑戰下一關）"
		modal_unlock_time = Time.get_ticks_msec() + 450
		modal_panel.visible = true
	else:
		current_phase = GameData.Phase.PREP
		modal_portrait.visible = false
		modal_title.text = "第 %d / %d 波守衛成功！" % [current_round, waves.size()]
		modal_body.text = "成功擋下本波敵軍！\n若戰場仍有破損可整頓防線，準備迎接下一波攻勢。"
		modal_btn.text = "整頓防線 · 進入第 %d 波備戰" % (current_round + 1)
		modal_unlock_time = Time.get_ticks_msec() + 450
		modal_panel.visible = true
		current_round += 1
		_enter_prep_phase()

func _on_modal_btn_pressed() -> void:
	if Time.get_ticks_msec() < modal_unlock_time:
		return
	modal_panel.visible = false
	if current_phase == GameData.Phase.VICTORY or current_phase == GameData.Phase.DEFEAT:
		if current_phase == GameData.Phase.VICTORY:
			var next_idx: int = mini(GameData.current_stage_idx + 1, GameData.STAGES.size() - 1)
			if GameData.is_stage_unlocked(next_idx, GameData.difficulty_mode):
				overworld_selected_idx = next_idx
		if overworld_overlay:
			_refresh_overworld()
			overworld_overlay.visible = true
		else:
			_init_new_game()

func damage_core(amount: float) -> void:
	if current_phase != GameData.Phase.COMBAT:
		return
	core_hp = maxf(0.0, core_hp - amount)
	lbl_core_hp.text = "龍巢核心 HP: %d / %d" % [ceili(core_hp), int(GameData.CORE_MAX_HP)]
	pb_core_hp.value = core_hp
	queue_redraw()
	if core_hp <= 0.0:
		current_phase = GameData.Phase.DEFEAT
		modal_portrait.visible = false
		modal_title.text = "新竹龍巢防線失守..."
		modal_body.text = "龍巢核心在第 %d 波攻勢下崩塌了。\n重新規劃竹科遺跡工事與恐龍防線，再次守衛家園吧！" % current_round
		modal_btn.text = "重整旗鼓（重新開始）"
		modal_unlock_time = Time.get_ticks_msec() + 450
		modal_panel.visible = true

func heal_core(amount: float) -> void:
	core_hp = minf(GameData.CORE_MAX_HP, core_hp + amount)
	lbl_core_hp.text = "龍巢核心 HP: %d / %d" % [ceili(core_hp), int(GameData.CORE_MAX_HP)]
	pb_core_hp.value = core_hp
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
	var core_pos: Vector2 = GameData.get_nearest_core_world(enemy_pos)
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
			var aggro: float = 120.0 if t.tower_id == "barricade" else 95.0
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

func spawn_fx(pos: Vector2, col: Color, radius: float, filled: bool = false, kind: String = "") -> void:
	var vfx_id: String = kind
	if vfx_id == "":
		if not filled and radius <= 45.0:
			vfx_id = "VFX_Hit_Spark"
		elif filled and radius <= 36.0:
			vfx_id = "VFX_Hit_Spark"
		else:
			vfx_id = "VFX_AOE_Ring"
	if vfx_pool:
		vfx_pool.call("spawn", vfx_id, pos, col, radius, false)
	else:
		var fx := EffectPulseScript.new()
		fx.setup(col, radius * 1.45, 0.34, filled)
		fx.position = pos
		fx_layer.add_child(fx)

func spawn_projectile(start_pos: Vector2, target_node: Node2D, fallback_pos: Vector2, speed: float, arc_h: float, col: Color, rad: float, is_arrow: bool, on_hit: Callable) -> void:
	var proj := ProjectileScript.new()
	proj.setup(start_pos, target_node, fallback_pos, speed, arc_h, col, rad, is_arrow, on_hit)
	fx_layer.add_child(proj)

func spawn_floating_text(pos: Vector2, text_str: String, col: Color, font_size: int = 26) -> void:
	var ft := FloatingTextScript.new()
	ft.setup(text_str, col, font_size)
	ft.position = pos + Vector2(0, -40)
	fx_layer.add_child(ft)

func shake_camera(intensity: float = 8.0) -> void:
	if cam == null:
		return
	var tw := create_tween()
	tw.tween_property(cam, "offset", Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity)), 0.05)
	tw.tween_property(cam, "offset", Vector2(randf_range(-intensity * 0.5, intensity * 0.5), randf_range(-intensity * 0.5, intensity * 0.5)), 0.05)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.06)

func _on_starter_hp_changed(hp: float, max_hp: float) -> void:
	if lbl_starter_status and not starter_dino.is_resting:
		lbl_starter_status.text = "迅猛龍 HP: %d / %d" % [ceili(hp), int(max_hp)]
	if pb_starter_hp:
		pb_starter_hp.max_value = max_hp
		pb_starter_hp.value = hp

func _on_starter_rest_changed(is_resting: bool, remaining: float) -> void:
	if not lbl_starter_status:
		return
	if is_resting:
		lbl_starter_status.text = "迅猛龍休養中 (%.1fs)" % remaining
		if pb_starter_hp:
			pb_starter_hp.value = 0
	else:
		lbl_starter_status.text = "迅猛龍 HP: %d / %d" % [ceili(starter_dino.hp), int(starter_dino.max_hp)]
		if pb_starter_hp:
			pb_starter_hp.value = starter_dino.hp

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

func _draw_prep_overlay() -> void:
	# During COMBAT, keep map clean
	if current_phase != GameData.Phase.PREP:
		return

	var core_cells: Array[Vector2i] = GameData.get_core_cells()
	# Show walkable road lanes subtly + crisp green buildable crossroads
	for x in range(GameData.GRID_SIZE):
		for y in range(GameData.GRID_SIZE):
			var c := Vector2i(x, y)
			if GameData.is_buildable_cell(c) and not is_cell_blocked(c):
				var pts := _iso_diamond_points(GameData.cell_to_world(c))
				prep_overlay.draw_colored_polygon(pts, Color(0.25, 0.85, 0.50, 0.14))
				prep_overlay.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.45, 0.98, 0.65, 0.75), 2.0)
			elif GameData.is_walkable_cell(c) and not core_cells.has(c):
				var pts := _iso_diamond_points(GameData.cell_to_world(c))
				prep_overlay.draw_colored_polygon(pts, Color(0.95, 0.78, 0.35, 0.06))
				prep_overlay.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.95, 0.78, 0.35, 0.28), 1.2)

	# When demolish tool is active, mark removable structures with subtle target rings
	if selected_tool == "sell":
		for c in placed_towers.keys():
			prep_overlay.draw_arc(GameData.cell_to_world(c), 34.0, 0.0, TAU, 28, Color(1.0, 0.65, 0.25, 0.45), 2.0)
		for c in placed_dinos.keys():
			prep_overlay.draw_arc(GameData.cell_to_world(c), 34.0, 0.0, TAU, 28, Color(1.0, 0.65, 0.25, 0.45), 2.0)

	# Hover highlight
	if GameData.is_buildable_cell(hover_cell) and not is_cell_blocked(hover_cell) and selected_tool != "":
		var h_center := GameData.cell_to_world(hover_cell)
		var h_pts := _iso_diamond_points(h_center)
		var hl_fill := Color(0.35, 0.95, 0.55, 0.40)
		var hl_line := Color(0.45, 1.0, 0.65, 1.0)
		var hl_width: float = 3.0
		if selected_tool.begins_with("tower:"):
			var tid := selected_tool.substr(6)
			var td: Dictionary = GameData.TOWERS[tid]
			var occupied := placed_towers.has(hover_cell) or placed_dinos.has(hover_cell)
			var affordable: bool = (wood >= td["wood"] and ore >= td["ore"])
			if occupied or not affordable:
				hl_fill = Color(1.0, 0.25, 0.25, 0.42)
				hl_line = Color(1.0, 0.35, 0.35, 1.0)
			else:
				prep_overlay.draw_arc(h_center, td["range"], 0.0, TAU, 36, Color(0.45, 1.0, 0.65, 0.5), 2.0)
		elif selected_tool == "sell":
			var has_target := placed_towers.has(hover_cell) or placed_dinos.has(hover_cell)
			if has_target:
				hl_fill = Color(1.0, 0.35, 0.22, 0.48)
				hl_line = Color(1.0, 0.58, 0.25, 1.0)
				hl_width = 4.0
				prep_overlay.draw_arc(h_center, 46.0, 0.0, TAU, 36, Color(1.0, 0.72, 0.28, 0.95), 3.0)
			else:
				hl_fill = Color(1.0, 0.65, 0.25, 0.16)
				hl_line = Color(1.0, 0.65, 0.25, 0.50)
				hl_width = 2.0
		prep_overlay.draw_colored_polygon(h_pts, hl_fill)
		prep_overlay.draw_polyline(PackedVector2Array([h_pts[0], h_pts[1], h_pts[2], h_pts[3], h_pts[0]]), hl_line, hl_width)

func _draw() -> void:
	# Overgrown post-human Hsinchu urban slate backdrop (covers any aspect ratio)
	draw_rect(Rect2(-2000, -2000, 6000, 6000), Color(0.14, 0.15, 0.17))

	var core_pos := GameData.cell_to_world(GameData.get_core_cell())
	var ratio: float = clampf(core_hp / GameData.CORE_MAX_HP, 0.0, 1.0)
	draw_rect(Rect2(core_pos.x - 68.0, core_pos.y - 90.0, 136.0, 12.0), Color(0.08, 0.06, 0.05, 0.9))
	draw_rect(Rect2(core_pos.x - 68.0, core_pos.y - 90.0, 136.0 * ratio, 12.0), Color(0.32, 0.95, 0.48))
