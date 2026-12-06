extends Node2D
## Shared run context and lifetime for a hero's unique talent.

const Health = preload("res://features/combat/health.gd")
const RunAbilities = preload("res://features/abilities/run_abilities.gd")

var health: Health
var abilities: RunAbilities
var basic_attack: Node2D
var tuning: Dictionary
var _running := true


func configure(hero_health: Health, run_abilities: RunAbilities, attack: Node2D, values: Dictionary) -> void:
	health = hero_health
	abilities = run_abilities
	basic_attack = attack
	tuning = values.duplicate(true)
	process_mode = Node.PROCESS_MODE_PAUSABLE


func is_active() -> bool:
	return _running and is_inside_tree() and not get_tree().paused and abilities.is_active()


func stop() -> void:
	if not _running:
		return
	_running = false
	set_process(false)
	set_physics_process(false)
	hide()
	_on_stop()


func _on_stop() -> void:
	pass
