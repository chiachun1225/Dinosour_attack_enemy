extends Node2D
class_name VFXPool

## Portable object-pool manager for scenes/vfx/*.tscn.
## Keeps zero references to stage data, character stats, or external game scripts.

const SCENE_PATHS: Dictionary = {
	"VFX_Hit_Spark": "res://scenes/vfx/VFX_Hit_Spark.tscn",
	"VFX_Explosion_Medium": "res://scenes/vfx/VFX_Explosion_Medium.tscn",
	"VFX_AOE_Ring": "res://scenes/vfx/VFX_AOE_Ring.tscn",
	"VFX_Loot_Pickup": "res://scenes/vfx/VFX_Loot_Pickup.tscn",
}

var _packed_cache: Dictionary = {}
var _available: Dictionary = {}
var _initialized: bool = false

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	for id in SCENE_PATHS.keys():
		_packed_cache[id] = load(SCENE_PATHS[id])
		_available[id] = []
		_prewarm(id, 3)

func _prewarm(effect_id: String, count: int) -> void:
	var packed: PackedScene = _packed_cache.get(effect_id)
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

func spawn(effect_id: String, world_pos: Vector2, tint: Color = Color.WHITE, radius: float = -1.0, play_sound: bool = false) -> Node2D:
	_ensure_initialized()
	var id: String = effect_id if _packed_cache.has(effect_id) else "VFX_Hit_Spark"
	var pool_list: Array = _available[id]
	var inst: Node2D
	if pool_list.is_empty():
		inst = _create_instance(id, _packed_cache[id])
	else:
		inst = pool_list.pop_back()
	inst.position = to_local(world_pos)
	inst.call("play_effect", tint, radius, play_sound)
	return inst

func _on_effect_finished(inst: Node2D, effect_id: String) -> void:
	if is_instance_valid(inst) and _available.has(effect_id):
		inst.call("reset_for_pool")
		_available[effect_id].append(inst)
