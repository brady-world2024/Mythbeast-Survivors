extends SceneTree
## Development-only diagnostics. Run with an optional output directory for repeatable captures.

const Mask := preload("res://features/combat/silhouette/alpha_mask.gd")
const Geometry := preload("res://features/combat/silhouette/silhouette_geometry.gd")


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var lab := Laboratory.new()
	root.add_child(lab)
	var ready := lab.set_up()
	if not ready:
		printerr("Silhouette laboratory could not reproduce all three required cases.")
		quit(1)
		return
	print("Silhouette laboratory: authored near miss, authored overlap, transparent hole, and continuous crossing verified.")
	var arguments := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or arguments.has("--verify"):
		quit()
		return
	if arguments.is_empty():
		return
	var output := arguments[0]
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		printerr("Silhouette laboratory could not create the capture directory.")
		quit(1)
		return
	for state in [false, true]:
		lab.set_contact(state)
		await process_frame
		await RenderingServer.frame_post_draw
		var name := "silhouette-lab-contact.png" if state else "silhouette-lab-near-miss.png"
		var destination := output.path_join(name)
		var capture := root.get_texture().get_image()
		if capture == null or capture.save_png(destination) != OK:
			printerr("Silhouette laboratory could not write " + destination)
			quit(1)
			return
		print("Silhouette laboratory capture: " + destination)
	quit()


class Laboratory extends Node2D:
	const DESIGN := Vector2(540.0, 960.0)
	const HERO_PATH := "res://assets/characters/bram.svg"
	const ENEMY_PATH := "res://assets/creatures/glimmer_bat.svg"

	const BACKGROUND := Color("#101927")
	const PANEL := Color("#192538")
	const PANEL_BORDER := Color("#344963")
	const MAIN := Color("#edf4ff")
	const SUBTLE := Color("#a6bad4")
	const HERO := Color("#5ae1bb")
	const OPPONENT := Color("#f4ce79")
	const PROJECTILE := Color("#91caff")
	const CONTACT := Color("#f69d91")

	var _hero_texture: Texture2D
	var _enemy_texture: Texture2D
	var _hero_mask: Mask
	var _enemy_mask: Mask
	var _ring: Mask
	var _bolt: Mask
	var _shard: Mask
	var _hero_outline := PackedVector2Array()
	var _enemy_outline := PackedVector2Array()
	var _hero_pose: Transform2D
	var _enemy_pose: Transform2D
	var _contact_pose: Transform2D
	var _near_miss_pose: Transform2D
	var _ring_pose: Transform2D
	var _hole_probe: Transform2D
	var _projectile_pose: Transform2D
	var _projectile_travel := Vector2(282.0, 0.0)
	var _shard_pose: Transform2D
	var _swept_contact: Dictionary
	var _author_contact: Dictionary
	var _source_overlay := true

	func set_up() -> bool:
		_hero_texture = load(HERO_PATH) as Texture2D
		_enemy_texture = load(ENEMY_PATH) as Texture2D
		if _hero_texture == null or _enemy_texture == null:
			return false
		var hero_image := _hero_texture.get_image()
		var enemy_image := _enemy_texture.get_image()
		_hero_mask = Mask.from_image(hero_image)
		_enemy_mask = Mask.from_image(enemy_image)
		_hero_outline = _outline(hero_image)
		_enemy_outline = _outline(enemy_image)
		_hero_pose = _centered(_hero_mask, Vector2(195, 271), 0.56)
		if not _find_authored_pair():
			return false

		_ring = Mask.from_image(_pattern([
			"..xxxxxxxxxxxx..", ".xxxxxxxxxxxxxx.", "xxx..........xxx", "xx............xx",
			"xx............xx", "xx............xx", "xx............xx", "xxx..........xxx",
			".xxxxxxxxxxxxxx.", "..xxxxxxxxxxxx..",
		]))
		_bolt = Mask.from_image(_pattern(["..xx.", "xxxxx", ".xxx."]))
		_shard = Mask.from_image(_pattern([".x.", ".x.", "xxx", ".x.", ".x.", ".x.", ".x."]))
		_ring_pose = _centered(_ring, Vector2(270, 524), 11.0)
		_hole_probe = _centered(_bolt, Vector2(270, 524), 7.0)
		var passes_hole := Geometry.overlap(_ring, _ring_pose, _bolt, _hole_probe).is_empty()
		var broad_hole: Rect2 = _ring_pose * _ring.bounds
		broad_hole = broad_hole.intersection(_hole_probe * _bolt.bounds)

		_projectile_pose = _centered(_bolt, Vector2(126, 768), 7.0)
		_shard_pose = _centered(_shard, Vector2(303, 767), 10.0, -0.25)
		_swept_contact = Geometry.sweep(_bolt, _projectile_pose, _projectile_travel, _shard, _shard_pose)
		var end := _projectile_pose
		end.origin += _projectile_travel
		var endpoints_miss := Geometry.overlap(_bolt, _projectile_pose, _shard, _shard_pose).is_empty() \
			and Geometry.overlap(_bolt, end, _shard, _shard_pose).is_empty()
		set_contact(false)
		_fit_view()
		get_viewport().size_changed.connect(_fit_view)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return passes_hole and broad_hole.has_area() and endpoints_miss and not _swept_contact.is_empty()

	func set_contact(active: bool) -> void:
		_enemy_pose = _contact_pose if active else _near_miss_pose
		_update_author_contact()

	func _find_authored_pair() -> bool:
		var found_miss := false
		var hero_bounds: Rect2 = _hero_pose * _hero_mask.bounds
		for y in [224.0, 231.0, 238.0, 245.0, 252.0, 217.0]:
			for x in range(295, 223, -2):
				var pose := _centered(_enemy_mask, Vector2(x, y), 1.16)
				if not hero_bounds.intersects(pose * _enemy_mask.bounds):
					continue
				var hit := Geometry.overlap(_hero_mask, _hero_pose, _enemy_mask, pose)
				if hit.is_empty():
					_near_miss_pose = pose
					found_miss = true
				elif found_miss:
					pose.origin.x -= 12.0
					_contact_pose = pose
					return not Geometry.overlap(_hero_mask, _hero_pose, _enemy_mask, pose).is_empty()
		return false

	func _unhandled_key_input(event: InputEvent) -> void:
		if not event is InputEventKey or not event.pressed or event.echo:
			return
		match event.keycode:
			KEY_F3:
				_source_overlay = not _source_overlay
				queue_redraw()
			KEY_SPACE:
				set_contact(_author_contact.is_empty())
			KEY_LEFT:
				_enemy_pose.origin.x -= 2.0
				_update_author_contact()
			KEY_RIGHT:
				_enemy_pose.origin.x += 2.0
				_update_author_contact()
			_:
				return
		get_viewport().set_input_as_handled()

	func _update_author_contact() -> void:
		_author_contact = Geometry.overlap(_hero_mask, _hero_pose, _enemy_mask, _enemy_pose)
		queue_redraw()

	func _fit_view() -> void:
		var visible := get_viewport_rect().size
		var factor := minf(visible.x / DESIGN.x, visible.y / DESIGN.y)
		scale = Vector2.ONE * factor
		position = (visible - DESIGN * factor) * 0.5

	func _draw() -> void:
		if _hero_mask == null:
			return
		draw_rect(Rect2(Vector2.ZERO, DESIGN), BACKGROUND)
		_text(Vector2(24, 47), "Silhouette Collision Lab", 30)
		_text(Vector2(24, 76), "Live queries against full-resolution source alpha", 15, SUBTLE)

		_panel(Rect2(20, 103, 500, 290))
		_text(Vector2(37, 139), "Authored body silhouettes", 20)
		_text(Vector2(37, 165), "Bram and Glimmer Bat", 14, SUBTLE)
		_art(_hero_texture, _hero_mask, _hero_outline, _hero_pose, HERO)
		_art(_enemy_texture, _enemy_mask, _enemy_outline, _enemy_pose, OPPONENT)
		_bounds(_hero_mask, _hero_pose, HERO)
		_bounds(_enemy_mask, _enemy_pose, OPPONENT)
		var visible_bounds: Rect2 = _hero_pose * _hero_mask.bounds
		var broad := visible_bounds.intersects(_enemy_pose * _enemy_mask.bounds)
		if _author_contact.is_empty():
			_status(Vector2(38, 378), "Near miss" if broad else "Separated", HERO)
		else:
			_marker(_author_contact.position)
			_status(Vector2(38, 378), "Occupied cells intersect", CONTACT)
		_text(Vector2(321, 373), ("Broad overlap" if broad else "Broad separate"), 14, SUBTLE)

		_panel(Rect2(20, 412, 500, 214))
		_text(Vector2(37, 449), "Transparent internal hole", 20)
		_draw_cells(_ring, _ring_pose, OPPONENT)
		_draw_cells(_bolt, _hole_probe, PROJECTILE)
		_bounds(_ring, _ring_pose, OPPONENT)
		_bounds(_bolt, _hole_probe, PROJECTILE)
		_status(Vector2(38, 598), "Miss", HERO)
		_text(Vector2(149, 593), "A broad overlap does not occupy the hole.", 14, SUBTLE)

		_panel(Rect2(20, 646, 500, 244))
		_text(Vector2(37, 683), "Swept projectile", 20)
		_text(Vector2(37, 708), "Both endpoints miss. The path crosses a real cell.", 14, SUBTLE)
		var start := _projectile_pose * _bolt.bounds.get_center()
		var finish := start + _projectile_travel
		for n in 20:
			var segment := Vector2(6, 0)
			var at := start + Vector2(14 * n, 0)
			draw_line(at, at + segment, Color(PROJECTILE, 0.52), 1.0, true)
		_draw_cells(_bolt, _projectile_pose, PROJECTILE)
		var end := _projectile_pose
		end.origin += _projectile_travel
		_draw_cells(_bolt, end, Color(PROJECTILE, 0.28))
		_draw_cells(_shard, _shard_pose, OPPONENT)
		if not _swept_contact.is_empty():
			var impact := _projectile_pose
			impact.origin += _projectile_travel * _swept_contact.fraction
			_draw_cells(_bolt, impact, Color(PROJECTILE, 0.45))
			_marker(_swept_contact.position)
			_status(Vector2(38, 861), "Hit", CONTACT)
			_text(Vector2(149, 856), "First contact at %.1f%% of the step." % (100.0 * _swept_contact.fraction), 14, SUBTLE)

		_text(Vector2(25, 922), "Space  switch example     Arrows  move bat     F3  toggle overlays", 12, SUBTLE)

	func _panel(rect: Rect2) -> void:
		draw_rect(rect, PANEL, true)
		draw_rect(rect, PANEL_BORDER, false, 1.0)

	func _status(at: Vector2, words: String, tint: Color) -> void:
		draw_circle(at + Vector2(4, -10), 4.0, tint, true, -1.0, true)
		_text(at + Vector2(17, -5), words, 16, tint)

	func _text(at: Vector2, words: String, size: int, color: Color = MAIN) -> void:
		draw_string(ThemeDB.fallback_font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

	func _marker(at: Vector2) -> void:
		draw_circle(at, 7.0, Color(CONTACT, 0.34), true, -1.0, true)
		draw_arc(at, 8.0, 0.0, TAU, 24, CONTACT, 2.0, true)
		draw_line(at - Vector2(11, 0), at + Vector2(11, 0), CONTACT, 1.0, true)
		draw_line(at - Vector2(0, 11), at + Vector2(0, 11), CONTACT, 1.0, true)

	func _art(texture: Texture2D, mask: Mask, outline: PackedVector2Array, pose: Transform2D, tint: Color) -> void:
		draw_set_transform_matrix(pose)
		draw_texture(texture, Vector2.ZERO)
		if _source_overlay:
			for occupied in mask.rectangles:
				draw_rect(occupied, Color(tint, 0.17))
			draw_multiline(outline, tint, -1.0)
		draw_set_transform_matrix(Transform2D.IDENTITY)

	func _draw_cells(mask: Mask, pose: Transform2D, tint: Color) -> void:
		draw_set_transform_matrix(pose)
		for occupied in mask.rectangles:
			draw_rect(occupied, Color(tint, tint.a * 0.36))
			draw_rect(occupied, tint, false, -1.0)
		draw_set_transform_matrix(Transform2D.IDENTITY)

	func _bounds(mask: Mask, pose: Transform2D, tint: Color) -> void:
		if not _source_overlay:
			return
		var bounds: Rect2 = pose * mask.bounds
		var corners := [bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end,
			Vector2(bounds.position.x, bounds.end.y)]
		for index in corners.size():
			draw_dashed_line(corners[index], corners[(index + 1) % corners.size()], Color(tint, 0.7), 1.0, 5.0)

	func _centered(mask: Mask, center: Vector2, scale_factor: float, turn: float = 0.0) -> Transform2D:
		var pose := Transform2D(turn, Vector2.ONE * scale_factor, 0.0, Vector2.ZERO)
		pose.origin = center - pose.basis_xform(mask.bounds.get_center())
		return pose

	func _pattern(rows: Array[String]) -> Image:
		var image := Image.create_empty(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] == "x":
					image.set_pixel(x, y, Color.WHITE)
		return image

	func _outline(image: Image) -> PackedVector2Array:
		var result := PackedVector2Array()
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x, y).a <= 0.5:
					continue
				var point := Vector2(x, y)
				if not _occupied(image, x - 1, y):
					result.append(point)
					result.append(point + Vector2.DOWN)
				if not _occupied(image, x + 1, y):
					result.append(point + Vector2.RIGHT)
					result.append(point + Vector2.ONE)
				if not _occupied(image, x, y - 1):
					result.append(point)
					result.append(point + Vector2.RIGHT)
				if not _occupied(image, x, y + 1):
					result.append(point + Vector2.DOWN)
					result.append(point + Vector2.ONE)
		return result

	func _occupied(image: Image, x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height() \
			and image.get_pixel(x, y).a > 0.5
