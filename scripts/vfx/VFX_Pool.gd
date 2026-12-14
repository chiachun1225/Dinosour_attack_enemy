extends Node2D
class_name VFXPool

## Portable object-pool manager for scenes/vfx/*.tscn.
## Keeps zero references to stage data, character stats, or external game scripts.

const SCENE_PATHS: Dictionary = {
	# Core combat & loot VFX
	"VFX_Hit_Spark": "res://scenes/vfx/VFX_Hit_Spark.tscn",
	"VFX_Explosion_Medium": "res://scenes/vfx/VFX_Explosion_Medium.tscn",
	"VFX_AOE_Ring": "res://scenes/vfx/VFX_AOE_Ring.tscn",
	"VFX_Loot_Pickup": "res://scenes/vfx/VFX_Loot_Pickup.tscn",
	# Elemental & Holy Mage VFX pack (2nd-Job Fire/Poison, Ice/Lightning, Cleric)
	"VFX_Blink_Teleport": "res://scenes/vfx/VFX_Blink_Teleport.tscn",
	"VFX_Buff_Meditation": "res://scenes/vfx/VFX_Buff_Meditation.tscn",
	"VFX_Debuff_SlowSwirl": "res://scenes/vfx/VFX_Debuff_SlowSwirl.tscn",
	"VFX_Projectile_FlameArrow": "res://scenes/vfx/VFX_Projectile_FlameArrow.tscn",
	"VFX_Projectile_ToxicOrb": "res://scenes/vfx/VFX_Projectile_ToxicOrb.tscn",
	"VFX_Burst_IceSpike": "res://scenes/vfx/VFX_Burst_IceSpike.tscn",
	"VFX_Strike_Thunderbolt": "res://scenes/vfx/VFX_Strike_Thunderbolt.tscn",
	"VFX_Aura_HolyHeal": "res://scenes/vfx/VFX_Aura_HolyHeal.tscn",
	"VFX_Projectile_HolyArrow": "res://scenes/vfx/VFX_Projectile_HolyArrow.tscn",
	"VFX_Buff_AngelBless": "res://scenes/vfx/VFX_Buff_AngelBless.tscn",
	"VFX_Shield_HolyBarrier": "res://scenes/vfx/VFX_Shield_HolyBarrier.tscn",
}

const PREWARM_IDS: Array[String] = [
	"VFX_Hit_Spark",
	"VFX_Explosion_Medium",
	"VFX_AOE_Ring",
	"VFX_Loot_Pickup",
]

var _packed_cache: Dictionary = {}
var _available: Dictionary = {}
var _initialized: bool = false

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	for id in PREWARM_IDS:
		_ensure_packed(id)
		_prewarm(id, 3)

func warmup_gpu(world_pos: Vector2) -> void:
	_ensure_initialized()
	# Play 1 nearly-invisible pass of each core VFX during startup/intro
	# so WebGL compiles GPUParticles2D + ShaderMaterial pipelines before combat.
	for id in PREWARM_IDS:
		spawn(id, world_pos, Color(1.0, 1.0, 1.0, 0.01), 6.0, false)

func _ensure_packed(effect_id: String) -> PackedScene:
	if _packed_cache.has(effect_id):
		return _packed_cache[effect_id]
	if not SCENE_PATHS.has(effect_id):
		return null
	var packed: PackedScene = load(SCENE_PATHS[effect_id])
	_packed_cache[effect_id] = packed
	_available[effect_id] = []
	return packed

func _prewarm(effect_id: String, count: int) -> void:
	var packed: PackedScene = _ensure_packed(effect_id)
	if packed == null:
		return
	for _i in range(count):
		var inst := _create_instance(effect_id, packed)
		inst.reset_for_pool()
		_available[effect_id].append(inst)

func _create_instance(effect_id: String, packed: PackedScene) -> Node2D:
	var inst: Node2D = packed.instantiate()
	inst.set("pooled", true)
	add_child(inst)
	inst.connect("finished", Callable(self, "_on_effect_finished").bind(effect_id))
	return inst

func spawn(effect_id: String, world_pos: Vector2, tint: Color = Color(-1.0, -1.0, -1.0, -1.0), radius: float = -1.0, play_sound: bool = false) -> Node2D:
	_ensure_initialized()
	var id: String = effect_id if SCENE_PATHS.has(effect_id) else "VFX_Hit_Spark"
	var packed: PackedScene = _ensure_packed(id)
	var pool_list: Array = _available[id]
	var inst: Node2D
	if pool_list.is_empty():
		inst = _create_instance(id, packed)
	else:
		inst = pool_list.pop_back()
	inst.position = to_local(world_pos)
	inst.call("play_effect", tint, radius, play_sound)
	return inst

func _on_effect_finished(inst: Node2D, effect_id: String) -> void:
	if is_instance_valid(inst) and _available.has(effect_id):
		inst.call("reset_for_pool")
		_available[effect_id].append(inst)
