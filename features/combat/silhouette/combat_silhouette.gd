extends RefCounted
## Binds source pixel occupancy to the sprite pose actually displayed for combat.

const AlphaMask = preload("res://features/combat/silhouette/alpha_mask.gd")
const Geometry = preload("res://features/combat/silhouette/silhouette_geometry.gd")
const Source = preload("res://data/collision/source_occupancy.gd")
const BODY_GROUP := &"silhouette_bodies"
const ART_KEY := &"combat_silhouette_art"
const STEP_KEY := &"combat_silhouette_step"
const POSE_KEY := &"combat_silhouette_pose"
const SKIN := 0.0001
const MAX_SLIDES := 3
const MAX_TURN_SEGMENTS := 6

static var _masks: Dictionary[String, AlphaMask] = {}


static func bind(actor: CharacterBody2D, art: Node2D) -> void:
	actor.set_meta(ART_KEY, art)
	actor.collision_mask &= 1
	actor.add_to_group(BODY_GROUP)


static func unbind(actor: Node2D) -> void:
	if actor.is_in_group(BODY_GROUP):
		actor.remove_from_group(BODY_GROUP)
	actor.remove_meta(ART_KEY)
	actor.remove_meta(STEP_KEY)
	actor.remove_meta(POSE_KEY)


static func warm_catalog() -> void:
	for path: String in Source.FRAMES:
		if not _masks.has(path):
			_masks[path] = _from_catalog(Source.FRAMES[path][3])


static func texture_mask(texture: Texture2D, frame_region := Rect2i()) -> AlphaMask:
	return _region_mask(texture, Rect2(frame_region))


static func _from_catalog(values: Array) -> AlphaMask:
	var regions: Array[Rect2] = []
	for index in range(0, values.size(), 4):
		regions.append(Rect2(values[index], values[index + 1], values[index + 2], values[index + 3]))
	return AlphaMask.from_rectangles(regions)


static func _region_mask(texture: Texture2D, region: Rect2) -> AlphaMask:
	if texture == null:
		return null
	var key := texture.resource_path if not texture.resource_path.is_empty() else str(texture.get_instance_id())
	if not _masks.has(key):
		if Source.FRAMES.has(key):
			_masks[key] = _from_catalog(Source.FRAMES[key][3])
		elif texture is AtlasTexture:
			var atlas := texture as AtlasTexture
			var source := _region_mask(atlas.atlas, atlas.region)
			var shifted: Array[Rect2] = []
			if source != null:
				for rect in source.rectangles:
					shifted.append(Rect2(rect.position + atlas.margin.position, rect.size))
			_masks[key] = AlphaMask.from_rectangles(shifted)
		else:
			# Programmatically created textures and editor fixtures are cached once.
			_masks[key] = AlphaMask.from_image(texture.get_image())
	if not region.has_area() or region == Rect2(Vector2.ZERO, texture.get_size()):
		return _masks[key]
	var region_key := "%s/%s" % [key, region]
	if not _masks.has(region_key):
		var clipped: Array[Rect2] = []
		for rect in _masks[key].rectangles:
			var intersection := rect.intersection(region)
			if intersection.has_area():
				clipped.append(Rect2(intersection.position - region.position, intersection.size))
		_masks[region_key] = AlphaMask.from_rectangles(clipped)
	return _masks[region_key]


static func pose(actor: Node2D) -> Dictionary:
	if not is_instance_valid(actor) or actor.is_queued_for_deletion():
		return {}
	var art := actor.get_meta(ART_KEY, null) as Node2D if actor.has_meta(ART_KEY) else null
	if not is_instance_valid(art) or not art.is_visible_in_tree():
		return {}
	if art is Sprite2D:
		var sprite := art as Sprite2D
		if not sprite.region_enabled and sprite.hframes == 1 and sprite.vframes == 1 and sprite.texture != null:
			return _whole_sprite_pose(actor, sprite)
	var texture: Texture2D
	var region := Rect2()
	var local := Rect2()
	var flip_h := false
	var flip_v := false
	if art is Sprite2D:
		var sprite := art as Sprite2D
		texture = sprite.texture
		if texture == null:
			return {}
		region = sprite.region_rect if sprite.region_enabled else Rect2(Vector2.ZERO, texture.get_size())
		region.size /= Vector2(sprite.hframes, sprite.vframes)
		region.position += Vector2(sprite.frame_coords) * region.size
		local = sprite.get_rect()
		flip_h = sprite.flip_h
		flip_v = sprite.flip_v
	elif art is AnimatedSprite2D:
		var sprite := art as AnimatedSprite2D
		if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(sprite.animation):
			return {}
		texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		if texture == null:
			return {}
		region = Rect2(Vector2.ZERO, texture.get_size())
		local = Rect2(sprite.offset - region.size * 0.5 if sprite.centered else sprite.offset, region.size)
		flip_h = sprite.flip_h
		flip_v = sprite.flip_v
	if texture == null or not region.has_area():
		return {}
	return _make_pose(art.global_transform, texture, region, local, flip_h, flip_v)


static func _whole_sprite_pose(actor: Node2D, sprite: Sprite2D) -> Dictionary:
	var art_transform := sprite.global_transform
	var cached: Dictionary = actor.get_meta(POSE_KEY) if actor.has_meta(POSE_KEY) else {}
	if not cached.is_empty() and cached.texture == sprite.texture and cached.offset == sprite.offset \
			and cached.centered == sprite.centered and cached.flip_h == sprite.flip_h and cached.flip_v == sprite.flip_v:
		var previous: Transform2D = cached.art_transform
		var current: Dictionary = cached.pose
		if previous.x == art_transform.x and previous.y == art_transform.y:
			var travel := art_transform.origin - previous.origin
			if travel != Vector2.ZERO:
				var translated: Transform2D = current.transform
				translated.origin = art_transform * (cached.local_origin as Vector2)
				var world_bounds: Rect2 = translated * (current.mask as AlphaMask).bounds
				# Publish a fresh pose so earlier sweep segments still own their original value.
				current = {"mask": current.mask, "transform": translated, "bounds": world_bounds}
				cached.art_transform = art_transform
				cached.pose = current
			return current
	var region := Rect2(Vector2.ZERO, sprite.texture.get_size())
	var local := sprite.get_rect()
	var local_origin := local.position + Vector2(local.size.x if sprite.flip_h else 0.0, local.size.y if sprite.flip_v else 0.0)
	var current := _make_pose(art_transform, sprite.texture, region, local, sprite.flip_h, sprite.flip_v)
	actor.set_meta(POSE_KEY, {"texture": sprite.texture, "offset": sprite.offset, "centered": sprite.centered,
		"flip_h": sprite.flip_h, "flip_v": sprite.flip_v, "art_transform": art_transform,
		"local_origin": local_origin, "pose": current})
	return current


static func _make_pose(art_transform: Transform2D, texture: Texture2D, region: Rect2,
		local: Rect2, flip_h: bool, flip_v: bool) -> Dictionary:
	var offset := local.position + Vector2(local.size.x if flip_h else 0.0, local.size.y if flip_v else 0.0)
	var flip := Vector2(-1.0 if flip_h else 1.0, -1.0 if flip_v else 1.0)
	var transform := art_transform * Transform2D(Vector2(flip.x, 0), Vector2(0, flip.y), offset)
	var mask := _region_mask(texture, region)
	return {"mask": mask, "transform": transform, "bounds": transform * mask.bounds}


static func bounds(actor: Node2D) -> Rect2:
	var current := pose(actor)
	return current.get("bounds", Rect2())


static func aim_point(actor: Node2D, preferred: Vector2) -> Vector2:
	var current := pose(actor)
	if current.is_empty():
		return preferred
	var transform: Transform2D = current.transform
	var local := transform.affine_inverse() * preferred
	var best := preferred
	var best_distance := INF
	for occupied: Rect2 in current.mask.rectangles:
		if occupied.has_point(local):
			return preferred
		var candidate := local.clamp(occupied.position, occupied.end).lerp(occupied.get_center(), 0.02)
		var world := transform * candidate
		var distance := preferred.distance_squared_to(world)
		if distance < best_distance:
			best_distance = distance
			best = world
	return best


static func overlap(actor: Node2D, target: Node2D, include_touch := false) -> Dictionary:
	var a := pose(actor)
	var b := pose(target)
	if a.is_empty() or b.is_empty():
		return {}
	return Geometry.overlap(a.mask, a.transform, b.mask, b.transform, include_touch)


static func circle(actor: Node2D, center: Vector2, radius: float, include_touch := false) -> bool:
	return circle_contact(actor, center, radius, include_touch).is_finite()


static func circle_contact(actor: Node2D, center: Vector2, radius: float, include_touch := false) -> Vector2:
	var b := pose(actor)
	return Vector2.INF if b.is_empty() else Geometry.circle_contact(b.mask, b.transform, center, radius, include_touch)


static func ring(actor: Node2D, center: Vector2, inner: float, outer: float, gap_angle: float,
		gap_half_angle: float) -> bool:
	return ring_contact(actor, center, inner, outer, gap_angle, gap_half_angle).is_finite()


static func ring_contact(actor: Node2D, center: Vector2, inner: float, outer: float, gap_angle: float,
		gap_half_angle: float) -> Vector2:
	var b := pose(actor)
	return Vector2.INF if b.is_empty() else Geometry.ring_sector_contact(
		b.mask, b.transform, center, inner, outer, gap_angle, gap_half_angle)


static func sweep_shape(mask: AlphaMask, transform: Transform2D, motion: Vector2, target: Node2D,
		include_touch := false, moving_target := false, active_fraction := 1.0) -> Dictionary:
	var b := pose(target)
	if b.is_empty() or active_fraction <= 0.0:
		return {}
	var step := movement_step(target) if moving_target else {}
	if step.is_empty() or step.segments.is_empty():
		return Geometry.sweep(mask, transform, motion, b.mask, b.transform, include_touch)
	var target_pose: Transform2D = b.transform
	target_pose.origin -= step.travel
	var start_time := 0.0
	for segment: Dictionary in step.segments:
		var end_time := float(segment.end)
		if end_time <= start_time:
			target_pose.origin += segment.travel
			continue
		var clipped_end := minf(end_time, active_fraction)
		var target_motion: Vector2 = segment.travel * ((clipped_end - start_time) / (end_time - start_time))
		var hit := _sweep_interval(mask, transform, motion, b.mask, target_pose, target_motion,
			start_time / active_fraction, clipped_end / active_fraction, include_touch)
		if not hit.is_empty():
			return hit
		if clipped_end >= active_fraction:
			return {}
		target_pose.origin += segment.travel
		start_time = end_time
	if start_time < active_fraction:
		return _sweep_interval(mask, transform, motion, b.mask, target_pose, Vector2.ZERO,
			start_time / active_fraction, 1.0, include_touch)
	return {}


static func _sweep_interval(mask: AlphaMask, pose_a: Transform2D, motion: Vector2, target_mask: AlphaMask,
		pose_b: Transform2D, target_motion: Vector2, from: float, to: float, touch: bool) -> Dictionary:
	pose_a.origin += motion * from
	var duration := to - from
	var hit := Geometry.sweep(mask, pose_a, motion * duration - target_motion, target_mask, pose_b, touch)
	if not hit.is_empty():
		var local_time := float(hit.fraction)
		hit.position += target_motion * local_time
		hit.fraction = from + duration * local_time
	return hit


static func movement_step(actor: Node2D) -> Dictionary:
	if is_instance_valid(actor) and actor.has_meta(STEP_KEY):
		var step: Dictionary = actor.get_meta(STEP_KEY)
		if int(step.frame) == Engine.get_physics_frames():
			return step
	return {}


static func motion_offset(step: Dictionary, time: float) -> Vector2:
	if step.is_empty() or time >= 1.0:
		return Vector2.ZERO
	var offset: Vector2 = -step.travel
	var start := 0.0
	for segment: Dictionary in step.segments:
		var end := float(segment.end)
		if time < end:
			return offset + segment.travel * ((time - start) / (end - start))
		offset += segment.travel
		start = end
	return Vector2.ZERO


static func real_velocity(actor: Node2D, delta: float) -> Vector2:
	if delta <= 0.0 or not actor.has_meta(STEP_KEY):
		return Vector2.ZERO
	var step: Dictionary = actor.get_meta(STEP_KEY)
	return (step.travel as Vector2) / delta if Engine.get_physics_frames() - int(step.frame) <= 1 else Vector2.ZERO


static func move_actor(actor: CharacterBody2D, delta: float, requested_motion := Vector2.INF,
		allow_slide := true) -> Dictionary:
	var from := actor.global_position
	var requested := requested_motion if requested_motion.is_finite() else actor.velocity * delta
	var first: Dictionary = {}
	var remaining := requested
	var segments: Array[Dictionary] = []
	var elapsed_fraction := 0.0
	var segment_end := 1.0
	var steering := allow_slide and actor.is_in_group(&"player_hurtboxes")
	var segment_limit := MAX_TURN_SEGMENTS if steering else MAX_SLIDES
	var candidates: Dictionary[Node2D, Dictionary] = {}
	for iteration in segment_limit if allow_slide else 1:
		if remaining.length_squared() < SKIN * SKIN:
			break
		if iteration == 0:
			# Every slide, including a turn around a texel edge, shares this travel budget.
			var reach := bounds(actor).grow(requested.length() + SKIN)
			for node: Node2D in actor.get_tree().get_nodes_in_group(BODY_GROUP):
				if node != actor:
					var current := _nearby_pose(node, reach)
					if not current.is_empty() and reach.intersects(current.bounds, true):
						candidates[node] = current
		var hit := _first_block(actor, remaining, candidates)
		if hit.is_empty():
			actor.global_position += remaining
			segments.append({"end": segment_end, "travel": remaining})
			if segment_end < 1.0:
				elapsed_fraction = segment_end
				segment_end = 1.0
				remaining = requested * (1.0 - elapsed_fraction)
				continue
			break
		if first.is_empty():
			first = hit
		var safe := _advance_to_contact(actor, hit, candidates)
		var end_time := lerpf(elapsed_fraction, segment_end, hit.fraction)
		if end_time > elapsed_fraction or not safe.is_zero_approx():
			segments.append({"end": end_time, "travel": safe})
		elapsed_fraction = end_time
		var leftover := remaining * (1.0 - float(hit.fraction))
		var normal: Vector2 = hit.normal
		if not allow_slide or normal.is_zero_approx() or segment_end < 1.0:
			break
		var slide := leftover.slide(normal)
		if steering and not hit.wall and iteration < segment_limit - 1:
			var budget := requested.length() * (1.0 - elapsed_fraction)
			var step := _edge_step(actor, hit, candidates[hit.actor], requested, budget)
			if not step.is_zero_approx():
				remaining = step
				segment_end = minf(1.0, elapsed_fraction + step.length() / requested.length())
				continue
		if slide.is_equal_approx(remaining):
			break
		# A tangent rounded inward on the next transform would become a starting overlap.
		remaining = (slide + normal * SKIN).limit_length(slide.length()) if not hit.wall else slide
	var travel := actor.global_position - from
	actor.set_meta(STEP_KEY, {"frame": Engine.get_physics_frames(), "travel": travel, "segments": segments})
	first["travel"] = travel
	return first


static func _nearby_pose(actor: Node2D, reach: Rect2) -> Dictionary:
	# Reject distant bodies using the entire displayed frame, including transparent space.
	var art := actor.get_meta(ART_KEY) as Sprite2D
	if art != null and not reach.intersects(art.global_transform * art.get_rect(), true):
		return {}
	return pose(actor)


static func _advance_to_contact(actor: CharacterBody2D, hit: Dictionary,
		candidates: Dictionary[Node2D, Dictionary]) -> Vector2:
	var travel: Vector2 = hit.travel
	if travel.is_zero_approx():
		return Vector2.ZERO
	var origin := actor.global_position
	actor.global_position += travel
	if not hit.wall:
		var a := pose(actor)
		var b: Dictionary = candidates[hit.actor]
		# Rounding the world transform can put a just-touching pose inside the other mask.
		# Shorten only that segment, retaining its exact sweep witness for contact attacks.
		if Geometry.intersects(a.mask, a.transform, b.mask, b.transform):
			var into := absf(travel.dot(hit.normal))
			var scale := maxf(0.0, 1.0 - SKIN / maxf(into, SKIN))
			travel *= scale
			actor.global_position = origin + travel
	return travel


static func _edge_step(actor: CharacterBody2D, hit: Dictionary, other: Dictionary,
		requested: Vector2, budget: float) -> Vector2:
	var away := actor.global_position - (hit.actor as Node2D).global_position
	# Keep a head-on collision solid. Only steer sideways input past a steep local edge.
	if away.dot(requested) <= -absf(away.cross(requested)):
		return Vector2.ZERO
	var normal: Vector2 = hit.normal
	var axis := normal
	if hit.starting_overlap:
		if normal.dot(away) <= 0.0:
			return Vector2.ZERO
	else:
		if absf(requested.dot(normal)) <= absf(requested.cross(normal)):
			return Vector2.ZERO
		axis = normal.orthogonal()
		if axis.dot(away) < 0.0:
			axis = -axis
	var a: Transform2D = pose(actor).transform
	var b: Transform2D = other.transform
	var first: Rect2 = hit.cell_a
	var second: Rect2 = hit.cell_b
	# Project both actual contact rectangles onto the escape axis. Sweep the distance
	# to the far edge first, then spend any time left moving in the requested direction.
	var distance := axis.dot(b * second.get_center() - a * first.get_center()) \
		+ _radius(first, a, axis) + _radius(second, b, axis)
	# A series of adjacent steps would otherwise consume the entire slide count.
	# Share the remaining frame equally between lateral and forward travel in that case.
	if not hit.starting_overlap:
		distance = maxf(distance, budget * 0.5)
	return (axis * maxf(distance + SKIN, 0.0) + normal * SKIN).limit_length(budget)


static func _radius(rect: Rect2, transform: Transform2D, axis: Vector2) -> float:
	return 0.5 * (absf(axis.dot(transform.x)) * rect.size.x + absf(axis.dot(transform.y)) * rect.size.y)


static func _first_block(actor: CharacterBody2D, motion: Vector2, candidates: Dictionary[Node2D, Dictionary]) -> Dictionary:
	var first: Dictionary = {}
	var wall := actor.move_and_collide(motion, true, SKIN)
	var limit := 1.0
	var remaining := motion
	if wall != null:
		# Native recovery can move off the requested line. Sweep the actual bounded path.
		remaining = wall.get_travel().limit_length(motion.length())
		limit = minf(1.0, remaining.length() / motion.length())
		first = {"actor": null, "position": wall.get_position(), "fraction": limit,
			"normal": wall.get_normal(), "wall": true, "travel": remaining}
	var a := pose(actor)
	if a.is_empty() or limit <= 0.0:
		return first
	var origin_bounds: Rect2 = a.bounds
	var path := _swept_bounds(origin_bounds, remaining)
	for target: Node2D in candidates:
		var b: Dictionary = candidates[target]
		if not path.intersects(b.bounds, true):
			continue
		var hit := Geometry.sweep(a.mask, a.transform, remaining, b.mask, b.transform, false)
		if hit.is_empty():
			continue
		if hit.starting_overlap:
			var separation: Vector2 = (a.bounds as Rect2).get_center() - (b.bounds as Rect2).get_center()
			# A legacy overlap may escape by moving away, while the safe sweep still checks all other bodies.
			if separation.dot(remaining) > 0.0:
				hit = Geometry.sweep(a.mask, a.transform, remaining, b.mask, b.transform, false, true)
				if hit.is_empty():
					continue
		var relative_fraction := float(hit.fraction)
		if not first.is_empty() and relative_fraction >= 1.0:
			continue
		limit *= relative_fraction
		remaining *= relative_fraction
		first = hit
		first.actor = target
		first.fraction = limit
		first.wall = false
		first.travel = remaining
		if limit <= 0.0:
			# Any equally early contact will be considered again on the tangent segment.
			break
		path = _swept_bounds(origin_bounds, remaining)
	return first


static func _swept_bounds(origin: Rect2, travel: Vector2) -> Rect2:
	return origin.merge(Rect2(origin.position + travel, origin.size)).grow(SKIN)


static func capture_pose(art: Sprite2D) -> Dictionary:
	return {"texture": art.texture, "frame": art.frame, "transform": art.transform,
		"flip_h": art.flip_h, "flip_v": art.flip_v}


static func retain_clear_pose(actor: Node2D, art: Sprite2D, old: Dictionary) -> void:
	if art.texture == old.texture and art.frame == old.frame and art.transform.is_equal_approx(old.transform) \
		and art.flip_h == old.flip_h and art.flip_v == old.flip_v:
		return
	var candidate := pose(actor)
	if candidate.is_empty():
		return
	for other: Node2D in actor.get_tree().get_nodes_in_group(BODY_GROUP):
		if other == actor:
			continue
		var target := _nearby_pose(other, candidate.bounds)
		if target.is_empty() or not (candidate.bounds as Rect2).intersects(target.bounds) \
				or not Geometry.intersects(candidate.mask, candidate.transform, target.mask, target.transform):
			continue
		# A pre-existing overlap must never authorize a deeper one on the next frame.
		_restore_pose(art, old)
		return


static func _restore_pose(art: Sprite2D, saved: Dictionary) -> void:
	art.texture = saved.texture
	art.frame = saved.frame
	art.transform = saved.transform
	art.flip_h = saved.flip_h
	art.flip_v = saved.flip_v
