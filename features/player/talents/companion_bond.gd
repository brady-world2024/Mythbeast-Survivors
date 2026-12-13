extends "res://features/player/talents/character_talent.gd"

const HealingSprite = preload("res://features/abilities/healing_sprite.gd")
const Targets = preload("res://features/combat/combat_targets.gd")
const Comfort = preload("res://features/presentation/comfort.gd")
const Feedback = preload("res://features/presentation/feedback.gd")
const Silhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")
const PULSE_DURATION := 0.25

var _interval := 4.0
var _damage := 6.0
var _range := 180.0
var _until_attack := 4.0
var _pulse := 0.0
var _pulse_start := Vector2.ZERO
var _pulse_end := Vector2.ZERO


func _ready() -> void:
	_interval = maxf(0.05, float(tuning.get("interval", 4.0)))
	_damage = maxf(0.0, float(tuning.get("damage", 6.0)))
	_range = maxf(0.0, float(tuning.get("range", 180.0)))
	_until_attack = _interval
	z_index = 2
	set_physics_process(_damage > 0.0 and _range > 0.0)


func _on_stop() -> void:
	_pulse = 0.0
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not is_active():
		return
	if _pulse > 0.0:
		_pulse = move_toward(_pulse, 0.0, delta)
		queue_redraw()
	_until_attack = move_toward(_until_attack, 0.0, delta)
	if _until_attack == 0.0:
		_until_attack = _interval
		_attack_from_companion()


func _attack_from_companion() -> void:
	var companion := abilities.effect_for(&"healing_sprite") as HealingSprite
	if not is_instance_valid(companion) or companion.is_queued_for_deletion():
		return
	var origin := companion.companion_position()
	var target := Targets.nearest(get_tree().get_nodes_in_group(&"combat_enemies"), origin, _range)
	var target_health := Targets.living_health(target)
	if target_health == null:
		return
	_pulse_start = origin
	_pulse_end = Silhouette.aim_point(target, target.global_position + Vector2(0, -20))
	_pulse = PULSE_DURATION
	target_health.damage(abilities.magic_damage(_damage), {"source": self, "category": &"companion",
		"position": _pulse_end, "direction": origin.direction_to(_pulse_end)})
	Feedback.sound(self, &"frost")
	queue_redraw()


func _draw() -> void:
	if _pulse <= 0.0:
		return
	var fade := _pulse / PULSE_DURATION
	var start := to_local(_pulse_start)
	var end := to_local(_pulse_end)
	draw_line(start, end, Color(0.65, 0.95, 0.78, fade * 0.64), 2.8, true)
	draw_circle(end, 5.0 * fade, Color(0.93, 1.0, 0.66, fade), true, -1.0, true)
	if not Comfort.reduced_effects:
		draw_line(start, end, Color(0.45, 0.79, 0.69, fade * 0.25), 6.0, true)
		draw_arc(end, lerpf(16.0, 5.0, fade), 0.0, TAU, 18, Color(0.83, 1.0, 0.72, fade), 1.8, true)
