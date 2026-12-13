extends SceneTree
## Launches the real app with a disposable profile and an opt-in F3 collision overlay.

const Fixture := preload("res://tests/support/app_fixture.gd")
const Store := preload("res://core/persistence/save_store.gd")
const Arena := preload("res://features/levels/whispering_grove/whispering_grove.gd")
const Silhouette := preload("res://features/combat/silhouette/combat_silhouette.gd")
const Health := preload("res://features/combat/health.gd")
const DamageResult := preload("res://features/combat/damage_result.gd")
const Projectile := preload("res://features/combat/projectile.gd")

var _app: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := Fixture.isolated_path()
	var profile := Store.default_snapshot()
	profile.character_progress.unlocked_characters = ["aster", "bram", "lumi"]
	profile.profile.best_records = {
		"whispering_grove": {"normal": {"clears": 1, "enemies_defeated": 0,
			"highest_level": 1, "survival_seconds": 180.0}},
	}
	if not Store.new(path).save_snapshot(profile):
		printerr("The collision overlay needs a writable disposable profile.")
		quit(1)
		return
	node_added.connect(_mount)
	_app = Fixture.instantiate(path)
	root.add_child(_app)
	if OS.get_cmdline_user_args().has("--verify"):
		_verify.call_deferred()


func _mount(node: Node) -> void:
	if node is Arena:
		_attach.call_deferred(node)


func _attach(arena: Arena) -> void:
	if is_instance_valid(arena) and arena.is_inside_tree():
		var overlay := Overlay.new()
		overlay.name = "SilhouetteOverlay"
		arena.get_node("World").add_child(overlay)


func _verify() -> void:
	await process_frame
	var ready: bool = _app.call("_start_run", &"whispering_grove", &"normal", &"aster")
	await process_frame
	await process_frame
	var overlay := _app.find_child("SilhouetteOverlay", true, false) as Overlay
	if not ready or not is_instance_valid(overlay) or overlay.visible:
		printerr("The live collision overlay did not attach in its default hidden state.")
		quit(1)
		return
	overlay.show()
	overlay._observe()
	var player := _app.find_child("Player", true, false)
	var health := player.get_node("Health") as Health
	health.damage(4, {"category": &"verification", "position": player.global_position})
	health.reject_damage(4, &"invulnerable")
	var taken := overlay.records.size() == 2 and overlay.records[0].actual == 4 and overlay.records[1].actual == 0
	print("Live collision overlay: %d checks, %d failures" % [3, int(not taken)])
	_app.call("request_quit", int(not taken))


class Overlay extends Node2D:
	const BORDER := Color("#77b9ff")
	const OCCUPIED := Color(0.26, 0.86, 0.61, 0.29)
	const CORE := Color(1.0, 0.3, 0.28, 0.65)
	const CONTACT := Color("#ffe18f")
	const REJECTED := Color("#b0b8c3")
	const RECORD_LIMIT := 12

	var records: Array[DamageResult] = []

	func _ready() -> void:
		z_index = 30
		hide()

	func _unhandled_key_input(event: InputEvent) -> void:
		if event is InputEventKey and event.keycode == KEY_F3 and event.pressed and not event.echo:
			visible = not visible
			queue_redraw()
			get_viewport().set_input_as_handled()

	func _process(_delta: float) -> void:
		if visible:
			_observe()
			queue_redraw()

	func _observe() -> void:
		for actor: Node2D in get_tree().get_nodes_in_group(Silhouette.BODY_GROUP):
			var health := actor.get_node_or_null("Health") as Health
			if health != null and not health.damage_resolved.is_connected(_resolved):
				health.damage_resolved.connect(_resolved)

	func _resolved(result: DamageResult) -> void:
		if not visible:
			return
		if records.size() == RECORD_LIMIT:
			records.pop_front()
		records.append(result)

	func _draw() -> void:
		for actor: Node2D in get_tree().get_nodes_in_group(Silhouette.BODY_GROUP):
			var body := Silhouette.pose(actor)
			if body.is_empty():
				continue
			draw_rect(body.bounds, BORDER, false, 1.5)
			_draw_mask(body.mask.rectangles, body.transform, OCCUPIED)
		for group in [&"arcane_bolts", &"thorn_projectiles", &"enemy_projectiles"]:
			for node in get_tree().get_nodes_in_group(group):
				var shot := node as Projectile
				if shot == null or shot.core_texture == null or shot.velocity.is_zero_approx():
					continue
				var core := shot._core_pose()
				core.origin -= core.basis_xform(shot.core_texture.get_size() * 0.5)
				var mask := Silhouette.texture_mask(shot.core_texture)
				_draw_mask(mask.rectangles, shot.global_transform * core, CORE)
		for result in records:
			var point: Vector2 = result.context.get("position", Vector2.INF)
			if not point.is_finite():
				continue
			var tint := CONTACT if result.accepted else REJECTED
			draw_arc(point, 6.0, 0.0, TAU, 18, tint, 2.0, true)
		_draw_records()

	func _draw_mask(rectangles: Array[Rect2], pose: Transform2D, tint: Color) -> void:
		draw_set_transform_matrix(pose)
		for occupied in rectangles:
			draw_rect(occupied, tint)
		draw_set_transform_matrix(Transform2D.IDENTITY)

	func _draw_records() -> void:
		var font := ThemeDB.fallback_font
		var bounds := get_canvas_transform().affine_inverse() * get_viewport_rect()
		var origin := bounds.position + Vector2(15, bounds.size.y - 30)
		draw_string_outline(font, origin, "F3  Collision overlay", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color.BLACK)
		draw_string(font, origin, "F3  Collision overlay", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		for index in mini(records.size(), 4):
			var result := records[records.size() - 1 - index]
			var label := "%s #%s · %s %d/%d" % [result.context.get("category", &"damage"),
				result.context.get("attack_id", "-"), result.reason, result.actual, result.requested]
			var at := origin - Vector2(0, 19 * (index + 1))
			var tint := CONTACT if result.accepted else REJECTED
			draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color.BLACK)
			draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tint)
