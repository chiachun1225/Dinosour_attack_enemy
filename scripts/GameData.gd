extends Node

## Central 2.5D isometric game data, 11 Q-version dinosaurs (from Drive Field Guide),
## 4 fixed weapons, and 10 wave configurations.

const GRID_SIZE: int = 13
const CORE_CELL: Vector2i = Vector2i(6, 6)
const BUILD_RADIUS: int = 3

const ISO_TILE_W: float = 68.0
const ISO_TILE_H: float = 34.0
const ISO_ORIGIN: Vector2 = Vector2(640.0, 155.0)

const INITIAL_WOOD: int = 140
const INITIAL_ORE: int = 90
const CORE_MAX_HP: float = 1000.0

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
		"trait_zh": "敏銳採集：移動極快，採集與搬運效率提升",
		"skill_zh": "疾風衝刺 (Space)：短暫爆發移速並加速採集",
		"sprite_path": "res://assets/sprites_25d/velociraptor.png",
		"color": Color(0.32, 0.85, 0.72),
		"max_hp": 190.0,
		"attack": 18.0,
		"attack_range": 58.0,
		"attack_cd": 0.65,
		"speed": 230.0,
		"skill_cd": 3.5,
		"is_ranged": false,
		"is_starter": true,
	},
	"pachycephalosaurus": {
		"id": "pachycephalosaurus",
		"name_zh": "厚頭龍",
		"role_zh": "第1關頭目 · 鐵頭擊退守衛",
		"trait_zh": "硬頭反震：攻擊將敵人向後擊退",
		"skill_zh": "鐵頭衝撞：對前方範圍敵人造成重擊並暈眩 1.5 秒",
		"sprite_path": "res://assets/sprites_25d/pachycephalosaurus.png",
		"color": Color(0.88, 0.62, 0.35),
		"max_hp": 260.0,
		"attack": 22.0,
		"attack_range": 66.0,
		"attack_cd": 1.0,
		"speed": 90.0,
		"skill_cd": 5.5,
		"is_ranged": false,
		"is_starter": false,
	},
	"maiasaura": {
		"id": "maiasaura",
		"name_zh": "慈母龍",
		"role_zh": "第2關頭目 · 溫柔守護治療",
		"trait_zh": "育雛守護：定期治療鄰近恐龍與修復建築",
		"skill_zh": "溫暖巢歌：回復大範圍友方單位並為家園回血",
		"sprite_path": "res://assets/sprites_25d/maiasaura.png",
		"color": Color(0.95, 0.72, 0.42),
		"max_hp": 300.0,
		"attack": 18.0,
		"attack_range": 175.0,
		"attack_cd": 1.15,
		"speed": 85.0,
		"skill_cd": 6.0,
		"is_ranged": true,
		"is_starter": false,
	},
	"therizinosaurus": {
		"id": "therizinosaurus",
		"name_zh": "鐮刀龍",
		"role_zh": "第3關頭目 · 長爪撕裂戰士",
		"trait_zh": "草帽利爪：普攻附帶 3 秒流血/毒素傷害",
		"skill_zh": "鐮爪連斬：對前方範圍敵軍造成多段切割與緩速",
		"sprite_path": "res://assets/sprites_25d/therizinosaurus.png",
		"color": Color(0.82, 0.72, 0.32),
		"max_hp": 340.0,
		"attack": 30.0,
		"attack_range": 78.0,
		"attack_cd": 0.9,
		"speed": 92.0,
		"skill_cd": 5.0,
		"is_ranged": false,
		"is_starter": false,
	},
	"triceratops": {
		"id": "triceratops",
		"name_zh": "三角龍",
		"role_zh": "第4關頭目 · 重裝盾角坦克",
		"trait_zh": "堅實盾角：減免 30% 所受傷害",
		"skill_zh": "守護咆哮：為周圍友軍與武器提供減傷護盾",
		"sprite_path": "res://assets/sprites_25d/triceratops.png",
		"color": Color(0.42, 0.78, 0.48),
		"max_hp": 540.0,
		"attack": 25.0,
		"attack_range": 70.0,
		"attack_cd": 1.25,
		"speed": 72.0,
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
		"sprite_path": "res://assets/sprites_25d/stegosaurus.png",
		"color": Color(0.75, 0.62, 0.32),
		"max_hp": 480.0,
		"attack": 32.0,
		"attack_range": 85.0,
		"attack_cd": 1.15,
		"speed": 75.0,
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
		"sprite_path": "res://assets/sprites_25d/pteranodon.png",
		"color": Color(0.78, 0.55, 0.85),
		"max_hp": 260.0,
		"attack": 28.0,
		"attack_range": 270.0,
		"attack_cd": 0.75,
		"speed": 135.0,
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
		"sprite_path": "res://assets/sprites_25d/ankylosaurus.png",
		"color": Color(0.68, 0.55, 0.38),
		"max_hp": 680.0,
		"attack": 34.0,
		"attack_range": 75.0,
		"attack_cd": 1.3,
		"speed": 65.0,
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
		"sprite_path": "res://assets/sprites_25d/parasaurolophus.png",
		"color": Color(0.95, 0.82, 0.45),
		"max_hp": 380.0,
		"attack": 22.0,
		"attack_range": 195.0,
		"attack_cd": 1.15,
		"speed": 90.0,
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
		"sprite_path": "res://assets/sprites_25d/spinosaurus.png",
		"color": Color(0.25, 0.78, 0.85),
		"max_hp": 540.0,
		"attack": 46.0,
		"attack_range": 90.0,
		"attack_cd": 0.85,
		"speed": 98.0,
		"skill_cd": 5.0,
		"is_ranged": false,
		"is_starter": false,
	},
	"tyrannosaurus": {
		"id": "tyrannosaurus",
		"name_zh": "暴龍",
		"role_zh": "第10關終極頭目 · 霸主",
		"trait_zh": "霸王威壓：周圍敵人移速與攻擊力下降 20%",
		"skill_zh": "毀滅咬擊：毀滅性範圍咬擊並震懾敵人",
		"sprite_path": "res://assets/sprites_25d/tyrannosaurus.png",
		"color": Color(0.92, 0.35, 0.28),
		"max_hp": 880.0,
		"attack": 65.0,
		"attack_range": 105.0,
		"attack_cd": 0.95,
		"speed": 88.0,
		"skill_cd": 6.5,
		"is_ranged": false,
		"is_starter": false,
	},
}

const TOWERS: Dictionary = {
	"crossbow": {
		"id": "crossbow",
		"name_zh": "速射弩砲",
		"desc_zh": "單體高頻遠程射擊，性價比高",
		"wood": 30,
		"ore": 10,
		"max_hp": 220.0,
		"damage": 22.0,
		"range": 230.0,
		"cooldown": 0.65,
		"aoe": 0.0,
		"sprite_path": "res://assets/sprites_25d/tower_crossbow.png",
		"color": Color(0.75, 0.55, 0.30),
	},
	"catapult": {
		"id": "catapult",
		"name_zh": "範圍投石砲",
		"desc_zh": "投擲巨石造成大範圍濺射傷害",
		"wood": 40,
		"ore": 35,
		"max_hp": 260.0,
		"damage": 52.0,
		"range": 260.0,
		"cooldown": 2.0,
		"aoe": 85.0,
		"sprite_path": "res://assets/sprites_25d/tower_catapult.png",
		"color": Color(0.55, 0.58, 0.65),
	},
	"barricade": {
		"id": "barricade",
		"name_zh": "尖刺路障",
		"desc_zh": "高血量阻擋敵人並反彈近戰傷害、減速",
		"wood": 20,
		"ore": 15,
		"max_hp": 520.0,
		"damage": 14.0,
		"range": 55.0,
		"cooldown": 0.8,
		"aoe": 55.0,
		"sprite_path": "res://assets/sprites_25d/tower_barricade.png",
		"color": Color(0.55, 0.35, 0.22),
	},
	"totem": {
		"id": "totem",
		"name_zh": "輔助圖騰",
		"desc_zh": "定期治療周圍恐龍與建築並提升攻速",
		"wood": 25,
		"ore": 30,
		"max_hp": 240.0,
		"damage": 18.0,
		"range": 175.0,
		"cooldown": 2.2,
		"aoe": 175.0,
		"sprite_path": "res://assets/sprites_25d/tower_totem.png",
		"color": Color(0.25, 0.88, 0.72),
	},
}

const WAVES: Array = [
	{"round": 1,  "boss": "pachycephalosaurus", "minions": ["pachycephalosaurus"], "count": 7,  "interval": 1.8, "hp_mult": 0.75, "boss_hp": 260,  "wood_nodes": 3, "ore_nodes": 2},
	{"round": 2,  "boss": "maiasaura",          "minions": ["pachycephalosaurus", "maiasaura"], "count": 9, "interval": 1.6, "hp_mult": 0.85, "boss_hp": 360,  "wood_nodes": 3, "ore_nodes": 2},
	{"round": 3,  "boss": "therizinosaurus",    "minions": ["maiasaura", "therizinosaurus"], "count": 11, "interval": 1.5, "hp_mult": 0.95, "boss_hp": 500, "wood_nodes": 3, "ore_nodes": 3},
	{"round": 4,  "boss": "triceratops",        "minions": ["therizinosaurus", "triceratops"], "count": 13, "interval": 1.4, "hp_mult": 1.05, "boss_hp": 640, "wood_nodes": 3, "ore_nodes": 3},
	{"round": 5,  "boss": "stegosaurus",        "minions": ["triceratops", "stegosaurus"], "count": 15, "interval": 1.3, "hp_mult": 1.15, "boss_hp": 720, "wood_nodes": 4, "ore_nodes": 3},
	{"round": 6,  "boss": "pteranodon",         "minions": ["pteranodon", "stegosaurus"], "count": 17, "interval": 1.25, "hp_mult": 1.25, "boss_hp": 840, "wood_nodes": 4, "ore_nodes": 3},
	{"round": 7,  "boss": "ankylosaurus",       "minions": ["pteranodon", "ankylosaurus"], "count": 19, "interval": 1.15, "hp_mult": 1.35, "boss_hp": 1020, "wood_nodes": 4, "ore_nodes": 4},
	{"round": 8,  "boss": "parasaurolophus",    "minions": ["ankylosaurus", "parasaurolophus"], "count": 21, "interval": 1.1, "hp_mult": 1.45, "boss_hp": 1180, "wood_nodes": 4, "ore_nodes": 4},
	{"round": 9,  "boss": "spinosaurus",        "minions": ["therizinosaurus", "spinosaurus"], "count": 24, "interval": 1.0, "hp_mult": 1.6, "boss_hp": 1400, "wood_nodes": 4, "ore_nodes": 4},
	{"round": 10, "boss": "tyrannosaurus",      "minions": ["spinosaurus", "ankylosaurus", "pteranodon"], "count": 28, "interval": 0.9, "hp_mult": 1.8, "boss_hp": 1880, "wood_nodes": 5, "ore_nodes": 4},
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

static func is_buildable_cell(cell: Vector2i) -> bool:
	if not is_valid_cell(cell) or cell == CORE_CELL:
		return false
	var dx: int = absi(cell.x - CORE_CELL.x)
	var dy: int = absi(cell.y - CORE_CELL.y)
	return dx <= BUILD_RADIUS and dy <= BUILD_RADIUS
