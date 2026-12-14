extends RefCounted
class_name SaveManager

## Persistent progress storage using Godot ConfigFile (user://save.cfg).
## Automatically persists to IndexedDB on Godot 4 Web (HTML5) exports.

const SAVE_PATH: String = "user://dino_homeland_save.cfg"

static func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	var saved_diff: String = str(cfg.get_value("progress", "difficulty_mode", "normal"))
	if GameData.DIFFICULTIES.has(saved_diff):
		GameData.difficulty_mode = saved_diff
	for mode in ["normal", "hard"]:
		var u: int = int(cfg.get_value("unlocked", mode, 0))
		GameData.unlocked_by_diff[mode] = clampi(u, 0, GameData.STAGES.size() - 1)
		var cleared_arr: Array = cfg.get_value("cleared", mode, [])
		var d: Dictionary = {}
		for idx in cleared_arr:
			d[int(idx)] = true
		GameData.cleared_stages[mode] = d

static func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "difficulty_mode", GameData.difficulty_mode)
	for mode in ["normal", "hard"]:
		cfg.set_value("unlocked", mode, int(GameData.unlocked_by_diff.get(mode, 0)))
		var d: Dictionary = GameData.cleared_stages.get(mode, {})
		var arr: Array[int] = []
		for k in d.keys():
			if bool(d[k]):
				arr.append(int(k))
		arr.sort()
		cfg.set_value("cleared", mode, arr)
	cfg.save(SAVE_PATH)
