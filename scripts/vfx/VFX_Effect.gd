extends Node2D
class_name VFXEffect

## Reusable, engine-decoupled combat VFX playback controller.
## Supports multi-stage spell choreography (magic seal buildup -> delayed particle eruption -> fade).

signal finished(effect: Node2D)

@export var effect_id: String = "VFX_Hit_Spark"
@export var duration: float = 0.34
@export var base_radius: float = 48.0
@export var default_tint: Color = Color.WHITE
@export var random_rotation: bool = false
@export var isometric_ring_squash: float = 0.55
@export var particle_delay_ratio: float = 0.0

var pooled: bool = false
var elapsed: float = 0.0
var is_playing: bool = false
var _particles_fired: bool = false

@onready var main_sprite: Sprite2D = get_node_or_null("MainSprite")
@onready var ring_sprite: Sprite2D = get_node_or_null("RingSprite")
@onready var dome_sprite: Sprite2D = get_node_or_null("DomeSprite")
@onready var particles: GPUParticles2D = get_node_or_null("Particles")
@onready var audio_player: AudioStreamPlayer = get_node_or_null("SfxPlayer")

func _bind_nodes() -> void:
	if main_sprite == null:
		main_sprite = get_node_or_null("MainSprite")
	if ring_sprite == null:
		ring_sprite = get_node_or_null("RingSprite")
		if ring_sprite and ring_sprite.material is ShaderMaterial:
			ring_sprite.material = ring_sprite.material.duplicate()
	if dome_sprite == null:
		dome_sprite = get_node_or_null("DomeSprite")
		if dome_sprite and dome_sprite.material is ShaderMaterial:
			dome_sprite.material = dome_sprite.material.duplicate()
	if particles == null:
		particles = get_node_or_null("Particles")
	if audio_player == null:
		audio_player = get_node_or_null("SfxPlayer")

func _ready() -> void:
	_bind_nodes()
	if not is_playing:
		set_process(false)

func play_effect(tint: Color = Color(-1.0, -1.0, -1.0, -1.0), target_radius: float = -1.0, play_sound: bool = false) -> void:
	_bind_nodes()
	elapsed = 0.0
	is_playing = true
	_particles_fired = false
	visible = true
	modulate = default_tint if tint.a < 0.0 else tint

	var rad: float = target_radius if target_radius > 0.0 else base_radius
	var s: float = clampf(rad / maxf(1.0, base_radius), 0.38, 3.6)
	scale = Vector2(s, s)

	if main_sprite:
		main_sprite.frame = 0
		if random_rotation:
			main_sprite.rotation = randf_range(-0.45, 0.45)

	if ring_sprite:
		ring_sprite.scale = Vector2(1.0, isometric_ring_squash)
		if ring_sprite.material is ShaderMaterial:
			(ring_sprite.material as ShaderMaterial).set_shader_parameter("progress", 0.0)

	if dome_sprite and dome_sprite.material is ShaderMaterial:
		(dome_sprite.material as ShaderMaterial).set_shader_parameter("progress", 0.0)

	if particles:
		particles.emitting = false
		if particle_delay_ratio <= 0.001:
			_particles_fired = true
			particles.restart()

	if play_sound and audio_player and audio_player.is_inside_tree() and audio_player.stream != null:
		audio_player.pitch_scale = randf_range(0.95, 1.05)
		audio_player.play()

	set_process(true)

func reset_for_pool() -> void:
	is_playing = false
	_particles_fired = false
	visible = false
	set_process(false)
	if particles:
		particles.emitting = false

func _process(delta: float) -> void:
	if not is_playing:
		return
	elapsed += delta
	var t: float = clampf(elapsed / maxf(0.05, duration), 0.0, 1.0)

	if not _particles_fired and particles and t >= particle_delay_ratio:
		_particles_fired = true
		particles.restart()

	if main_sprite and main_sprite.hframes > 1:
		var total_frames: int = main_sprite.hframes * main_sprite.vframes
		main_sprite.frame = clampi(int(t * float(total_frames)), 0, total_frames - 1)

	if ring_sprite and ring_sprite.material is ShaderMaterial:
		(ring_sprite.material as ShaderMaterial).set_shader_parameter("progress", t)

	if dome_sprite and dome_sprite.material is ShaderMaterial:
		(dome_sprite.material as ShaderMaterial).set_shader_parameter("progress", t)

	if elapsed >= duration:
		is_playing = false
		set_process(false)
		finished.emit(self)
		if pooled:
			visible = false
		else:
			queue_free()
