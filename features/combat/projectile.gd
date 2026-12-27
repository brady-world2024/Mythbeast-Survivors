extends CharacterBody2D
## Straight projectiles share collision, damage and a finite flight lifetime.

const Targets = preload("res://features/combat/combat_targets.gd")
const WeaponDefinition = preload("res://data/definitions/weapon_definition.gd")
const Feedback = preload("res://features/presentation/feedback.gd")
const Silhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")
const IMPACT_DURATION := 0.18
const VISUAL_HEIGHT := Vector2(0, -30)
const WORLD_LAYER := 1
const LAUNCH_CLEARANCE := 0.25

@export var core_texture: Texture2D

var _remaining_lifetime := 0.0
var _damage := 0
var _impact_remaining := 0.0
var _impact_offset := Vector2.ZERO


## The launch anchor is below the visible core. Limit the rise at both ends of
## an aimed shot so its World footprint can fly parallel to a nearby wall.
static func aimed_pose(shot: Node2D, origin: Vector2, target: Node2D) -> Transform2D:
	var muzzle := origin + VISUAL_HEIGHT
	var aim := Silhouette.aim_point(target, target.global_position + VISUAL_HEIGHT)
	var footprint := shot.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if footprint != null and footprint.shape != null:
		var space := target.get_world_2d().direct_space_state
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = footprint.shape
		query.collision_mask = WORLD_LAYER
		query.margin = LAUNCH_CLEARANCE
		muzzle = _clear_core(space, query, origin, muzzle)
		aim = _clear_core(space, query, target.global_position, aim)
	return Transform2D(muzzle.angle_to_point(aim), muzzle - VISUAL_HEIGHT)


static func _clear_core(space: PhysicsDirectSpaceState2D, query: PhysicsShapeQueryParameters2D,
		feet: Vector2, preferred: Vector2) -> Vector2:
	query.transform = Transform2D(0.0, feet)
	query.motion = preferred - feet
	return feet + query.motion * space.cast_motion(query)[0]


func launch(origin: Vector2, direction: Vector2, weapon: WeaponDefinition) -> void:
	global_position = origin
	var aim := direction.normalized() if not direction.is_zero_approx() else Vector2.RIGHT
	velocity = aim * weapon.projectile_speed
	_damage = weapon.damage
	_remaining_lifetime = weapon.projectile_lifetime
	collision_mask &= WORLD_LAYER
	var footprint := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if footprint != null:
		footprint.position = _core_pose().origin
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
	var motion := velocity * motion_time
	var collision := _flight_hit(motion, motion_time / delta if delta > 0.0 else 0.0)
	if not collision.is_empty():
		global_position += motion * float(collision.fraction)
		_impact(collision.actor, collision.position)
		return
	global_position += motion
	_remaining_lifetime -= motion_time
	if _remaining_lifetime <= 0.0:
		queue_free()


func _flight_hit(motion: Vector2, active_fraction: float) -> Dictionary:
	if motion.is_zero_approx():
		return {}
	var first: Dictionary = {}
	var fraction := 1.0
	var wall := move_and_collide(motion, true, 0.0001)
	if wall != null:
		fraction = clampf(wall.get_travel().dot(motion) / motion.length_squared(), 0.0, 1.0)
		first = {"actor": null, "position": wall.get_position(), "fraction": fraction}
	var mask := Silhouette.texture_mask(core_texture)
	if mask == null:
		return first
	var texture_pose := _core_pose()
	var core_origin := to_global(texture_pose.origin)
	texture_pose.origin -= texture_pose.basis_xform(core_texture.get_size() * 0.5)
	var start := global_transform * texture_pose
	for node in get_tree().get_nodes_in_group(_target_group()):
		var actor := node as Node2D
		var hit := Silhouette.sweep_shape(mask, start, motion, actor, false, true, active_fraction)
		if hit.is_empty() or float(hit.fraction) > fraction:
			continue
		var simultaneous: bool = not first.is_empty() and float(hit.fraction) == fraction
		if simultaneous and first.actor == null:
			continue
		var wall_contact := _world_between(core_origin + motion * float(hit.fraction), hit.position)
		if not wall_contact.is_empty():
			fraction = hit.fraction
			first = {"actor": null, "position": wall_contact.position, "fraction": fraction}
			continue
		if simultaneous and actor.get_instance_id() >= first.actor.get_instance_id():
			continue
		fraction = hit.fraction
		first = {"actor": actor, "position": hit.position, "fraction": fraction}
	return first


func _world_between(core: Vector2, contact: Vector2) -> Dictionary:
	if core.is_equal_approx(contact):
		return {}
	# A visible tip can extend beyond the native World footprint. Confirm that its hit is on this side.
	var query := PhysicsRayQueryParameters2D.create(core, contact, WORLD_LAYER)
	query.hit_from_inside = true
	return get_world_2d().direct_space_state.intersect_ray(query)


func _target_group() -> StringName:
	return &"combat_enemies"


func _core_pose() -> Transform2D:
	return Transform2D(velocity.angle(), VISUAL_HEIGHT)


func _draw_core() -> void:
	if core_texture == null:
		return
	var pose := _core_pose()
	draw_set_transform_matrix(pose)
	draw_texture(core_texture, -core_texture.get_size() * 0.5)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _impact(enemy: Node2D, point: Vector2) -> void:
	var direction := velocity.normalized()
	_impact_offset = to_local(point)
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	_impact_remaining = IMPACT_DURATION
	_on_impact()
	queue_redraw()
	# Actor hits already have a cue selected from the resolved damage.
	if enemy == null:
		Feedback.sound(self, &"bolt_impact")
	else:
		_damage_target(enemy, point, direction)


func _damage_target(enemy: Node2D, point: Vector2, direction: Vector2) -> bool:
	if enemy == null or not enemy.is_in_group(&"combat_enemies"):
		return false
	var health := Targets.living_health(enemy)
	if health != null:
		var hit_origin := enemy.global_position
		var hit := health.damage(_damage, _hit_context(point, direction))
		if hit.accepted:
			_on_enemy_hit(enemy if is_instance_valid(enemy) else null, hit_origin, _damage)
		return hit.accepted
	return false


func _hit_context(point: Vector2, direction: Vector2) -> Dictionary:
	return {"source": self, "attack_id": get_instance_id(), "category": &"projectile", "position": point,
		"direction": direction, "contact_confirmed": true}


func _on_impact() -> void:
	pass


func _on_enemy_hit(_enemy: Node2D, _origin: Vector2, _amount: int) -> void:
	pass
