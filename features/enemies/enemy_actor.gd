extends CharacterBody2D
## Shared health, movement, status, and cleanup for ordinary enemies.

const EnemyDefinition = preload("res://data/definitions/enemy_definition.gd")
const EliteVariantDefinition = preload("res://data/definitions/elite_variant_definition.gd")
const Health = preload("res://features/combat/health.gd")
const Player = preload("res://features/player/player.gd")
const SlowStatus = preload("res://features/combat/slow_status.gd")
const Comfort = preload("res://features/presentation/comfort.gd")
const BodySilhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")

const HIT_TINT := Color(1.34, 1.14, 1.19)
const HIT_FLASH_SECONDS := 0.14
const DISSOLVE_TINT := Color("#eff2c6")
const ELITE_CAPTION_CLEARANCE := 14.0
const ELITE_CAPTION_SIZE := 16
const POSE_PERIOD_TICKS := 2

static var _next_pose_slot := 0

@export var definition: EnemyDefinition

@onready var health: Health = $Health
@onready var _visual: Node2D = $Visual
@onready var _body: Sprite2D = $Visual/Body
@onready var _shadow: Sprite2D = $Visual/Shadow

var target: Player
var projectile_parent: Node2D
var elite: EliteVariantDefinition
var grants_elite_chest := true

var _health_scale := 1.0
var _speed_scale := 1.0
var _damage_scale := 1.0
var _hit_flash: Tween
var _slow := SlowStatus.new()
var _death_fade := 0.0
var _elite_caption_y := -92.0
var _elite_title: Label
var _step_delta := 1.0 / 60.0
var _pose_slot := 0
var _pose_elapsed := 0.0


func configure_spawn(health_multiplier: float, speed_multiplier: float, damage_multiplier: float) -> void:
	_health_scale = maxf(0.01, health_multiplier)
	_speed_scale = maxf(0.01, speed_multiplier)
	_damage_scale = maxf(0.0, damage_multiplier)


func configure_elite(variant: EliteVariantDefinition) -> void:
	elite = variant


func _ready() -> void:
	var health_scale := elite.health_multiplier if elite != null else 1.0
	health.configure(roundi(definition.max_health * _health_scale * health_scale))
	if elite != null:
		_visual.scale *= elite.visual_scale
		if elite.body_texture != null:
			_body.texture = elite.body_texture
		var sprite := _visual.transform * _body.transform * _body.get_rect()
		_elite_caption_y = minf(_elite_caption_y, sprite.position.y - ELITE_CAPTION_CLEARANCE)
		_add_elite_title()
		queue_redraw()
	health.damaged.connect(_on_damaged)
	health.depleted.connect(_on_depleted)
	BodySilhouette.bind(self, _body)
	_pose_slot = _next_pose_slot
	_next_pose_slot = (_next_pose_slot + 1) % POSE_PERIOD_TICKS


func _physics_process(delta: float) -> void:
	_step_delta = delta
	if _slow.tick(delta):
		_update_slow_visual()
	# Stagger visual pose changes across the crowd. Movement and attacks still run every physics step.
	_pose_elapsed += delta
	if Engine.get_physics_frames() % POSE_PERIOD_TICKS == _pose_slot:
		var old := BodySilhouette.capture_pose(_body)
		_animate(_pose_elapsed)
		BodySilhouette.retain_clear_pose(self, _body, old)
		_pose_elapsed = 0.0
	if not valid_target():
		velocity = Vector2.ZERO
		return
	_step_ai(delta)


func _step_ai(_delta: float) -> void:
	pass


func _animate(_delta: float) -> void:
	pass


func valid_target() -> bool:
	return (
		is_instance_valid(target) and not target.is_queued_for_deletion()
		and is_instance_valid(target.health) and target.health.is_alive()
	)


func chase(offset: Vector2, stop_distance: float) -> Dictionary:
	_face(offset.x)
	if offset.length_squared() > stop_distance * stop_distance:
		velocity = offset.normalized() * effective_move_speed()
		return BodySilhouette.move_actor(self, _step_delta)
	velocity = Vector2.ZERO
	return {}


func _face(horizontal: float) -> void:
	if absf(horizontal) > 3.0 and _body.flip_h != (horizontal < 0.0):
		var old := BodySilhouette.capture_pose(_body)
		_body.flip_h = horizontal < 0.0
		BodySilhouette.retain_clear_pose(self, _body, old)


func contact_with_player(movement := {}) -> Dictionary:
	if not valid_target():
		return {}
	# Preserve the sweep witness when storing world position rounds the exact stop.
	if movement.get("actor") == target:
		return movement
	return BodySilhouette.overlap(self, target, true)


func damage_player() -> bool:
	var contact := contact_with_player()
	return not contact.is_empty() and _apply_player_hit(contact.position, &"melee")


func _apply_player_hit(point: Vector2, category: StringName) -> bool:
	if not valid_target() or not health.is_alive():
		return false
	return target.receive_damage(contact_damage(), {"source": self, "category": category, "position": point,
		"direction": global_position.direction_to(target.global_position), "contact_confirmed": true})


func contact_damage() -> int:
	var scale_factor := elite.damage_multiplier if elite != null else 1.0
	return roundi(definition.contact_damage * _damage_scale * scale_factor)


func xp_reward() -> int:
	var scale_factor := elite.xp_multiplier if elite != null else 1.0
	return roundi(definition.xp_reward * scale_factor)


func effective_move_speed() -> float:
	var scale_factor := elite.speed_multiplier if elite != null else 1.0
	return definition.move_speed * _speed_scale * scale_factor * _slow.multiplier


func apply_slow(ratio: float, duration: float, minimum_speed_ratio: float = 0.4) -> void:
	if health.is_alive():
		_slow.apply(ratio, duration, minimum_speed_ratio)
		_update_slow_visual()


func _update_slow_visual() -> void:
	var tint := Color("a9e7ff") if _slow.multiplier < 1.0 else Color.WHITE
	if _body.modulate != tint:
		_body.modulate = tint
		queue_redraw()


func _add_elite_title() -> void:
	var font := ThemeDB.fallback_font
	_elite_title = Label.new()
	_elite_title.name = "EliteTitle"
	_elite_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_elite_title.z_index = 2
	_elite_title.text = tr(elite.display_name)
	_elite_title.add_theme_font_override(&"font", font)
	_elite_title.add_theme_font_size_override(&"font_size", ELITE_CAPTION_SIZE)
	_elite_title.add_theme_color_override(&"font_color", elite.marker_color)
	_elite_title.add_theme_color_override(&"font_outline_color", Color("#354b45"))
	_elite_title.add_theme_constant_override(&"outline_size", 4)
	var width := font.get_string_size(_elite_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, ELITE_CAPTION_SIZE).x
	_elite_title.position = Vector2(-width * 0.5, _elite_caption_y - font.get_ascent(ELITE_CAPTION_SIZE))
	add_child(_elite_title)


func _draw() -> void:
	if elite != null and health.is_alive():
		draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 28, Color(elite.marker_color, 0.85), 3.0, true)
	if _death_fade > 0.0:
		var distance := lerpf(24.0, 10.0, _death_fade)
		var tint := Color(DISSOLVE_TINT, _death_fade * 0.8)
		for index in range(3):
			var direction := Vector2.from_angle(-PI * (0.2 + index * 0.3))
			var center := direction * distance + Vector2(0, -9)
			draw_line(center - direction * 2.0, center + direction * 4.0, tint, 2.0, true)
	if _slow.multiplier >= 1.0:
		return
	for point: Vector2 in [Vector2(-21.0, -39.0), Vector2(20.0, -45.0)]:
		for spoke in range(3):
			var arm := Vector2.from_angle(spoke * PI / 3.0) * 5.0
			draw_line(point - arm, point + arm, Color("c4f6ff"), 2.0, true)


func _on_damaged(_amount: int) -> void:
	if not Comfort.hit_flash:
		return
	if _hit_flash != null:
		_hit_flash.kill()
	_body.self_modulate = Color.WHITE.lerp(HIT_TINT, 0.35) if Comfort.reduced_effects else HIT_TINT
	_hit_flash = create_tween()
	_hit_flash.tween_property(_body, "self_modulate", Color.WHITE, HIT_FLASH_SECONDS)


func _on_depleted() -> void:
	_disable_combat()
	queue_redraw()
	var sway := create_tween()
	sway.tween_property(_body, "position:y", 0.0, 0.07)
	sway.parallel().tween_property(_body, "scale", Vector2(1.23, 0.62), 0.07)
	sway.tween_property(_visual, "modulate:a", 0.0, 0.15)
	sway.parallel().tween_property(_body, "scale", Vector2(0.8, 0.16), 0.15)
	if not Comfort.reduced_effects:
		sway.parallel().tween_method(_set_death_fade, 1.0, 0.0, 0.15)
	sway.tween_callback(queue_free)


func _set_death_fade(fade: float) -> void:
	_death_fade = fade
	queue_redraw()


func dismiss() -> void:
	_disable_combat()
	queue_free()


func _disable_combat() -> void:
	BodySilhouette.unbind(self)
	_slow.clear()
	_update_slow_visual()
	if _elite_title != null:
		_elite_title.hide()
	if is_in_group(&"combat_enemies"):
		remove_from_group(&"combat_enemies")
	set_physics_process(false)
	set_process(false)
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	target = null
