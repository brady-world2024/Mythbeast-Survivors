extends SceneTree

const HEALTH := preload("res://features/combat/health.gd")
const SERVICE := preload("res://core/persistence/progression_service.gd")
const COMFORT := preload("res://features/presentation/comfort.gd")
const APP := preload("res://core/app/app.tscn")
const HAPTICS_PATH := "res://features/presentation/combat_haptics.gd"
const ARENA := preload("res://features/levels/whispering_grove/whispering_grove.tscn")

var _checks := 0
var _failures := 0
var _now := 1100
var _vibrations: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_health()
	_check_haptics()
	_check_preferences()
	await _check_settings_route()
	await _check_arena_feedback()
	print("Authoritative feedback smoke: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _check_health() -> void:
	var health := HEALTH.new()
	root.add_child(health)
	var applied: Array[int] = []
	var resolved: Array = []
	var restorations: Array[int] = []
	health.damaged.connect(applied.append)
	_check(health.has_signal("damage_resolved") and health.has_signal("healed"), "Health exposes resolved damage and actual restoration")
	if health.has_signal("damage_resolved"):
		health.connect("damage_resolved", resolved.append)
		health.connect("healed", restorations.append)
	health.configure(10)
	var initial: Variant = health.call("damage", 7)
	var heal: Variant = health.call("heal", 40)
	var overkill: Variant = health.call("damage", 20)
	_check(initial != null and initial.actual == 7 and initial.before == 10 and initial.after == 3,
		"Resolved damage reports actual HP removed")
	_check(heal == 7 and restorations == [7], "Healing reports actual capped HP restored")
	_check(overkill != null and overkill.actual == 10 and overkill.calculated == 20 and overkill.lethal,
		"A lethal overkill reports remaining HP, not nominal damage")
	var after_death: Variant = health.call("damage", 1)
	_check(after_death != null and not after_death.accepted and after_death.reason == &"dead" and applied == [7, 10],
		"Damage to a dead target is rejected without a legacy injury signal")
	_check(resolved.size() == 3, "One health resolution is emitted per request")
	if health.has_method("reject_damage"):
		health.configure(10)
		var rejection: Variant = health.call("reject_damage", 5, &"invulnerable", {"attack_id": 33})
		_check(not rejection.accepted and rejection.actual == 0 and rejection.before == 10 and rejection.after == 10
			and rejection.context.attack_id == 33 and health.current == 10, "A combat rejection records context without injury")
		var miss: Variant = health.call("damage", 5, {"contact_confirmed": false, "attack_id": 34})
		_check(not miss.accepted and miss.reason == &"miss" and health.current == 10 and applied == [7, 10],
			"An explicitly unconfirmed contact cannot remove HP")
	health.free()


func _check_haptics() -> void:
	if not _check(ResourceLoader.exists(HAPTICS_PATH), "A bounded haptic controller is available"):
		return
	var script := load(HAPTICS_PATH) as Script
	var haptics: RefCounted = script.new(_vibrations.append, func() -> int: return _now)
	haptics.set("enabled", true)
	_check(bool(haptics.call("request", &"player_damage")) and _vibrations == [30], "A real injury profile makes a 30 ms request")
	_now += 50
	_check(not bool(haptics.call("request", &"player_damage")) and _vibrations == [30], "Rapid normal injuries are throttled")
	_now += 30
	_check(bool(haptics.call("request", &"boss_impact")) and _vibrations == [30, 70], "A higher priority impact can pass the shorter interval")
	_now += 200
	haptics.set("enabled", false)
	_check(not bool(haptics.call("request", &"boss_defeat")) and _vibrations.size() == 2, "Vibration preference suppresses requests")
	haptics.set("enabled", true)
	haptics.call("set_suspended", true)
	_check(not bool(haptics.call("request", &"boss_defeat")), "Pause or background suppresses requests")
	haptics.call("set_suspended", false)
	_check(not bool(haptics.call("request", &"healed")) and bool(haptics.call("request", &"boss_defeat"))
		and _vibrations == [30, 70, 100], "No unsupported cue or rejected queue is replayed on resume")


func _check_preferences() -> void:
	var marker := FileAccess.create_temp(FileAccess.WRITE, "mythbeast-feedback", "tmp", true)
	if not _check(marker != null, "Feedback uses an isolated settings file"):
		return
	var path := marker.get_path_absolute() + ".json"
	marker.close()
	var profile := SERVICE.new(path)
	var options := {"vibration": false, "screen_shake": 3, "damage_numbers": false, "hit_flash": false}
	if _check(profile.has_method("feedback_settings"), "The same profile exposes feedback preferences"):
		_check(bool(profile.call("set_settings", 0.2, 0.7, true, options)), "Feedback options save with the existing volumes")
		var reopened := SERVICE.new(path)
		var restored: Dictionary = reopened.call("feedback_settings")
		_check(restored == options and reopened.audio_settings().reduced_effects
			and is_equal_approx(float(reopened.audio_settings().music_volume), 0.2), "Feedback controls survive reload without losing previous settings")
		_check(reopened.set_audio(0.3, 0.6) and reopened.call("feedback_settings") == options,
			"Legacy audio-only writes preserve the selected feedback preferences")
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(path + suffix)


func _check_settings_route() -> void:
	var marker := FileAccess.create_temp(FileAccess.WRITE, "mythbeast-feedback-ui", "tmp", true)
	if not _check(marker != null, "Settings route has an isolated profile"):
		return
	var path := marker.get_path_absolute() + ".json"
	marker.close()
	var view := SubViewport.new()
	view.size = Vector2i(360, 620)
	root.add_child(view)
	var app := APP.instantiate()
	app.set("save_path", path)
	app.set("_audio_enabled", false)
	view.add_child(app)
	await process_frame
	(app.find_child("Settings", true, false) as Button).pressed.emit()
	for frame in range(4):
		await process_frame
	var vibration := app.find_child("Vibration", true, false) as CheckButton
	var damage_numbers := app.find_child("DamageNumbers", true, false) as CheckButton
	var hit_flash := app.find_child("HitFlash", true, false) as CheckButton
	var shake := app.find_child("ScreenShake", true, false) as OptionButton
	var scroll := app.find_child("Scroll", true, false) as ScrollContainer
	var back := app.find_child("Back", true, false) as Button
	if _check(vibration != null and damage_numbers != null and hit_flash != null and shake != null,
			"Settings exposes all four feedback controls"):
		_check(vibration.size.y >= 56 and damage_numbers.size.y >= 56 and hit_flash.size.y >= 56 and shake.size.y >= 56,
			"Feedback controls have portrait touch-sized hit targets")
		_check(not scroll.get_h_scroll_bar().visible and Rect2(Vector2.ZERO, Vector2(view.size)).encloses(back.get_global_rect()),
			"The compact view keeps a fixed reachable Back button and no side scroll")
		_check(shake.item_count == 4 and shake.selected == 1 and vibration.button_pressed and damage_numbers.button_pressed
			and hit_flash.button_pressed, "The default screen shake and enabled feedback are reflected by Settings")
		vibration.button_pressed = false
		damage_numbers.button_pressed = false
		hit_flash.button_pressed = false
		shake.select(3)
		shake.item_selected.emit(3)
		back.pressed.emit()
		for frame in range(4):
			await process_frame
		_check(SERVICE.new(path).feedback_settings() == {"vibration": false, "screen_shake": 3,
			"damage_numbers": false, "hit_flash": false}, "Leaving Settings saves the edited feedback controls")
	view.queue_free()
	await process_frame
	COMFORT.apply({})
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(path + suffix)


func _check_arena_feedback() -> void:
	var arena := ARENA.instantiate()
	root.add_child(arena)
	arena.get_node("%WaveSpawner").stop()
	var hero := arena.get_node("%Player")
	var feedback := arena.get_node("%CombatFeedback")
	var hud := arena.get_node("%HUD")
	_vibrations.clear()
	_now = 3000
	if _check(feedback.has_method("configure_haptics"), "The arena's real feedback supports an isolated device adapter"):
		feedback.call("configure_haptics", _vibrations.append, func() -> int: return _now)
		hero.call("receive_damage", 8)
		hero.call("receive_damage", 8)
		var shown: Array = feedback.get("_accents")
		_check(shown.size() == 1 and shown[0].amount == 8 and _vibrations == [30],
			"Only an accepted hit emits an injury number and vibration when the next hit is invulnerable")
		var health := hud.get_node("%Health") as ProgressBar
		var trail := hud.get_node_or_null("%HealthTrail") as ProgressBar
		_check(health.value == 92.0 and trail != null and trail.value == 100.0, "True HP updates immediately while the damage trail holds")
		hero.get_node("Health").call("heal", 22)
		_check(health.value == 100.0 and shown.size() == 2 and shown[1].amount == 8 and shown[1].style == &"heal"
			and _vibrations == [30], "Observed healing reflects actual restored HP, without vibration")
		hero.get_node("Health").call("heal", 22)
		_check(shown.size() == 2, "An unchanged full HP value produces no healing accent")
		arena.call("_set_paused", true)
		_now += 220
		_check(not bool(feedback.call("request_haptic", &"boss_impact")), "The actual pause route blocks vibration requests")
		arena.call("_set_paused", false)
	arena.queue_free()
	await process_frame


func _check(ok: bool, description: String) -> bool:
	_checks += 1
	if not ok:
		_failures += 1
		printerr(description)
	return ok
