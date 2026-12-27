extends Control

const English = preload("res://data/localization/english.gd")

const XP_FILL_DURATION := 0.14
const HEALTH_TRAIL_DELAY := 0.10
const HEALTH_TRAIL_DURATION := 0.27
const LOW_HEALTH_ENTER := 0.25
const LOW_HEALTH_CLEAR := 0.32

@onready var _xp_bar: ProgressBar = %XP

var _xp_tween: Tween
var _health_tween: Tween
var _normal_health_style: StyleBox
var _low_health_style: StyleBoxFlat
var _health_seen := false
var _low_health := false
var _displayed_level := 0
var _guide_dismissed := false


func _ready() -> void:
	%PauseButton.text = tr(English.PAUSE)
	%MoveHint.text = tr(English.TOUCH_MOVE_HINT if OS.has_feature("mobile") else English.KEYBOARD_MOVE_HINT)
	%BossWarningTitle.text = tr(English.BOSS_INCOMING)
	_normal_health_style = %Health.get_theme_stylebox(&"fill")
	_low_health_style = _normal_health_style.duplicate() as StyleBoxFlat
	if _low_health_style != null:
		_low_health_style.bg_color = Color("#b54e5c")


func set_level_name(display_name: String) -> void:
	%GroveName.text = tr(display_name)


func dismiss_guide() -> void:
	if _guide_dismissed:
		return
	_guide_dismissed = true
	var fade := create_tween()
	fade.tween_property(%MovementGuide, "modulate:a", 0.0, 0.2)
	fade.tween_callback(%MovementGuide.hide)


func set_wave(index: int, wave_count: int) -> void:
	%WaveCaption.text = tr(English.FINAL_WAVE) if index == wave_count - 1 and wave_count > 1 else (
		tr(English.WAVE_FORMAT) % (index + 1)
	)


func set_clock(elapsed: int, duration: int) -> void:
	%TimerCaption.text = tr(English.SURVIVAL_CLOCK) % [format_time(elapsed), format_time(duration)]


func set_boss_clock(seconds: int) -> void:
	%TimerCaption.text = tr(English.BOSS_CLOCK) % format_time(seconds)


func show_boss_intro(display_name: String) -> void:
	dismiss_guide()
	%BossWarningName.text = tr(display_name)
	%BossWarning.show()


func show_boss(display_name: String, maximum: int, tint: Color = Color.TRANSPARENT) -> void:
	%BossWarning.hide()
	set_boss_clock(0)
	%WaveCaption.text = tr(English.BOSS_BATTLE)
	%BossName.text = tr(display_name)
	%BossHealth.max_value = maximum
	%BossHealth.value = maximum
	if tint.a > 0.0:
		var fill := %BossHealth.get_theme_stylebox(&"fill").duplicate() as StyleBoxFlat
		if fill != null:
			fill.bg_color = tint
			%BossHealth.add_theme_stylebox_override(&"fill", fill)
	%BossHealthValue.text = tr(English.HEALTH_FRACTION) % [maximum, maximum]
	set_boss_phase(1)
	%BossVitals.show()


func set_boss_health(current: int, maximum: int) -> void:
	%BossHealthValue.text = tr(English.HEALTH_FRACTION) % [current, maximum]
	%BossHealth.value = current


func set_boss_phase(phase: int) -> void:
	%BossPhase.text = tr(English.BOSS_PHASE) % phase


func hide_boss_warning() -> void:
	%BossWarning.hide()


static func format_time(seconds: int) -> String:
	return "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]


func set_health(current: int, maximum: int) -> void:
	var health: ProgressBar = %Health
	var trail: ProgressBar = %HealthTrail
	var previous := health.value
	var fell := _health_seen and health.max_value == maximum and current < previous
	_health_seen = true
	health.max_value = maximum
	health.value = current
	trail.max_value = maximum
	if _health_tween != null:
		_health_tween.kill()
	if fell:
		trail.value = maxf(previous, trail.value)
		_health_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_health_tween.tween_property(trail, "value", float(current), HEALTH_TRAIL_DURATION).set_delay(HEALTH_TRAIL_DELAY)
	else:
		trail.value = current
	var ratio := float(current) / float(maxi(1, maximum))
	var low := current > 0 and ratio <= (LOW_HEALTH_CLEAR if _low_health else LOW_HEALTH_ENTER)
	if low != _low_health:
		_low_health = low
		if _low_health_style != null:
			health.add_theme_stylebox_override(&"fill", _low_health_style if low else _normal_health_style)
	var label := English.LOW_HEALTH if _low_health else English.HEALTH
	%HealthCaption.text = _metric(label, tr(English.HEALTH_FRACTION) % [current, maximum])


func set_progress(current_xp: int, required_xp: int, level: int) -> void:
	if _xp_tween != null:
		_xp_tween.kill()
	var at_maximum := required_xp == 0
	var bar_value := 1.0 if at_maximum else float(current_xp)
	_xp_bar.max_value = maxf(1.0, float(required_xp))
	%XpCaption.text = _metric(English.XP, tr(English.MAX_LEVEL) if at_maximum else (
		tr(English.XP_FRACTION) % [current_xp, required_xp]
	))
	%LevelCaption.text = _metric(English.LEVEL, str(level))
	if level != _displayed_level or at_maximum:
		_displayed_level = level
		_xp_bar.value = bar_value
		return
	_xp_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_xp_tween.tween_property(_xp_bar, "value", bar_value, XP_FILL_DURATION)


func _metric(label: String, value: String) -> String:
	return tr(English.VALUE_FORMAT) % [tr(label), value]
