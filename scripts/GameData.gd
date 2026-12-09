extends Node

## Central game data, constants, 11 dinosaur definitions, 4 tower types, and 10 wave configs.

const GRID_COLS: int = 15
const GRID_ROWS: int = 11
const CELL_SIZE: int = 56
const ARENA_ORIGIN: Vector2 = Vector2(220, 62)

# Central Homeland Core occupies the center cell (7, 5)
const CORE_CELL: Vector2i = Vector2i(7, 5)
# Buildable zone is within 4 cells of the core (excluding the core itself)
const BUILD_RADIUS: int = 4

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
		"role_zh": "最初恐龍 · 高速採集與游擊",
		"trait_zh": "敏銳採集：移動極快，採集與搬運效率提升",
		"skill_zh": "疾風衝刺 (Space)：短暫爆發移速並立即吸取周圍素材",
		"sprite_path": "res://assets/sprites/velociraptor.png",
		"color": Color(0.25, 0.85, 0.65),
		"max_hp": 180.0,
		"attack": 18.0,
		"attack_range": 55.0,
		"attack_cd": 0.65,
		"speed": 235.0,
		"skill_cd": 3.5,
		"is_ranged": false,
		"is_starter": true,
	},
	"dilophosaurus": {
		"id": "dilophosaurus",
		"name_zh": "雙脊龍",
		"role_zh": "第1關頭目 · 遠程毒液射手",
		"trait_zh": "腐蝕毒液：普攻附帶 3 秒持續中毒傷害",
		"skill_zh": "毒霧噴吐：對目標周圍造成範圍毒素傷害與緩速",
		"sprite_path": "res://assets/sprites/dilophosaurus.png",
		"color": Color(0.72, 0.35, 0.88),
		"max_hp": 220.0,
		"attack": 20.0,
		"attack_range": 220.0,
		"attack_cd": 1.1,
		"speed": 95.0,
		"skill_cd": 5.0,
		"is_ranged": true,
		"is_starter": false,
	},
	"pachycephalosaurus": {
		"id": "pachycephalosaurus",
		"name_zh": "腫頭龍",
		"role_zh": "第2關頭目 · 近戰擊退守衛",
		"trait_zh": "硬頭反震：攻擊將敵人向後擊退",
		"skill_zh": "鐵頭衝撞：對前方範圍造成重擊並暈眩 1.5 秒",
		"sprite_path": "res://assets/sprites/pachycephalosaurus.png",
		"color": Color(0.92, 0.58, 0.22),
		"max_hp": 340.0,
		"attack": 28.0,
		"attack_range": 68.0,
		"attack_cd": 1.0,
		"speed": 90.0,
		"skill_cd": 6.0,
		"is_ranged": false,
		"is_starter": false,
	},
	"triceratops": {
		"id": "triceratops",
		"name_zh": "三角龍",
		"role_zh": "第3關頭目 · 重裝盾衛",
		"trait_zh": "堅實盾角：減免 30% 所受傷害",
		"skill_zh": "守護咆哮：為周圍友軍提供護盾與減傷光環",
		"sprite_path": "res://assets/sprites/triceratops.png",
		"color": Color(0.32, 0.62, 0.95),
		"max_hp": 520.0,
		"attack": 24.0,
		"attack_range": 70.0,
		"attack_cd": 1.25,
		"speed": 72.0,
		"skill_cd": 8.0,
		"is_ranged": false,
		"is_starter": false,
	},
	"stegosaurus": {
		"id": "stegosaurus",
		"name_zh": "劍龍",
		"role_zh": "第4關頭目 · 尾刺反傷守衛",
		"trait_zh": "背板反傷：受擊時反彈 25% 傷害給攻擊者",
		"skill_zh": "尾刺橫掃：對周圍 360° 敵人造成範圍傷害",
		"sprite_path": "res://assets/sprites/stegosaurus.png",
		"color": Color(0.28, 0.78, 0.36),
		"max_hp": 460.0,
		"attack": 30.0,
		"attack_range": 85.0,
		"attack_cd": 1.2,
		"speed": 75.0,
		"skill_cd": 5.5,
		"is_ranged": false,
		"is_starter": false,
	},
	"pteranodon": {
		"id": "pteranodon",
		"name_zh": "無齒翼龍",
		"role_zh": "第5關頭目 · 超遠程空襲",
		"trait_zh": "高空視野：極遠射程與高攻速",
		"skill_zh": "俯衝箭雨：對遠處目標區域發動多段暴擊空襲",
		"sprite_path": "res://assets/sprites/pteranodon.png",
		"color": Color(0.95, 0.35, 0.35),
		"max_hp": 250.0,
		"attack": 26.0,
		"attack_range": 290.0,
		"attack_cd": 0.75,
		"speed": 135.0,
		"skill_cd": 6.0,
		"is_ranged": true,
		"is_starter": false,
	},
	"ankylosaurus": {
		"id": "ankylosaurus",
		"name_zh": "甲龍",
		"role_zh": "第6關頭目 · 控場重錘坦",
		"trait_zh": "重甲壁壘：極高血量與 40% 物理減傷",
		"skill_zh": "地震重錘：震暈周圍大範圍敵人 2 秒",
		"sprite_path": "res://assets/sprites/ankylosaurus.png",
		"color": Color(0.65, 0.52, 0.35),
		"max_hp": 650.0,
		"attack": 32.0,
		"attack_range": 75.0,
		"attack_cd": 1.35,
		"speed": 65.0,
		"skill_cd": 7.0,
		"is_ranged": false,
		"is_starter": false,
	},
	"spinosaurus": {
		"id": "spinosaurus",
		"name_zh": "棘龍",
		"role_zh": "第7關頭目 · 狂暴撕裂戰士",
		"trait_zh": "狂暴背帆：生命低於 50% 時攻速與傷害 +35%",
		"skill_zh": "撕裂狂爪：連續爆發三次高傷範圍爪擊",
		"sprite_path": "res://assets/sprites/spinosaurus.png",
		"color": Color(0.18, 0.75, 0.88),
		"max_hp": 480.0,
		"attack": 42.0,
		"attack_range": 90.0,
		"attack_cd": 0.9,
		"speed": 95.0,
		"skill_cd": 5.0,
		"is_ranged": false,
		"is_starter": false,
	},
	"parasaurolophus": {
		"id": "parasaurolophus",
		"name_zh": "副櫛龍",
		"role_zh": "第8關頭目 · 戰場治療輔助",
		"trait_zh": "共鳴鼓舞：周圍友軍與武器攻速提升 18%",
		"skill_zh": "治癒號角：治療大範圍友方恐龍並微幅修復家園核心",
		"sprite_path": "res://assets/sprites/parasaurolophus.png",
		"color": Color(0.42, 0.92, 0.68),
		"max_hp": 360.0,
		"attack": 18.0,
		"attack_range": 195.0,
		"attack_cd": 1.2,
		"speed": 90.0,
		"skill_cd": 6.0,
		"is_ranged": true,
		"is_starter": false,
	},
	"carnotaurus": {
		"id": "carnotaurus",
		"name_zh": "牛龍",
		"role_zh": "第9關頭目 · 獵殺處決者",
		"trait_zh": "獵殺本能：對殘血敵人造成 +40% 處決傷害",
		"skill_zh": "烈焰衝擊：發射炙熱衝擊波貫穿並灼燒敵群",
		"sprite_path": "res://assets/sprites/carnotaurus.png",
		"color": Color(0.92, 0.22, 0.28),
		"max_hp": 540.0,
		"attack": 48.0,
		"attack_range": 150.0,
		"attack_cd": 0.85,
		"speed": 105.0,
		"skill_cd": 5.5,
		"is_ranged": true,
		"is_starter": false,
	},
	"tyrannosaurus": {
		"id": "tyrannosaurus",
		"name_zh": "暴龍",
		"role_zh": "第10關終極頭目 · 霸主",
		"trait_zh": "霸王威壓：周圍敵人移速與攻擊力下降 20%",
		"skill_zh": "毀滅咬擊：毀滅性範圍咬擊並震懾敵人",
		"sprite_path": "res://assets/sprites/tyrannosaurus.png",
		"color": Color(0.85, 0.15, 0.18),
		"max_hp": 850.0,
		"attack": 65.0,
		"attack_range": 110.0,
		"attack_cd": 1.0,
		"speed": 88.0,
		"skill_cd": 7.0,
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
		"range": 240.0,
		"cooldown": 0.65,
		"aoe": 0.0,
		"sprite_path": "res://assets/sprites/tower_crossbow.png",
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
		"range": 270.0,
		"cooldown": 2.0,
		"aoe": 85.0,
		"sprite_path": "res://assets/sprites/tower_catapult.png",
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
		"sprite_path": "res://assets/sprites/tower_barricade.png",
		"color": Color(0.55, 0.35, 0.22),
	},
	"totem": {
		"id": "totem",
		"name_zh": "輔助圖騰",
		"desc_zh": "定期治療周圍恐龍與建築並提升攻速",
		"wood": 25,
		"ore": 30,
		"max_hp": 240.0,
		"damage": 18.0, # heal amount
		"range": 175.0,
		"cooldown": 2.2,
		"aoe": 175.0,
		"sprite_path": "res://assets/sprites/tower_totem.png",
		"color": Color(0.25, 0.88, 0.72),
	},
}

const WAVES: Array = [
	{"round": 1,  "boss": "dilophosaurus",     "minions": ["dilophosaurus"], "count": 7,  "interval": 1.8, "hp_mult": 0.75, "boss_hp": 260,  "wood_nodes": 3, "ore_nodes": 2},
	{"round": 2,  "boss": "pachycephalosaurus","minions": ["dilophosaurus", "pachycephalosaurus"], "count": 9, "interval": 1.6, "hp_mult": 0.85, "boss_hp": 360,  "wood_nodes": 3, "ore_nodes": 2},
	{"round": 3,  "boss": "triceratops",       "minions": ["pachycephalosaurus", "triceratops"], "count": 11, "interval": 1.5, "hp_mult": 0.95, "boss_hp": 520, "wood_nodes": 3, "ore_nodes": 3},
	{"round": 4,  "boss": "stegosaurus",       "minions": ["dilophosaurus", "stegosaurus"], "count": 13, "interval": 1.4, "hp_mult": 1.05, "boss_hp": 620, "wood_nodes": 3, "ore_nodes": 3},
	{"round": 5,  "boss": "pteranodon",        "minions": ["pteranodon", "pachycephalosaurus"], "count": 15, "interval": 1.3, "hp_mult": 1.15, "boss_hp": 680, "wood_nodes": 4, "ore_nodes": 3},
	{"round": 6,  "boss": "ankylosaurus",      "minions": ["triceratops", "ankylosaurus"], "count": 17, "interval": 1.25, "hp_mult": 1.25, "boss_hp": 880, "wood_nodes": 4, "ore_nodes": 3},
	{"round": 7,  "boss": "spinosaurus",       "minions": ["pteranodon", "spinosaurus"], "count": 19, "interval": 1.15, "hp_mult": 1.35, "boss_hp": 1020, "wood_nodes": 4, "ore_nodes": 4},
	{"round": 8,  "boss": "parasaurolophus",   "minions": ["stegosaurus", "parasaurolophus"], "count": 21, "interval": 1.1, "hp_mult": 1.45, "boss_hp": 1150, "wood_nodes": 4, "ore_nodes": 4},
	{"round": 9,  "boss": "carnotaurus",       "minions": ["spinosaurus", "carnotaurus"], "count": 24, "interval": 1.0, "hp_mult": 1.6, "boss_hp": 1380, "wood_nodes": 4, "ore_nodes": 4},
	{"round": 10, "boss": "tyrannosaurus",     "minions": ["carnotaurus", "ankylosaurus", "pteranodon"], "count": 28, "interval": 0.9, "hp_mult": 1.8, "boss_hp": 1850, "wood_nodes": 5, "ore_nodes": 4},
]

static func cell_to_world(cell: Vector2i) -> Vector2:
	return ARENA_ORIGIN + Vector2(cell.x * CELL_SIZE + CELL_SIZE * 0.5, cell.y * CELL_SIZE + CELL_SIZE * 0.5)

static func world_to_cell(pos: Vector2) -> Vector2i:
	var local: Vector2 = pos - ARENA_ORIGIN
	return Vector2i(floori(local.x / CELL_SIZE), floori(local.y / CELL_SIZE))

static func is_valid_cell(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < GRID_COLS and cell.y >= 0 and cell.y < GRID_ROWS

static func is_buildable_cell(cell: Vector2i) -> bool:
	if not is_valid_cell(cell) or cell == CORE_CELL:
		return false
	var dx: int = absi(cell.x - CORE_CELL.x)
	var dy: int = absi(cell.y - CORE_CELL.y)
	return dx <= BUILD_RADIUS and dy <= BUILD_RADIUS
