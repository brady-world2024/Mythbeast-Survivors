extends Node2D
## Bounded accents from resolved gameplay events. Collision and injury stay in combat.

const Comfort = preload("res://features/presentation/comfort.gd")
const DamageResult = preload("res://features/combat/damage_result.gd")
const Health = preload("res://features/combat/health.gd")
const Haptics = preload("res://features/presentation/combat_haptics.gd")
const Vignette = preload("res://features/presentation/damage_vignette.gd")
const Feedback = preload("res://features/presentation/feedback.gd")

const LIFETIME := 0.55
const MAX_ACCENTS := 24
const MAX_ENEMY_BARS := 14
const ENEMY_BAR_DURATION := 1.5
const GOLD := Color("#ffe5a6")
const CORAL := Color("#f18d86")
const MINT := Color("#b4f1cb")
const INK := Color("#354b45")
const BURGUNDY := Color("#783f53")

class Accent:
	var position: Vector2
	var number_origin: Vector2
	var owner_id: int
	var amount: int
	var color: Color
	var style: StringName
	var age := 0.0

class EnemyBar:
	var actor: Node2D
	var health: Health
	var elite: bool
	var remaining := ENEMY_BAR_DURATION

var camera: Camera2D
var vignette: Vignette

var _accents: Array[Accent] = []
var _enemy_bars: Array[EnemyBar] = []
var _haptics := Haptics.new()
var _suspended := false
var _backgrounded := false
var _shake_time := 0.0
var _shake_duration := 0.0
var _shake_strength := 0.0


func _ready() -> void:
	z_index = 5
	set_process(false)


func configure_haptics(output: Callable, clock: Callable = Callable()) -> void:
	_haptics = Haptics.new(output, clock)
	_haptics.set_suspended(_suspended or _backgrounded)


func bind_hud(control: Control) -> void:
	vignette = Vignette.new()
	vignette.name = "DamageVignette"
	control.add_child(vignette)
	control.move_child(vignette, 0)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_suspended(value: bool) -> void:
	_suspended = value
	_haptics.set_suspended(_suspended or _backgrounded)
	if value:
		_clear_player_effects()


func set_backgrounded(value: bool) -> void:
	_backgrounded = value
	_haptics.set_suspended(_suspended or _backgrounded)
	if value:
		_clear_player_effects()


func _clear_player_effects() -> void:
	clear_shake()
	if is_instance_valid(vignette):
		vignette.clear()


func request_haptic(profile: StringName) -> bool:
	_haptics.enabled = Comfort.vibration
	return _haptics.request(profile)


func resolved_hit(result: DamageResult, actor: Node2D, hero: bool, enemy_health: Health = null,
		elite := false, boss_combat := false) -> void:
	if not result.accepted or _suspended or _backgrounded:
		return
	var contact: Variant = result.context.get("position")
	var where: Vector2 = contact if contact is Vector2 and contact.is_finite() else actor.global_position
	hit(actor, result.actual, hero, where)
	if enemy_health != null and enemy_health.is_alive():
		_track_health(actor, enemy_health, elite)
	if hero:
		var heavy := boss_combat or result.actual * 5 >= _hero_maximum(actor)
		var cue := &"player_heavy_hit" if heavy else &"player_hit"
		Feedback.sound(self, cue)
		request_haptic(&"boss_impact" if boss_combat else (&"heavy_player_damage" if heavy else &"player_damage"))
		impact(4.6 if heavy else 1.8, 0.15 if heavy else 0.09)
		if is_instance_valid(vignette):
			vignette.trigger(heavy)
		return
	var category := StringName(result.context.get("category", &""))
	var cue := &"melee_hit" if category == &"melee" else &"enemy_hit"
	if category == &"heavy_magic":
		cue = &"heavy_magic_hit"
	Feedback.sound(self, cue)


func heal(actor: Node2D, amount: int) -> void:
	if amount <= 0 or _backgrounded or (_suspended and not get_tree().paused):
		return
	if not Comfort.reduced_effects:
		_add_actor_accent(actor, amount, &"heal", MINT, actor.global_position)
	Feedback.sound(self, &"heal")


func hit(actor: Node2D, amount: int, hero := false, position_in_world := Vector2.INF) -> void:
	if Comfort.reduced_effects or amount <= 0:
		return
	var style := &"injury" if hero else &"damage"
	var where := position_in_world if position_in_world.is_finite() else actor.global_position
	_add_actor_accent(actor, amount, style, CORAL if hero else GOLD, where)


func _add_actor_accent(actor: Node2D, amount: int, style: StringName, tint: Color, where: Vector2) -> void:
	var actor_id := actor.get_instance_id()
	for item in _accents:
		if item.owner_id == actor_id and item.style == style and item.age < 0.13:
			item.amount += amount
			item.position = to_local(where)
			queue_redraw()
			return
	_append(where, actor.global_position, tint, amount, actor_id, style)


func sparkle(position_in_world: Vector2, gold := false) -> void:
	if not Comfort.reduced_effects:
		_append(position_in_world, position_in_world, GOLD if gold else MINT, 0, 0, &"sparkle")


func impact(strength: float, duration := 0.17) -> void:
	if _suspended or _backgrounded or Comfort.shake_scale() == 0.0 or not is_instance_valid(camera):
		return
	if _shake_time > 0.0 and strength < _shake_strength * _shake_time / _shake_duration:
		return
	_shake_duration = clampf(duration, 0.06, 0.22)
	_shake_time = _shake_duration
	_shake_strength = clampf(strength, 0.0, 5.0)
	set_process(true)


func clear_shake() -> void:
	_shake_time = 0.0
	if is_instance_valid(camera):
		camera.offset = Vector2.ZERO


func _append(position_in_world: Vector2, number_origin: Vector2, color: Color, amount: int,
		owner_id: int, style: StringName) -> void:
	if _accents.size() == MAX_ACCENTS:
		_accents.pop_front()
	var item := Accent.new()
	item.position = to_local(position_in_world)
	item.number_origin = to_local(number_origin)
	item.color = color
	item.amount = amount
	item.owner_id = owner_id
	item.style = style
	_accents.append(item)
	set_process(true)
	queue_redraw()


func _track_health(actor: Node2D, health: Health, elite: bool) -> void:
	for bar in _enemy_bars:
		if bar.actor == actor:
			bar.remaining = ENEMY_BAR_DURATION
			return
	if _enemy_bars.size() == MAX_ENEMY_BARS:
		_enemy_bars.pop_front()
	var bar := EnemyBar.new()
	bar.actor = actor
	bar.health = health
	bar.elite = elite
	_enemy_bars.append(bar)
	set_process(true)


func _hero_maximum(actor: Node2D) -> int:
	var health := actor.get_node_or_null("Health") as Health
	return health.maximum if health != null else 100


func _process(delta: float) -> void:
	for index in range(_accents.size() - 1, -1, -1):
		_accents[index].age += delta
		if _accents[index].age >= LIFETIME:
			_accents.remove_at(index)
	for index in range(_enemy_bars.size() - 1, -1, -1):
		var bar := _enemy_bars[index]
		bar.remaining -= delta
		if bar.remaining <= 0.0 or not is_instance_valid(bar.actor) or not bar.health.is_alive():
			_enemy_bars.remove_at(index)
	if _shake_time > 0.0:
		_shake_time = move_toward(_shake_time, 0.0, delta)
		var scale_factor := Comfort.shake_scale()
		if scale_factor == 0.0 or _shake_time == 0.0:
			clear_shake()
		elif is_instance_valid(camera):
			var phase := _shake_time * 125.0
			var axis := Vector2(sin(phase), cos(phase * 1.16)).limit_length(1.0)
			camera.offset = axis * (_shake_strength * scale_factor * _shake_time / _shake_duration)
	queue_redraw()
	if _accents.is_empty() and _enemy_bars.is_empty() and _shake_time == 0.0:
		set_process(false)


func _draw() -> void:
	for bar in _enemy_bars:
		if is_instance_valid(bar.actor) and bar.health.is_alive():
			_draw_bar(bar)
	var font := ThemeDB.fallback_font
	for item in _accents:
		var progress := item.age / LIFETIME
		var fade := 1.0 - progress * progress
		if Comfort.damage_numbers and item.amount > 0:
			var prefix := "+" if item.style == &"heal" else ("−" if item.style == &"injury" else "")
			var caption := prefix + str(item.amount)
			var at := item.number_origin + Vector2(-font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x * 0.5,
				-54.0 - 28.0 * progress)
			draw_string_outline(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 4, Color(INK, fade))
			draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(item.color, fade))
		var radius := 9.0 + 24.0 * progress
		if progress < 0.58:
			for ray in range(5):
				var direction := Vector2.from_angle(ray * TAU / 5.0 + 0.48)
				var point := item.position + direction * radius
				draw_line(point, point + direction * 4.0, Color(item.color, fade * (1.0 - progress)), 2.0, true)


func _draw_bar(bar: EnemyBar) -> void:
	var width := 42.0 if bar.elite else 32.0
	var top := to_local(bar.actor.global_position) + Vector2(-width * 0.5, -112.0 if bar.elite else -86.0)
	var fade := minf(1.0, bar.remaining * 4.0)
	draw_rect(Rect2(top, Vector2(width, 5.0)), Color(INK, fade))
	var occupied := (width - 2.0) * float(bar.health.current) / float(bar.health.maximum)
	draw_rect(Rect2(top + Vector2.ONE, Vector2(occupied, 3.0)), Color(GOLD if bar.elite else CORAL, fade))
