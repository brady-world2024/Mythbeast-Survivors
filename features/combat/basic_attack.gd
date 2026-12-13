extends Node2D

const Player = preload("res://features/player/player.gd")
const Targets = preload("res://features/combat/combat_targets.gd")
const Feedback = preload("res://features/presentation/feedback.gd")
const WeaponDefinition = preload("res://data/definitions/weapon_definition.gd")
const Silhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")
const Projectile = preload("res://features/combat/projectile.gd")

signal bolt_cast(origin: Vector2, target: Node2D, weapon: WeaponDefinition)

@onready var _player := get_parent() as Player

var projectile_parent: Node2D

var _cooldown_fraction := 0.0


func _physics_process(delta: float) -> void:
	if not _player.abilities.is_active() or not is_instance_valid(projectile_parent):
		return
	var weapon := _player.abilities.bolt
	if weapon == null or weapon.projectile_scene == null:
		return
	# A rank change adjusts the rate of a cooldown already in progress.
	_cooldown_fraction = move_toward(_cooldown_fraction, 0.0, delta / maxf(0.05, weapon.attack_interval))
	if _cooldown_fraction > 0.0:
		return

	var origin := _player.global_position
	var target := Targets.nearest(get_tree().get_nodes_in_group(&"combat_enemies"), origin, weapon.attack_range)
	if target == null or not _launch_bolt(origin, target, weapon, false):
		return
	_cooldown_fraction = 1.0
	_player.play_cast()
	Feedback.sound(self, &"bolt_fire")
	bolt_cast.emit(origin, target, weapon)


func launch_bonus_bolt(origin: Vector2, target: Node2D, weapon: WeaponDefinition, damage: int) -> bool:
	if not _player.abilities.is_active() or get_tree().paused or not is_instance_valid(projectile_parent) \
			or weapon == null or weapon.projectile_scene == null or damage <= 0 \
			or Targets.living_health(target) == null or not target.is_in_group(&"combat_enemies"):
		return false
	var bonus := weapon.duplicate() as WeaponDefinition
	bonus.damage = damage
	return _launch_bolt(origin, target, bonus, true)


func _launch_bolt(origin: Vector2, target: Node2D, weapon: WeaponDefinition, bonus: bool) -> bool:
	var projectile := weapon.projectile_scene.instantiate()
	if not projectile is Node2D or not projectile.has_method(&"launch"):
		projectile.free()
		set_physics_process(false)
		push_error("Arcane Bolt needs a 2D projectile scene with a launch method.")
		return false
	var muzzle := origin + Projectile.VISUAL_HEIGHT
	var direction := muzzle.direction_to(Silhouette.aim_point(target, target.global_position + Projectile.VISUAL_HEIGHT))
	if not bonus and projectile.has_signal(&"enemy_hit"):
		projectile.connect(&"enemy_hit", _player.abilities.on_bolt_hit)
	if bonus and projectile.has_method(&"set_echo_visual"):
		projectile.call(&"set_echo_visual")
	if projectile.has_method(&"set_visual_rank"):
		projectile.call(&"set_visual_rank", _player.abilities.rank_of(&"arcane_bolt"))
	projectile_parent.add_child(projectile)
	projectile.call(&"launch", origin, direction, weapon)
	return true
