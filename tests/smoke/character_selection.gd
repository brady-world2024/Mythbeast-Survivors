extends SceneTree

const Roster := preload("res://data/character_roster.gd")
const SCREEN := "res://ui/screens/character_select.tscn"

var _checks := 0
var _failures := 0
var _viewport: SubViewport


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene := load(SCREEN) as PackedScene if ResourceLoader.exists(SCREEN) else null
	if _check(scene != null, "The Character Selection scene is available"):
		await _check_selection(scene)
	print("Character selection smoke: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check_selection(scene: PackedScene) -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(540, 960)
	root.add_child(_viewport)
	var screen := scene.instantiate() as Control
	var unlocked: Array[StringName] = [&"aster"]
	screen.call("configure", Roster.new().characters(), unlocked, &"aster", 75)
	var requests: Array = []
	screen.connect("select_requested", func(id: StringName): requests.append(id))
	screen.connect("unlock_requested", func(id: StringName, cost: int): requests.append([id, cost]))
	screen.connect("continue_requested", func(): requests.append(&"continue"))
	screen.connect("back_requested", func(): requests.append(&"back"))
	_viewport.add_child(screen)
	await _layout()

	var aster := _button(screen, "Aster")
	var bram := _button(screen, "Bram")
	var lumi := _button(screen, "Lumi")
	var action := _button(screen, "HeroAction")
	var advance := _button(screen, "Continue")
	var back := _button(screen, "Back")
	if not _check([aster, bram, lumi, action, advance, back].all(func(button: Button): return button != null),
			"The three roster cards and their actions are available"):
		return
	_check(_text(screen, "Heading") == "Choose Your Hero" and _text(screen, "Subtitle") == "Every hero has a different way to survive.",
		"The hero screen has its English title and subtitle")
	_check(_text(screen, "HeroName") == "Aster" and _text(screen, "TalentName") == "Starlit Echo"
		and _text(screen, "StartingAbilities").contains("Arcane Bolt") and action.text == "Selected"
		and not advance.disabled, "Selected Aster restores the correct portrait details and can continue")
	_check(bram.accessibility_description.contains("Locked") and lumi.accessibility_description.contains("Locked"),
		"Bram and Lumi announce their locked state before preview")
	_tap(bram)
	await _layout()
	_check(requests.is_empty() and unlocked == [&"aster"] and _text(screen, "HeroName") == "Bram"
		and _text(screen, "TalentName") == "Rooted Courage" and _text(screen, "StartingAbilities").contains("Spirit Blades"),
		"A real touch previews locked Bram without selecting or purchasing")
	_check(advance.disabled and action.text == "Unlock — 75 Star Essence", "Locked Bram cannot continue and shows the authored cost")
	_click(action)
	_click(action)
	await _layout()
	_check(requests == [[&"bram", 75]] and advance.disabled, "Repeated clicks request the previewed unlock once before a refresh")
	unlocked.append(&"bram")
	screen.call("refresh", unlocked, &"aster", 0)
	await _layout()
	_check(action.text == "Select Hero" and advance.disabled and _text(screen, "HeroName") == "Bram",
		"An external unlock refresh preserves Bram's preview without changing the selected hero")
	_tap(action)
	await _layout()
	_check(requests == [[&"bram", 75], &"bram"] and advance.disabled, "Selecting unlocked Bram waits for authoritative confirmation")
	screen.call("refresh", unlocked, &"bram", 0)
	await _layout()
	_click(advance)
	await _layout()
	_check(requests.back() == &"continue", "The ready selected hero can advance via the real footer button")
	_click(lumi)
	await _layout()
	var starters := _text(screen, "StartingAbilities")
	_check(_text(screen, "HeroName") == "Lumi" and _text(screen, "TalentName") == "Companion Bond"
		and starters.contains("Thorn Volley") and starters.contains("Healing Sprite")
		and action.text == "Unlock — 100 Star Essence" and advance.disabled, "Lumi shows both starters and her locked action")

	var safe := screen.find_child("SafeArea", true, false) as Control
	var scroll := screen.find_child("DetailsScroll", true, false) as ScrollContainer
	for size in [Vector2i(540, 960), Vector2i(390, 844), Vector2i(414, 896), Vector2i(360, 800)]:
		_viewport.size = size
		await _layout()
		_check(_portrait_fits(safe, [aster, bram, lumi, back, advance], action, scroll),
			"Roster, scrollable unlock action, and fixed footer remain usable at %s" % size)
	safe.add_theme_constant_override(&"margin_top", 72)
	safe.add_theme_constant_override(&"margin_bottom", 64)
	await _layout()
	_check(_portrait_fits(safe, [aster, bram, lumi, back, advance], action, scroll),
		"A compact portrait keeps its footer and details inside simulated cutout and home insets")
	var emulate_touch := Input.emulate_touch_from_mouse
	Input.emulate_touch_from_mouse = true
	for swipe in 4:
		_scroll_touch(scroll)
		await _layout()
	Input.emulate_touch_from_mouse = emulate_touch
	_check(scroll.scroll_vertical > 0 and scroll.get_global_rect().encloses(action.get_global_rect()),
		"Dragging the compact details exposes the unlock button")
	_tap(action)
	await _layout()
	_check(requests.back() == [&"lumi", 100], "The scrolled unlock action receives a real touch at 360 × 800")
	screen.call("refresh", unlocked, &"bram", 0, &"unaffordable")
	await _layout()
	var status := screen.find_child("Status", true, false) as Label
	_check(status.text == "Not enough Star Essence." and status.visible
		and _viewport.get_visible_rect().encloses(status.get_global_rect()), "An unlock error stays visible above the footer in a compact portrait")
	screen.call("refresh", unlocked, &"bram", 0, &"save_failed")
	await _layout()
	_check(status.text == "Your progress couldn't be saved. Please try again." and status.visible,
		"A failed unlock save uses the required English message")
	_tap(back)
	await _layout()
	_check(requests.back() == &"back", "A real touch can navigate back from the compact portrait footer")
	_viewport.queue_free()
	await process_frame


func _portrait_fits(safe: Control, buttons: Array[Button], action: Button, scroll: ScrollContainer) -> bool:
	var content := safe.get_child(0) as Control
	var safe_rect := content.get_global_rect()
	var viewport_rect := _viewport.get_visible_rect()
	if not viewport_rect.grow(0.5).encloses(safe_rect) or scroll.get_global_rect().size.y < 56.0:
		return false
	for button in buttons:
		if button.size.y < 56.0 or not safe_rect.grow(0.5).encloses(button.get_global_rect()):
			return false
	return action.size.y >= 56.0 and action.get_combined_minimum_size().x <= action.size.x \
		and action.get_global_rect().end.x <= scroll.get_global_rect().end.x + 0.5


func _tap(button: Button) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = button.get_global_rect().get_center()
		event.pressed = pressed
		_viewport.push_input(event, true)


func _click(button: Button) -> void:
	for pressed in [true, false]:
		_viewport.push_input(_mouse_button(button.get_global_rect().get_center(), pressed), true)


func _mouse_button(position: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	return event


func _scroll_touch(scroll: ScrollContainer) -> void:
	var area := scroll.get_global_rect()
	var start := Vector2(area.get_center().x, area.position.y + area.size.y * 0.8)
	# ScrollContainer handles the mouse events that Godot normally emulates from mobile touch.
	_viewport.push_input(_mouse_button(start, true), true)
	for step in range(1, 6):
		var drag := InputEventMouseMotion.new()
		drag.relative = Vector2(0, -28)
		drag.position = start + drag.relative * step
		drag.global_position = drag.position
		drag.button_mask = MOUSE_BUTTON_MASK_LEFT
		_viewport.push_input(drag, true)
	_viewport.push_input(_mouse_button(start + Vector2(0, -140), false), true)


func _button(screen: Control, node_name: String) -> Button:
	return screen.find_child(node_name, true, false) as Button


func _text(screen: Control, node_name: String) -> String:
	var label := screen.find_child(node_name, true, false) as Label
	return label.text if label != null else ""


func _layout() -> void:
	for frame in 5:
		await process_frame


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition
