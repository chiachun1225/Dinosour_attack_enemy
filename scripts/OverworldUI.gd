extends Control
class_name OverworldUI

## Self-contained 12-stage Hsinchu Overworld Map + 2-page Intro Overlay.

signal stage_launch_requested(stage_idx: int)
signal sfx_requested(sound_name: String, volume_db_offset: float, pitch_jitter: float)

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

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	# Default select the highest unlocked implemented stage for current difficulty
	var best_idx: int = int(GameData.unlocked_by_diff.get(GameData.difficulty_mode, 0))
	while best_idx > 0 and not GameData.is_stage_unlocked(best_idx, GameData.difficulty_mode):
		best_idx -= 1
	overworld_selected_idx = best_idx
	refresh()

func _build_ui() -> void:
	var ov_bg := ColorRect.new()
	ov_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov_bg.color = Color(0.02, 0.03, 0.04, 1.0)
	ov_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ov_bg)

	overworld_map_rect = TextureRect.new()
	overworld_map_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	overworld_map_rect.offset_top = 80.0
	overworld_map_rect.offset_bottom = -132.0
	overworld_map_rect.texture = GameData.get_tex("res://assets/maps/overworld_12.jpg")
	overworld_map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overworld_map_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	overworld_map_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overworld_map_rect)

	var ov_top := PanelContainer.new()
	ov_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	ov_top.offset_bottom = 78.0
	add_child(ov_top)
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
		sfx_requested.emit("ui_click", -2.0, 0.03)
		show_intro(0)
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
		s_btn.pressed.connect(func(): _on_node_pressed(idx))
		add_child(s_btn)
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
	add_child(overworld_sel_card)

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
	add_child(ov_bot)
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
	overworld_norm_btn.pressed.connect(func(): _set_difficulty("normal"))
	ov_bot_hb.add_child(overworld_norm_btn)

	overworld_hard_btn = Button.new()
	overworld_hard_btn.text = "末日生存\n(困難)"
	overworld_hard_btn.custom_minimum_size = Vector2(138, 76)
	overworld_hard_btn.add_theme_font_size_override("font_size", 19)
	overworld_hard_btn.pressed.connect(func(): _set_difficulty("hard"))
	ov_bot_hb.add_child(overworld_hard_btn)

	overworld_play_btn = Button.new()
	overworld_play_btn.text = "出擊第 01 關"
	overworld_play_btn.custom_minimum_size = Vector2(210, 76)
	overworld_play_btn.add_theme_font_size_override("font_size", 24)
	overworld_play_btn.modulate = Color(0.55, 1.0, 0.72)
	overworld_play_btn.pressed.connect(_on_play_pressed)
	ov_bot_hb.add_child(overworld_play_btn)

	# --- 2-PAGE INTRO OVERLAY (Game Background -> How to Play) ---
	intro_overlay = ColorRect.new()
	intro_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro_overlay.color = Color(0.02, 0.04, 0.05, 0.86)
	intro_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	intro_overlay.visible = true
	add_child(intro_overlay)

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

	show_intro(0)

func show_overworld(auto_select_idx: int = -1) -> void:
	if auto_select_idx >= 0 and auto_select_idx < GameData.STAGES.size():
		overworld_selected_idx = auto_select_idx
	visible = true
	refresh()

func hide_overworld() -> void:
	visible = false

func is_blocking_input() -> bool:
	return visible or (intro_overlay != null and intro_overlay.visible)

func show_intro(page: int) -> void:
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
	sfx_requested.emit("ui_click", -2.0, 0.03)
	if intro_page == 0:
		if intro_overlay:
			intro_overlay.visible = false
	else:
		show_intro(0)

func _on_intro_next_pressed() -> void:
	sfx_requested.emit("ui_click", -2.0, 0.03)
	if intro_page == 0:
		show_intro(1)
	else:
		if intro_overlay:
			intro_overlay.visible = false

func _set_difficulty(mode: String) -> void:
	GameData.set_difficulty(mode)
	sfx_requested.emit("ui_click", -2.0, 0.03)
	refresh()

func _apply_selected_style(btn: Button, border_col: Color, bg_col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)

func refresh() -> void:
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
	_update_info()
	layout_nodes()

func layout_nodes() -> void:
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

func _on_node_pressed(idx: int) -> void:
	sfx_requested.emit("ui_click", -2.0, 0.03)
	overworld_selected_idx = idx
	refresh()

func _update_info() -> void:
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

func _on_play_pressed() -> void:
	if not GameData.is_stage_unlocked(overworld_selected_idx, GameData.difficulty_mode):
		sfx_requested.emit("demolish", -4.0, 0.0)
		_update_info()
		return
	stage_launch_requested.emit(overworld_selected_idx)
