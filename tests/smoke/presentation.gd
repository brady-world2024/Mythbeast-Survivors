extends SceneTree

const Arena := preload("res://features/levels/whispering_grove/whispering_grove.tscn")
const Comfort = preload("res://features/presentation/comfort.gd")
const Silhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")

class CueRecorder extends Node:
	var calls: Array[StringName] = []

	func play_cue(cue: StringName) -> void:
		calls.append(cue)

var _arena: Node
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var cues := CueRecorder.new()
	cues.add_to_group(&"audio_feedback")
	root.add_child(cues)
	Comfort.reduced_effects = false
	_arena = _fresh_arena()
	var hero := _arena.get_node("%Player")
	var feedback := _arena.get_node("%CombatFeedback")
	var camera := _arena.get_node("World/Camera2D") as Camera2D
	var health := hero.get_node("Health")
	var abilities: Node = hero.get("abilities")

	hero.call("receive_damage", 10)
	_check(cues.calls.count(&"player_hit") == 1 and not cues.calls.has(&"guard"),
		"An unmitigated hit gives ordinary feedback without a shield cue")
	var active: Array = feedback.get("_accents")
	_check(active.size() == 1 and int(active[0].amount) == 10, "The damage number represents the applied Health event")
	feedback.call("hit", hero, 3, true)
	_check(active.size() == 1 and int(active[0].amount) == 13, "Close hits on one actor combine into one accent")
	for index in range(36):
		feedback.call("sparkle", Vector2(index * 8.0, 0), false)
	_check(active.size() == 24, "A busy frame is bounded to 24 reusable accents")
	_check(active.any(func(item): return item.style == &"injury"),
		"Pickup sparkles cannot evict the player's damage number")
	abilities.call("apply_upgrade", &"healing_sprite")
	var sprite: Node = abilities.call("effect_for", &"healing_sprite")
	if sprite != null:
		sprite.call("_try_heal")
		_check(cues.calls.count(&"heal") == 1 and not cues.calls.has(&"xp_pickup"),
			"Healing Sprite plays one heal cue and no pickup cue")
		_check(active.any(func(item): return item.style == &"heal"),
			"A player heal keeps its place when sparkles fill the buffer")
	else:
		_check(false, "Healing Sprite resolves through the player's Health")
	_check_labels(feedback, hero)
	var attacker := preload("res://features/enemies/forest_slime.tscn").instantiate() as Node2D
	attacker.position = hero.position + Vector2(0, -148)
	hero.get_parent().add_child(attacker)
	var attacker_rect: Rect2 = feedback.global_transform.affine_inverse() * Silhouette.bounds(attacker)
	var near_labels: Array = feedback.call("_layout_labels")
	_check(near_labels.size() == 2, "Both HP changes remain readable in close combat")
	for label in near_labels:
		_check(not attacker_rect.intersects(label.rect), "Player numbers stay off an adjacent enemy's face")
	attacker.free()

	feedback.call("impact", 3.0)
	await _ticks(2)
	_check(camera.offset.length() > 0.0 and camera.offset.length() <= 4.3, "Boss impact offers a small optional camera accent")
	_arena.call("_set_paused", true)
	var view_age := float(active.back().age)
	await _ticks(6)
	_check(paused and float(active.back().age) == view_age and camera.offset == Vector2.ZERO,
		"Pause freezes world accents and clears camera movement")
	_arena.call("_set_paused", false)
	await _ticks(35)
	_check(active.is_empty() and not feedback.is_processing(), "Expired accents stop driving world redraw")

	abilities.call("apply_upgrade", &"iron_guard")
	var before_guard := int(health.get("current"))
	hero.call("receive_damage", 10)
	_check(int(health.get("current")) == before_guard - 9 and cues.calls.count(&"guard") == 1,
		"Iron Guard pulses and sounds only for a hit that it reduces")
	Comfort.reduced_effects = true
	await _ticks(36)
	hero.call("receive_damage", 10)
	feedback.call("impact", 3.0)
	await _ticks(2)
	_check(active.is_empty() and camera.offset == Vector2.ZERO and int(health.get("current")) == before_guard - 18,
		"Reduced Effects skips optional accents without changing damage")

	var observed_counts: Array[int] = []
	if not "--gate" in OS.get_cmdline_user_args():
		for run in range(4):
			var previous := _arena
			_arena.queue_free()
			await process_frame
			_arena = _fresh_arena()
			await _ticks(3)
			observed_counts.append(get_node_count())
			_check(not is_instance_valid(previous), "Replacing a run releases its visual nodes")
		_check(observed_counts.min() == observed_counts.max(), "Four fresh runs retain a stable active node count")
	print("Presentation smoke: %d checks, %d failures, repeated run nodes %s" % [_checks, _failures, str(observed_counts)])
	Comfort.reduced_effects = false
	quit(0 if _failures == 0 else 1)


func _check_labels(feedback: Node2D, hero: Node2D) -> void:
	if not _check(feedback.has_method(&"_layout_labels"),
			"Floating combat labels are placed against the actual silhouette and safe viewport"):
		return
	var hero_bounds := feedback.global_transform.affine_inverse() * Silhouette.bounds(hero)
	var viewport_bounds: Rect2 = feedback.call("_label_viewport")
	var labels: Array = feedback.call("_layout_labels")
	_check(labels.size() == 2, "Both player injury and heal can appear when sparkles fill the buffer")
	for index in labels.size():
		var label: Rect2 = labels[index].rect
		_check(viewport_bounds.encloses(label) and not hero_bounds.intersects(label),
			"A health label stays in the viewport and clear of the character's head")
		for previous in index:
			_check(not label.intersects(labels[previous].rect), "Nearby health labels use distinct positions")


func _fresh_arena() -> Node:
	var arena := Arena.instantiate()
	root.add_child(arena)
	arena.get_node("%WaveSpawner").stop()
	return arena


func _ticks(count: int) -> void:
	for tick in range(count):
		await physics_frame


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition
