extends Node

## Central 2.5D isometric game data, 11 Q-version dinosaurs (from Drive Field Guide),
## 4 fixed weapons, and 10 wave configurations.

const GRID_SIZE: int = 21
const CORE_CELL: Vector2i = Vector2i(10, 10)
const BUILD_RADIUS: int = 6

const ISO_TILE_W: float = 104.0
const ISO_TILE_H: float = 52.0
const ISO_ORIGIN: Vector2 = Vector2(1280.0, 200.0)

const INITIAL_WOOD: int = 130
const INITIAL_ORE: int = 80
const CORE_MAX_HP: float = 1000.0
const MAX_DEPLOYED_DINOS: int = 3

static var difficulty_mode: String = "normal"
static var current_stage_idx: int = 0
static var unlocked_by_diff: Dictionary = {"normal": 0, "hard": 0}
static var cleared_stages: Dictionary = {"normal": {}, "hard": {}}
static var tex_cache: Dictionary = {}

func _ready() -> void:
	SaveManager.load_progress()

static func set_difficulty(mode: String) -> void:
	if DIFFICULTIES.has(mode):
		difficulty_mode = mode
		SaveManager.save_progress()

static func mark_stage_cleared(stage_idx: int, mode: String) -> void:
	if not cleared_stages.has(mode):
		cleared_stages[mode] = {}
	cleared_stages[mode][stage_idx] = true
	unlocked_by_diff[mode] = maxi(int(unlocked_by_diff.get(mode, 0)), stage_idx + 1)
	SaveManager.save_progress()

static func get_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if tex_cache.has(path):
		return tex_cache[path]
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path)
		if t != null:
			tex_cache[path] = t
			return t
	return null

static func is_stage_unlocked(idx: int, mode: String = "") -> bool:
	var m: String = difficulty_mode if mode == "" else mode
	var st: Dictionary = STAGES[clampi(idx, 0, STAGES.size() - 1)]
	if not bool(st.get("implemented", false)):
		return false
	return idx <= int(unlocked_by_diff.get(m, 0))

static func is_stage_cleared(idx: int, mode: String) -> bool:
	var d: Dictionary = cleared_stages.get(mode, {})
	return bool(d.get(idx, false))

const DIFFICULTIES: Dictionary = {
	"normal": {
		"name_zh": "標準守衛",
		"init_wood": 100,
		"init_ore": 55,
		"hp_mult": 1.22,
		"dmg_mult": 1.15,
		"count_mult": 1.15,
		"interval_mult": 0.88,
	},
	"hard": {
		"name_zh": "末日生存",
		"init_wood": 70,
		"init_ore": 40,
		"hp_mult": 1.65,
		"dmg_mult": 1.45,
		"count_mult": 1.45,
		"interval_mult": 0.68,
	},
}

static func get_diff() -> Dictionary:
	return DIFFICULTIES.get(difficulty_mode, DIFFICULTIES["normal"])

enum Phase {
	PREP,
	COMBAT,
	VICTORY,
	DEFEAT
}

const DINOS: Dictionary = {
	"velociraptor": {
		"id": "velociraptor",
		"name_zh": "迅猛龍",
		"role_zh": "最初恐龍 · 疾速跑腿與採集",
		"trait_zh": "敏銳採集：移動迅速，自動咬擊周圍敵人並採集素材",
		"skill_zh": "自由移動：上下左右靈活走位採集與閃避",
		"sprite_path": "res://assets/sprites_anim/tai_raptor_icon.png",
		"sheet_path": "res://assets/sprites_anim/tai_raptor_sheet.png",
		"color": Color(0.32, 0.85, 0.72),
		"max_hp": 190.0,
		"attack": 18.0,
		"attack_range": 105.0,
		"attack_cd": 0.65,
		"speed": 410.0,
		"skill_cd": 3.5,
		"is_ranged": false,
		"is_starter": true,
	},
	"dilophosaurus": {
		"id": "dilophosaurus",
		"name_zh": "雙冠龍",
		"role_zh": "第1關頭目 · 遠程毒液射手",
		"trait_zh": "腐蝕毒液：普攻附帶 3 秒持續中毒傷害",
		"skill_zh": "毒霧噴吐：對目標周圍造成範圍毒素傷害與緩速",
		"sprite_path": "res://assets/sprites_anim/dilophosaurus_icon.png",
		"sheet_path": "res://assets/sprites_anim/dilophosaurus_sheet.png",
		"color": Color(0.72, 0.38, 0.88),
		"max_hp": 230.0,
		"attack": 20.0,
		"attack_range": 380.0,
		"attack_cd": 1.05,
		"speed": 170.0,
		"skill_cd": 5.0,
		"is_ranged": true,
		"is_starter": false,
	},
	"pachycephalosaurus": {
		"id": "pachycephalosaurus",
		"name_zh": "腫頭龍",
		"role_zh": "第2關頭目 · 鐵頭擊退守衛",
		"trait_zh": "硬頭反震：攻擊將敵人向後擊退",
		"skill_zh": "鐵頭衝撞：對前方範圍敵人造成重擊並暈眩 1.5 秒",
		"sprite_path": "res://assets/sprites_anim/pachycephalosaurus_icon.png",
		"sheet_path": "res://assets/sprites_anim/pachycephalosaurus_sheet.png",
		"color": Color(0.88, 0.62, 0.35),
		"max_hp": 310.0,
		"attack": 24.0,
		"attack_range": 125.0,
		"attack_cd": 1.0,
		"speed": 165.0,
		"skill_cd": 5.5,
		"is_ranged": false,
		"is_starter": false,
	},
	"brachiosaurus": {
		"id": "brachiosaurus",
		"name_zh": "腕龍",
		"role_zh": "第3關頭目 · 醫療補給巨獸",
		"trait_zh": "醫療背包：定期治療鄰近恐龍與修復防禦工事",
		"skill_zh": "生命甘霖：大範圍治療友軍並為龍巢核心回血",
		"sprite_path": "res://assets/sprites_anim/brachiosaurus_icon.png",
		"sheet_path": "res://assets/sprites_anim/brachiosaurus_sheet.png",
		"color": Color(0.38, 0.82, 0.68),
		"max_hp": 420.0,
		"attack": 20.0,
		"attack_range": 340.0,
		"attack_cd": 1.2,
		"speed": 140.0,
		"skill_cd": 6.0,
		"is_ranged": true,
		"is_starter": false,
	},
	"triceratops": {
		"id": "triceratops",
		"name_zh": "三角龍",
		"role_zh": "第4關頭目 · 重裝盾角坦克",
		"trait_zh": "堅實盾角：減免 30% 所受傷害",
		"skill_zh": "守護咆哮：為周圍友軍與武器提供減傷護盾",
		"sprite_path": "res://assets/sprites_anim/triceratops_icon.png",
		"sheet_path": "res://assets/sprites_anim/triceratops_sheet.png",
		"color": Color(0.42, 0.78, 0.48),
		"max_hp": 540.0,
		"attack": 25.0,
		"attack_range": 130.0,
		"attack_cd": 1.25,
		"speed": 135.0,
		"skill_cd": 7.5,
		"is_ranged": false,
		"is_starter": false,
	},
	"stegosaurus": {
		"id": "stegosaurus",
		"name_zh": "劍龍",
		"role_zh": "第5關頭目 · 尾刺反傷守衛",
		"trait_zh": "背板反傷：受擊時反彈 25% 傷害給攻擊者",
		"skill_zh": "尾刺橫掃：對周圍 360° 敵人造成範圍傷害",
		"sprite_path": "res://assets/sprites_anim/stegosaurus_icon.png",
		"sheet_path": "res://assets/sprites_anim/stegosaurus_sheet.png",
		"color": Color(0.75, 0.62, 0.32),
		"max_hp": 480.0,
		"attack": 32.0,
		"attack_range": 155.0,
		"attack_cd": 1.15,
		"speed": 140.0,
		"skill_cd": 5.5,
		"is_ranged": false,
		"is_starter": false,
	},
	"pteranodon": {
		"id": "pteranodon",
		"name_zh": "翼手龍",
		"role_zh": "第6關頭目 · 高空遠程空襲",
		"trait_zh": "高空視野：極遠射程與高攻速",
		"skill_zh": "俯衝空襲：對遠處目標區域發動高傷暴擊打擊",
		"sprite_path": "res://assets/sprites_anim/pteranodon_icon.png",
		"sheet_path": "res://assets/sprites_anim/pteranodon_sheet.png",
		"color": Color(0.78, 0.55, 0.85),
		"max_hp": 125.0,
		"attack": 28.0,
		"attack_range": 480.0,
		"attack_cd": 0.75,
		"speed": 240.0,
		"skill_cd": 6.0,
		"is_ranged": true,
		"is_starter": false,
	},
	"ankylosaurus": {
		"id": "ankylosaurus",
		"name_zh": "甲龍",
		"role_zh": "第7關頭目 · 控場重錘坦",
		"trait_zh": "重甲壁壘：極高血量與 40% 物理減傷",
		"skill_zh": "地震重錘：震暈周圍大範圍敵人 2 秒",
		"sprite_path": "res://assets/sprites_anim/ankylosaurus_icon.png",
		"sheet_path": "res://assets/sprites_anim/ankylosaurus_sheet.png",
		"color": Color(0.68, 0.55, 0.38),
		"max_hp": 680.0,
		"attack": 34.0,
		"attack_range": 135.0,
		"attack_cd": 1.3,
		"speed": 120.0,
		"skill_cd": 7.0,
		"is_ranged": false,
		"is_starter": false,
	},
	"parasaurolophus": {
		"id": "parasaurolophus",
		"name_zh": "副櫛龍",
		"role_zh": "第8關頭目 · 音律鼓舞輔助",
		"trait_zh": "共鳴鼓舞：周圍友軍與武器攻速提升 18%",
		"skill_zh": "音律號角：治療大範圍友方恐龍並微幅修復家園核心",
		"sprite_path": "res://assets/sprites_anim/parasaurolophus_icon.png",
		"sheet_path": "res://assets/sprites_anim/parasaurolophus_sheet.png",
		"color": Color(0.95, 0.82, 0.45),
		"max_hp": 380.0,
		"attack": 22.0,
		"attack_range": 350.0,
		"attack_cd": 1.15,
		"speed": 165.0,
		"skill_cd": 6.0,
		"is_ranged": true,
		"is_starter": false,
	},
	"spinosaurus": {
		"id": "spinosaurus",
		"name_zh": "棘龍",
		"role_zh": "第9關頭目 · 狂暴背帆戰士",
		"trait_zh": "狂暴背帆：生命低於 50% 時攻速與傷害 +35%",
		"skill_zh": "撕裂狂爪：爆發高傷範圍爪擊並處決殘血敵人",
		"sprite_path": "res://assets/sprites_anim/spinosaurus_icon.png",
		"sheet_path": "res://assets/sprites_anim/spinosaurus_sheet.png",
		"color": Color(0.25, 0.78, 0.85),
		"max_hp": 540.0,
		"attack": 46.0,
		"attack_range": 165.0,
		"attack_cd": 0.85,
		"speed": 180.0,
		"skill_cd": 5.0,
		"is_ranged": false,
		"is_starter": false,
	},
	"tyrannosaurus": {
		"id": "tyrannosaurus",
		"name_zh": "霸王龍",
		"role_zh": "第10關終極頭目 · 霸主",
		"trait_zh": "霸王威壓：周圍敵人移速與攻擊力下降 20%",
		"skill_zh": "毀滅咬擊：毀滅性範圍咬擊並震懾敵人",
		"sprite_path": "res://assets/sprites_anim/tyrannosaurus_icon.png",
		"sheet_path": "res://assets/sprites_anim/tyrannosaurus_sheet.png",
		"color": Color(0.92, 0.35, 0.28),
		"max_hp": 880.0,
		"attack": 65.0,
		"attack_range": 185.0,
		"attack_cd": 0.95,
		"speed": 160.0,
		"skill_cd": 6.5,
		"is_ranged": false,
		"is_starter": false,
	},
}

const TOWERS: Dictionary = {
	"crossbow": {
		"id": "crossbow",
		"name_zh": "SWAT 狙擊砲塔",
		"desc_zh": "單體高頻精準狙擊，性價比高",
		"wood": 30,
		"ore": 10,
		"max_hp": 110.0,
		"damage": 22.0,
		"range": 420.0,
		"cooldown": 0.65,
		"aoe": 0.0,
		"sprite_path": "res://assets/sprites_anim/tower_sniper_icon.png",
		"sheet_path": "res://assets/sprites_anim/tower_sniper_sheet.png",
		"color": Color(0.45, 0.72, 0.95),
	},
	"catapult": {
		"id": "catapult",
		"name_zh": "多管火箭砲台",
		"desc_zh": "發射火箭彈造成大範圍爆炸傷害",
		"wood": 40,
		"ore": 35,
		"max_hp": 125.0,
		"damage": 52.0,
		"range": 480.0,
		"cooldown": 2.0,
		"aoe": 155.0,
		"sprite_path": "res://assets/sprites_anim/tower_rocket_icon.png",
		"sheet_path": "res://assets/sprites_anim/tower_rocket_sheet.png",
		"color": Color(0.95, 0.52, 0.22),
	},
	"barricade": {
		"id": "barricade",
		"name_zh": "氣壓伸縮地刺",
		"desc_zh": "高耐久阻擋敵軍並彈刺傷害與減速",
		"wood": 20,
		"ore": 15,
		"max_hp": 240.0,
		"damage": 14.0,
		"range": 105.0,
		"cooldown": 0.8,
		"aoe": 105.0,
		"sprite_path": "res://assets/sprites_anim/tower_spikes_icon.png",
		"sheet_path": "res://assets/sprites_anim/tower_spikes_sheet.png",
		"color": Color(0.78, 0.72, 0.35),
	},
	"totem": {
		"id": "totem",
		"name_zh": "醫療無人機站",
		"desc_zh": "派出無人機治療周圍友軍並提升攻速",
		"wood": 25,
		"ore": 30,
		"max_hp": 115.0,
		"damage": 18.0,
		"range": 320.0,
		"cooldown": 2.2,
		"aoe": 320.0,
		"sprite_path": "res://assets/sprites_anim/tower_drone_icon.png",
		"sheet_path": "res://assets/sprites_anim/tower_drone_sheet.png",
		"color": Color(0.25, 0.92, 0.72),
	},
}

const WAVES: Array = [
	{"round": 1,  "boss": "dilophosaurus",      "minions": ["dilophosaurus"], "count": 7,  "interval": 1.8, "hp_mult": 0.75, "boss_hp": 260,  "wood_nodes": 3, "ore_nodes": 2},
	{"round": 2,  "boss": "pachycephalosaurus", "minions": ["dilophosaurus", "pachycephalosaurus"], "count": 9, "interval": 1.6, "hp_mult": 0.85, "boss_hp": 360,  "wood_nodes": 3, "ore_nodes": 2},
	{"round": 3,  "boss": "brachiosaurus",      "minions": ["pachycephalosaurus", "brachiosaurus"], "count": 11, "interval": 1.5, "hp_mult": 0.95, "boss_hp": 500, "wood_nodes": 3, "ore_nodes": 3},
	{"round": 4,  "boss": "triceratops",        "minions": ["dilophosaurus", "triceratops"], "count": 13, "interval": 1.4, "hp_mult": 1.05, "boss_hp": 640, "wood_nodes": 3, "ore_nodes": 3},
	{"round": 5,  "boss": "stegosaurus",        "minions": ["triceratops", "stegosaurus"], "count": 15, "interval": 1.3, "hp_mult": 1.15, "boss_hp": 720, "wood_nodes": 4, "ore_nodes": 3},
	{"round": 6,  "boss": "pteranodon",         "minions": ["pteranodon", "stegosaurus"], "count": 17, "interval": 1.25, "hp_mult": 1.25, "boss_hp": 840, "wood_nodes": 4, "ore_nodes": 3},
	{"round": 7,  "boss": "ankylosaurus",       "minions": ["pteranodon", "ankylosaurus"], "count": 19, "interval": 1.15, "hp_mult": 1.35, "boss_hp": 1020, "wood_nodes": 4, "ore_nodes": 4},
	{"round": 8,  "boss": "parasaurolophus",    "minions": ["ankylosaurus", "parasaurolophus"], "count": 21, "interval": 1.1, "hp_mult": 1.45, "boss_hp": 1180, "wood_nodes": 4, "ore_nodes": 4},
	{"round": 9,  "boss": "spinosaurus",        "minions": ["dilophosaurus", "spinosaurus"], "count": 24, "interval": 1.0, "hp_mult": 1.6, "boss_hp": 1400, "wood_nodes": 4, "ore_nodes": 4},
	{"round": 10, "boss": "tyrannosaurus",      "minions": ["spinosaurus", "ankylosaurus", "pteranodon"], "count": 28, "interval": 0.9, "hp_mult": 1.8, "boss_hp": 1880, "wood_nodes": 5, "ore_nodes": 4},
]

const ROUND_THEMES: Array = [
	{"name_zh": "新竹火車站 · 站前破碎大道", "biome": "station", "core": "res://assets/sprites_25d/homeland_core.png", "map": "res://assets/maps/map_city_rail.jpg"},
	{"name_zh": "東門城 · 迎曦門古石廣場", "biome": "eastgate", "core": "res://assets/sprites_25d/landmark_furnace.png", "map": "res://assets/maps/map_city_rail.jpg"},
	{"name_zh": "竹科遺址 · 荒廢晶圓大道", "biome": "sciencepark", "core": "res://assets/sprites_25d/landmark_workbench.png", "map": "res://assets/maps/map_sciencepark.jpg"},
	{"name_zh": "清大成功湖 · 翠綠湖畔林地", "biome": "lake", "core": "res://assets/sprites_25d/landmark_watertower.png", "map": "res://assets/maps/map_lake_harbor.jpg"},
	{"name_zh": "南寮漁港 · 海岸沙洲防線", "biome": "harbor", "core": "res://assets/sprites_25d/landmark_shelter.png", "map": "res://assets/maps/map_lake_harbor.jpg"},
	{"name_zh": "十八尖山 · 原始叢林營火", "biome": "mountain", "core": "res://assets/sprites_25d/landmark_campfire.png", "map": "res://assets/maps/map_jungle_ruins.jpg"},
	{"name_zh": "新竹動物園 · 古龍蛋孵化區", "biome": "zoo", "core": "res://assets/sprites_25d/landmark_eggnest.png", "map": "res://assets/maps/map_jungle_ruins.jpg"},
	{"name_zh": "城隍廟古街 · 苔蘚石板道", "biome": "temple", "core": "res://assets/sprites_25d/landmark_furnace.png", "map": "res://assets/maps/map_city_rail.jpg"},
	{"name_zh": "頭前溪鐵橋 · 斷裂軌道區", "biome": "railway", "core": "res://assets/sprites_25d/homeland_core.png", "map": "res://assets/maps/map_city_rail.jpg"},
	{"name_zh": "新竹龍族聖殿 · 終極決戰", "biome": "sanctuary", "core": "res://assets/sprites_25d/homeland_core.png", "map": "res://assets/maps/map_sciencepark.jpg"},
]

static func iso_to_screen(grid_pos: Vector2) -> Vector2:
	var sx: float = ISO_ORIGIN.x + (grid_pos.x - grid_pos.y) * (ISO_TILE_W * 0.5)
	var sy: float = ISO_ORIGIN.y + (grid_pos.x + grid_pos.y) * (ISO_TILE_H * 0.5)
	return Vector2(sx, sy)

static func screen_to_iso(screen_pos: Vector2) -> Vector2:
	var dx: float = screen_pos.x - ISO_ORIGIN.x
	var dy: float = screen_pos.y - ISO_ORIGIN.y
	var gx: float = (dx / (ISO_TILE_W * 0.5) + dy / (ISO_TILE_H * 0.5)) * 0.5
	var gy: float = (dy / (ISO_TILE_H * 0.5) - dx / (ISO_TILE_W * 0.5)) * 0.5
	return Vector2(gx, gy)

static func cell_to_world(cell: Vector2i) -> Vector2:
	return iso_to_screen(Vector2(cell.x, cell.y))

static func world_to_cell(pos: Vector2) -> Vector2i:
	var g: Vector2 = screen_to_iso(pos)
	return Vector2i(roundi(g.x), roundi(g.y))

static func is_valid_cell(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < GRID_SIZE and cell.y >= 0 and cell.y < GRID_SIZE

const STAGES: Array = [
	{
		"num": 1, "name_zh": "新竹都城隍廟廢墟廣場", "area_zh": "新竹市區",
		"desc_zh": "【純單人首戰】守衛左上角城隍廟門，於中央十字路口佈陣抵禦三路來襲！",
		"map_path": "res://assets/maps/stage01_chenghuang.jpg",
		"overworld_pos": Vector2(0.368, 0.503),
		"core_cell": Vector2i(4, 11),
		"core_cells": [Vector2i(4, 10), Vector2i(4, 11), Vector2i(4, 12), Vector2i(5, 10), Vector2i(5, 11)],
		"spawn_cells": [Vector2i(20, 11), Vector2i(16, 20), Vector2i(8, 20)],
		"walkable_rects": [
			Rect2i(4, 10, 13, 6),   # Central crossroads + temple gate approach (x:4..16, y:10..15)
			Rect2i(15, 9, 6, 7),    # Road 1: Top-Right avenue (x:15..20, y:9..15)
			Rect2i(13, 15, 6, 6),   # Road 2: Bottom-Right avenue (x:13..18, y:15..20)
			Rect2i(6, 15, 7, 6),    # Road 3: Bottom-Left avenue (x:6..12, y:15..20)
		],
		"buildable_rect": Rect2i(7, 11, 7, 5), # x:7..13, y:11..15
		"solo_mode": true,
		"implemented": true,
		"recruit_dino": "dilophosaurus",
		"waves": [
			{"round": 1, "boss": "", "minions": ["dilophosaurus"], "count": 8, "interval": 1.50, "hp_mult": 0.88, "boss_hp": 0, "wood_nodes": 3, "ore_nodes": 2},
			{"round": 2, "boss": "", "minions": ["dilophosaurus", "pachycephalosaurus"], "count": 12, "interval": 1.30, "hp_mult": 1.05, "boss_hp": 0, "wood_nodes": 3, "ore_nodes": 3},
			{"round": 3, "boss": "dilophosaurus", "minions": ["dilophosaurus", "pachycephalosaurus"], "count": 14, "interval": 1.20, "hp_mult": 1.18, "boss_hp": 440, "wood_nodes": 4, "ore_nodes": 3},
		],
	},
	{
		"num": 2, "name_zh": "東門城（迎曦門）護城河遺跡", "area_zh": "新竹市區",
		"desc_zh": "【首次雙人協作】派遣收服夥伴守住石橋與十字路口，迎戰三路夾擊！",
		"map_path": "res://assets/maps/stage02_eastgate.jpg",
		"overworld_pos": Vector2(0.394, 0.543),
		"core_cell": Vector2i(5, 11),
		"core_cells": [Vector2i(4, 11), Vector2i(5, 10), Vector2i(5, 11), Vector2i(5, 12), Vector2i(6, 11)],
		"spawn_cells": [Vector2i(20, 11), Vector2i(16, 20), Vector2i(8, 20)],
		"walkable_rects": [
			Rect2i(4, 10, 13, 6),
			Rect2i(15, 9, 6, 7),
			Rect2i(13, 15, 6, 6),
			Rect2i(6, 15, 7, 6),
		],
		"buildable_rect": Rect2i(7, 11, 7, 5),
		"solo_mode": false,
		"implemented": true,
		"recruit_dino": "pachycephalosaurus",
		"waves": [
			{"round": 1, "boss": "", "minions": ["dilophosaurus", "pachycephalosaurus"], "count": 10, "interval": 1.38, "hp_mult": 1.02, "boss_hp": 0, "wood_nodes": 3, "ore_nodes": 2},
			{"round": 2, "boss": "", "minions": ["pachycephalosaurus", "triceratops"], "count": 13, "interval": 1.22, "hp_mult": 1.18, "boss_hp": 0, "wood_nodes": 3, "ore_nodes": 3},
			{"round": 3, "boss": "pachycephalosaurus", "minions": ["dilophosaurus", "pachycephalosaurus"], "count": 15, "interval": 1.12, "hp_mult": 1.30, "boss_hp": 580, "wood_nodes": 4, "ore_nodes": 3},
		],
	},
	{"num": 3, "name_zh": "新竹火車站＆站前圓環遺跡", "area_zh": "新竹市區", "overworld_pos": Vector2(0.432, 0.573), "implemented": false, "desc_zh": "巴洛克鐘樓車站與站前圓環開闊地形（即將開放）"},
	{"num": 4, "name_zh": "巨城 Big City 購物中心廢墟", "area_zh": "新竹市區", "overworld_pos": Vector2(0.433, 0.478), "implemented": false, "desc_zh": "圓頂球體建築與噴水池廣場多路進攻（即將開放）"},
	{"num": 5, "name_zh": "清大成功湖＆交大竹湖", "area_zh": "新竹東區", "overworld_pos": Vector2(0.506, 0.586), "implemented": false, "desc_zh": "雙校環湖步道與林蔭大道（即將開放）"},
	{"num": 6, "name_zh": "新竹科學園區（晶圓＆廠房）", "area_zh": "新竹東區", "overworld_pos": Vector2(0.601, 0.684), "implemented": false, "desc_zh": "科技荒土區與高防禦裝甲龍群（即將開放）"},
	{"num": 7, "name_zh": "頭前溪・興隆／經國大橋防線", "area_zh": "跨河防線", "overworld_pos": Vector2(0.616, 0.520), "implemented": false, "desc_zh": "斷裂跨河大橋狹長瓶頸戰場（即將開放）"},
	{"num": 8, "name_zh": "高鐵新竹站＆生醫園區廢墟", "area_zh": "竹北東區", "overworld_pos": Vector2(0.671, 0.402), "implemented": false, "desc_zh": "高架軌道與站前廣場立體戰（即將開放）"},
	{"num": 9, "name_zh": "竹北遠百＆縣政特區廣場", "area_zh": "竹北核心", "overworld_pos": Vector2(0.591, 0.314), "implemented": false, "desc_zh": "圓形土樓建築核心與多向路口（即將開放）"},
	{"num": 10, "name_zh": "竹北火車站＆新社舊街遺跡", "area_zh": "竹北西區", "overworld_pos": Vector2(0.502, 0.262), "implemented": false, "desc_zh": "老街巷弄轉角與鐵道平交道（即將開放）"},
	{"num": 11, "name_zh": "新月沙灣＆鳳山溪口防線", "area_zh": "竹北海岸", "overworld_pos": Vector2(0.273, 0.104), "implemented": false, "desc_zh": "開闊沙灘與傾倒風力發電機（即將開放）"},
	{"num": 12, "name_zh": "南寮漁港・魚鱗天梯（最終決戰）", "area_zh": "新竹海岸", "overworld_pos": Vector2(0.203, 0.262), "implemented": false, "desc_zh": "集結全軍夥伴的海陸最終總決戰（即將開放）"},
]

static func get_stage() -> Dictionary:
	return STAGES[clampi(current_stage_idx, 0, STAGES.size() - 1)]

static func get_core_cell() -> Vector2i:
	return get_stage().get("core_cell", CORE_CELL)

static func get_core_cells() -> Array[Vector2i]:
	var raw: Array = get_stage().get("core_cells", [get_core_cell()])
	var out: Array[Vector2i] = []
	for c in raw:
		if c is Vector2i:
			out.append(c)
	if out.is_empty():
		out.append(get_core_cell())
	return out

static func get_nearest_core_world(from_pos: Vector2) -> Vector2:
	var cells: Array[Vector2i] = get_core_cells()
	var best_pos: Vector2 = cell_to_world(cells[0])
	var best_d: float = from_pos.distance_squared_to(best_pos)
	for i in range(1, cells.size()):
		var p: Vector2 = cell_to_world(cells[i])
		var d: float = from_pos.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best_pos = p
	return best_pos

static func get_spawn_cells() -> Array[Vector2i]:
	var raw: Array = get_stage().get("spawn_cells", [Vector2i(20, 11), Vector2i(16, 20), Vector2i(8, 20)])
	var out: Array[Vector2i] = []
	for c in raw:
		if c is Vector2i:
			out.append(c)
	if out.is_empty():
		return [Vector2i(20, 11), Vector2i(16, 20), Vector2i(8, 20)]
	return out

static func is_walkable_cell(cell: Vector2i) -> bool:
	if not is_valid_cell(cell):
		return false
	if get_core_cells().has(cell):
		return true
	var rects: Array = get_stage().get("walkable_rects", [])
	if not rects.is_empty():
		for r in rects:
			if r is Rect2i and (r as Rect2i).has_point(cell):
				return true
		return false
	# Fallback default crossroads layout
	if cell.x >= 4 and cell.x <= 16 and cell.y >= 10 and cell.y <= 15:
		return true
	if cell.x >= 15 and cell.y >= 9 and cell.y <= 15:
		return true
	if cell.x >= 13 and cell.x <= 18 and cell.y >= 15 and cell.y <= 20:
		return true
	if cell.x >= 6 and cell.x <= 12 and cell.y >= 15 and cell.y <= 20:
		return true
	return false

static func is_buildable_cell(cell: Vector2i) -> bool:
	if not is_walkable_cell(cell) or get_core_cells().has(cell):
		return false
	var brect = get_stage().get("buildable_rect", Rect2i(7, 11, 7, 5))
	if brect is Rect2i:
		return (brect as Rect2i).has_point(cell)
	return cell.x >= 7 and cell.x <= 13 and cell.y >= 11 and cell.y <= 15
