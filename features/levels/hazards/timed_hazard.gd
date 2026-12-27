extends Node2D
## The field advances the warning and recovery clock and owns the pulse budget.

signal warning_started
signal pulsed(hit_player: bool)

enum State { IDLE, WARNING, RECOVERY }

const HazardDefinition = preload("res://data/definitions/hazard_definition.gd")
const Player = preload("res://features/player/player.gd")
const Silhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")

var definition: HazardDefinition
var state := State.IDLE
var _remaining := 0.0
var _warning_target: Player


func configure(config: HazardDefinition, initial_delay: float) -> void:
	definition = config
	_remaining = initial_delay


func occupies_pulse_slot() -> bool:
	return state != State.IDLE


func phase_progress() -> float:
	match state:
		State.WARNING:
			return 1.0 - _remaining / definition.warning_duration
		State.RECOVERY:
			return 1.0 - _remaining / definition.recovery_duration
	return 0.0


func warning_contact() -> Vector2:
	if state == State.WARNING and is_instance_valid(_warning_target):
		return Silhouette.circle_contact(_warning_target, global_position, definition.radius)
	return Vector2.INF


func advance(delta: float, allow_warning: bool, player: Player, random: RandomNumberGenerator) -> void:
	_warning_target = player
	_remaining = maxf(_remaining - delta, 0.0)
	if _remaining > 0.0:
		return
	match state:
		State.IDLE:
			if allow_warning:
				state = State.WARNING
				_remaining = definition.warning_duration
				warning_started.emit()
		State.WARNING:
			var contact := warning_contact()
			state = State.RECOVERY
			_remaining = definition.recovery_duration
			var hit := contact.is_finite() and player.receive_damage(definition.damage, {
				"source": self, "category": &"hazard", "direction": global_position.direction_to(player.global_position),
				"contact_confirmed": true, "position": contact,
			})
			pulsed.emit(hit)
		State.RECOVERY:
			state = State.IDLE
			var period := random.randf_range(definition.minimum_interval, definition.maximum_interval)
			_remaining = maxf(0.0, period - definition.warning_duration - definition.recovery_duration)
