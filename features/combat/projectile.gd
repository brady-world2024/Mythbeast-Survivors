extends CharacterBody2D
## Straight projectiles share collision, damage and a finite flight lifetime.

const Targets = preload("res://features/combat/combat_targets.gd")
const WeaponDefinition = preload("res://data/definitions/weapon_definition.gd")
const Feedback = preload("res://features/presentation/feedback.gd")
const IMPACT_DURATION := 0.18
const VISUAL_HEIGHT := Vector2(0, -30)

var _remaining_lifetime := 0.0
var _damage := 0
var _impact_remaining := 0.0


func launch(origin: Vector2, direction: Vector2, weapon: WeaponDefinition) -> void:
	global_position = origin
	var aim := direction.normalized() if not direction.is_zero_approx() else Vector2.RIGHT
	velocity = aim * weapon.projectile_speed
	_damage = weapon.damage
	_remaining_lifetime = weapon.projectile_lifetime
	queue_redraw()


static func fan_direction(aim: Vector2, index: int, count: int, spread: float) -> Vector2:
	if count <= 1:
		return aim
	return aim.rotated(lerpf(-spread * 0.5, spread * 0.5, float(index) / (count - 1)))


func _physics_process(delta: float) -> void:
	if _impact_remaining > 0.0:
		_impact_remaining = move_toward(_impact_remaining, 0.0, delta)
		queue_redraw()
		if _impact_remaining == 0.0:
			queue_free()
		return
	var motion_time := minf(delta, _remaining_lifetime)
	var collision := move_and_collide(velocity * motion_time)
	if collision != null:
		_impact(collision.get_collider() as Node2D)
		return
	_remaining_lifetime -= motion_time
	if _remaining_lifetime <= 0.0:
		queue_free()


func _impact(enemy: Node2D) -> void:
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	_impact_remaining = IMPACT_DURATION
	_on_impact()
	queue_redraw()
	Feedback.sound(self, &"bolt_impact")
	_damage_target(enemy)


func _damage_target(enemy: Node2D) -> void:
	if enemy == null or not enemy.is_in_group(&"combat_enemies"):
		return
	var health := Targets.living_health(enemy)
	if health != null:
		var hit_origin := enemy.global_position
		health.damage(_damage)
		_on_enemy_hit(enemy if is_instance_valid(enemy) else null, hit_origin, _damage)


func _on_impact() -> void:
	pass


func _on_enemy_hit(_enemy: Node2D, _origin: Vector2, _amount: int) -> void:
	pass
