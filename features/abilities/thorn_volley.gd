extends "res://features/abilities/ability_effect.gd"

const Targets = preload("res://features/combat/combat_targets.gd")
const Feedback = preload("res://features/presentation/feedback.gd")
const Projectile = preload("res://features/combat/projectile.gd")
const WeaponDefinition = preload("res://data/definitions/weapon_definition.gd")
const Silhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")
const THORN := preload("res://features/combat/thorn.tscn")

var _shot := WeaponDefinition.new()
var _cooldown := 0.0
var _projectile_count := 0
var _spread := 0.0


func _ready() -> void:
	_shot.projectile_speed = maxf(1.0, float(definition.limits.get("projectile_speed", 320.0)))
	_shot.projectile_lifetime = clampf(float(definition.limits.get("projectile_lifetime", 1.5)), 0.05, 5.0)
	_shot.attack_range = maxf(0.0, float(definition.limits.get("attack_range", 280.0)))
	_spread = deg_to_rad(clampf(float(definition.limits.get("spread_degrees", 30.0)), 0.0, 180.0))


func set_rank(new_rank: int) -> void:
	super.set_rank(new_rank)
	_projectile_count = clampi(roundi(value("projectiles")), 0, 9)
	_shot.attack_interval = maxf(0.5, value("interval"))


func _physics_process(delta: float) -> void:
	if _projectile_count <= 0 or not health.is_alive() or not is_instance_valid(projectile_parent):
		return
	_cooldown = move_toward(_cooldown, 0.0, delta)
	if _cooldown > 0.0:
		return
	var enemies := get_tree().get_nodes_in_group(&"combat_enemies")
	var origin := global_position
	var target := Targets.nearest(enemies, origin, _shot.attack_range)
	if target == null:
		_cooldown = 0.1
		return
	var muzzle := origin + Projectile.VISUAL_HEIGHT
	var aim := muzzle.direction_to(Silhouette.aim_point(target, target.global_position + Projectile.VISUAL_HEIGHT))
	if aim.is_zero_approx():
		aim = Vector2.RIGHT
	_shot.damage = magic_damage(value("damage"))
	for index in _projectile_count:
		var projectile := THORN.instantiate() as Projectile
		projectile_parent.add_child(projectile)
		projectile.launch(origin, Projectile.fan_direction(aim, index, _projectile_count, _spread), _shot)
	_cooldown = _shot.attack_interval
	cast.emit()
	Feedback.sound(self, &"bolt_fire")
