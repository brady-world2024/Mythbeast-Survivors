extends Node2D
## Owns the hero's event blessings and active-play timers.

signal attraction_changed(multiplier: float)

const Health = preload("res://features/combat/health.gd")
const RunAbilities = preload("res://features/abilities/run_abilities.gd")
const Comfort = preload("res://features/presentation/comfort.gd")
const Feedback = preload("res://features/presentation/feedback.gd")
const English = preload("res://data/localization/english.gd")

const ASTRAL_MIGHT := &"astral_might"
const SWIFT_WINDS := &"swift_winds"
const VITAL_BLOOM := &"vital_bloom"
const ASTRAL_BONUS := 0.12
const ASTRAL_CAP := 2
const WINDS_BONUS := 0.10
const WINDS_DURATION := 35.0
const BLOOM_FRACTION := 0.25
const SPIRIT_BONUS := 0.35
const SPIRIT_DURATION := 30.0
const SPIRIT_OFFSET := Vector2(-43, -38)
const ASTRAL_ICON := preload("res://assets/abilities/arcane_bolt.svg")
const WINDS_ICON := preload("res://assets/abilities/swift_steps.svg")
const BLOOM_ICON := preload("res://assets/abilities/healing_sprite.svg")

var swift_remaining: float:
	get:
		return _swift_remaining
var spirit_remaining: float:
	get:
		return _spirit_remaining
var movement_bonus: float:
	get:
		return WINDS_BONUS if _swift_remaining > 0.0 else 0.0
var attraction_multiplier: float:
	get:
		return 1.0 + SPIRIT_BONUS if _spirit_remaining > 0.0 else 1.0

var _health: Health
var _abilities: RunAbilities
var _astral_stacks := 0
var _swift_remaining := 0.0
var _spirit_remaining := 0.0
var _spirit_phase := 0.0
var _stopped := false


func _init(health: Health, abilities: RunAbilities) -> void:
	_health = health
	_abilities = abilities
	name = "RunEventEffects"
	z_index = 2


func _ready() -> void:
	set_physics_process(false)


func blessing_cards() -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	if not _active():
		return cards
	if _astral_stacks < ASTRAL_CAP:
		cards.append({
			"id": ASTRAL_MIGHT, "name": tr(English.ASTRAL_MIGHT), "icon": ASTRAL_ICON,
			"description": tr(English.SURGE_DAMAGE_FORMAT) % roundi(ASTRAL_BONUS * 100.0),
			"detail": tr(English.SURGE_STACKS_FORMAT) % [_astral_stacks + 1, ASTRAL_CAP],
		})
	cards.append({
		"id": SWIFT_WINDS, "name": tr(English.SWIFT_WINDS), "icon": WINDS_ICON,
		"description": tr(English.WINDS_SPEED_FORMAT) % [roundi(WINDS_BONUS * 100.0), int(WINDS_DURATION)],
	})
	if _health.current < _health.maximum:
		cards.append({
			"id": VITAL_BLOOM, "name": tr(English.VITAL_BLOOM), "icon": BLOOM_ICON,
			"description": tr(English.BLOOM_HEAL_FORMAT) % roundi(BLOOM_FRACTION * 100.0),
		})
	return cards


func apply_blessing(id: StringName) -> bool:
	if not _active():
		return false
	match id:
		ASTRAL_MIGHT:
			if _astral_stacks >= ASTRAL_CAP:
				return false
			if not _abilities.set_run_magic_bonus(ASTRAL_MIGHT, (_astral_stacks + 1) * ASTRAL_BONUS):
				return false
			_astral_stacks += 1
			_abilities.play_stat_gain(Color("#ecd788"))
		SWIFT_WINDS:
			_swift_remaining = WINDS_DURATION
			set_physics_process(true)
			_abilities.play_stat_gain(Color("#83d88b"))
		VITAL_BLOOM:
			if _health.current >= _health.maximum:
				return false
			_health.heal(maxi(1, roundi(_health.maximum * BLOOM_FRACTION)))
			_abilities.play_stat_gain(Color("#ffc9b2"))
		_:
			return false
	Feedback.sound(self, &"upgrade_pick")
	return true


func grant_spirit() -> bool:
	if not _active():
		return false
	var was_active := _spirit_remaining > 0.0
	_spirit_remaining = SPIRIT_DURATION
	if not was_active:
		_spirit_phase = 0.0
		attraction_changed.emit(attraction_multiplier)
	set_physics_process(true)
	_abilities.play_stat_gain(Color("#99eadf"))
	Feedback.sound(self, &"frost")
	queue_redraw()
	return true


func stop() -> void:
	if _stopped:
		return
	_stopped = true
	if _astral_stacks > 0:
		_abilities.set_run_magic_bonus(ASTRAL_MIGHT, 0.0)
		_astral_stacks = 0
	_swift_remaining = 0.0
	if _spirit_remaining > 0.0:
		_spirit_remaining = 0.0
		attraction_changed.emit(attraction_multiplier)
	set_physics_process(false)
	queue_redraw()


func _active() -> bool:
	return not _stopped and _abilities.is_active()


func _physics_process(delta: float) -> void:
	_swift_remaining = move_toward(_swift_remaining, 0.0, delta)
	if _spirit_remaining > 0.0:
		_spirit_remaining = move_toward(_spirit_remaining, 0.0, delta)
		if _spirit_remaining == 0.0:
			attraction_changed.emit(attraction_multiplier)
		_spirit_phase = fposmod(_spirit_phase + 3.3 * delta, TAU)
		queue_redraw()
	if _swift_remaining == 0.0 and _spirit_remaining == 0.0:
		set_physics_process(false)


func _draw() -> void:
	if _spirit_remaining == 0.0:
		return
	var center := SPIRIT_OFFSET
	if not Comfort.reduced_effects:
		center.y += sin(_spirit_phase) * 3.0
		draw_circle(center, 18.0, Color("#a5f0ea42"), true, -1.0, true)
		draw_circle(center + Vector2(-15.0, -7.0), 2.2, Color("#fae7a3"), true, -1.0, true)
	draw_circle(center + Vector2(0, 5), 8.0, Color("#4a929a"), true, -1.0, true)
	draw_circle(center, 10.8, Color("#6abbba"), true, -1.0, true)
	draw_circle(center + Vector2(0, -1), 9.0, Color("#c3f3df"), true, -1.0, true)
	draw_circle(center + Vector2(-3.4, -0.8), 1.8, Color("#32565f"), true, -1.0, true)
	draw_circle(center + Vector2(3.4, -0.8), 1.8, Color("#32565f"), true, -1.0, true)
	draw_arc(center + Vector2(0, 1.4), 2.6, 0.1, PI - 0.1, 8, Color("#32565f"), 1.2, true)
