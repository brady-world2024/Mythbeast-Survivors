extends "res://features/player/talents/character_talent.gd"

const Targets = preload("res://features/combat/combat_targets.gd")
const WeaponDefinition = preload("res://data/definitions/weapon_definition.gd")
const Comfort = preload("res://features/presentation/comfort.gd")
const FLASH_DURATION := 0.22

var _casts := 0
var _casts_per_echo := 5
var _damage_ratio := 0.45
var _flash := 0.0


func _ready() -> void:
	_casts_per_echo = maxi(1, int(tuning.get("casts", 5)))
	_damage_ratio = maxf(0.0, float(tuning.get("damage_ratio", 0.45)))
	basic_attack.connect(&"bolt_cast", _on_bolt_cast)
	z_index = 2
	set_physics_process(false)


func _on_bolt_cast(origin: Vector2, target: Node2D, weapon: WeaponDefinition) -> void:
	if not is_active():
		return
	_casts += 1
	if _casts < _casts_per_echo:
		return
	_casts = 0
	if _damage_ratio <= 0.0:
		return
	var candidates := get_tree().get_nodes_in_group(&"combat_enemies")
	var recipient := Targets.nearest(candidates, origin, weapon.attack_range, [target])
	if recipient == null:
		recipient = target
	if basic_attack.call(&"launch_bonus_bolt", origin, recipient, weapon, maxi(1, roundi(weapon.damage * _damage_ratio))):
		_flash = FLASH_DURATION
		set_physics_process(true)
		queue_redraw()


func _on_stop() -> void:
	basic_attack.disconnect(&"bolt_cast", _on_bolt_cast)
	_casts = 0
	_flash = 0.0


func _physics_process(delta: float) -> void:
	_flash = move_toward(_flash, 0.0, delta)
	if _flash == 0.0:
		set_physics_process(false)
	queue_redraw()


func _draw() -> void:
	if _flash <= 0.0:
		return
	var fade := _flash / FLASH_DURATION
	var point := Vector2(0, -28)
	var radius := lerpf(37.0, 21.0, fade)
	draw_arc(point, radius, 0.0, TAU, 30, Color(0.72, 0.72, 1.0, fade * 0.75), 2.4, true)
	if not Comfort.reduced_effects:
		for index in 3:
			var star := point + Vector2.from_angle((index + 0.5) * TAU / 3.0) * radius
			draw_line(star - Vector2(4, 0), star + Vector2(4, 0), Color(0.93, 0.89, 1.0, fade), 1.8, true)
			draw_line(star - Vector2(0, 4), star + Vector2(0, 4), Color(0.93, 0.89, 1.0, fade), 1.8, true)
