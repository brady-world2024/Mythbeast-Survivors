extends RefCounted
## Bounded immediate pulses. No request is replayed when the app resumes.

const INTERVAL_MS := 170
const PRIORITY_INTERVAL_MS := 75
const PROFILES := {
	&"player_damage": Vector2i(30, 1),
	&"heavy_player_damage": Vector2i(60, 2),
	&"boss_impact": Vector2i(70, 3),
	&"elite_defeat": Vector2i(40, 2),
	&"boss_defeat": Vector2i(100, 4),
}

var enabled := true
var _suspended := false
var _output: Callable
var _clock: Callable
var _last_time := -100000
var _last_priority := 0


func _init(output: Callable = Callable(), clock: Callable = Callable()) -> void:
	_output = output
	if not _output.is_valid() and OS.get_name() in ["Android", "iOS"]:
		_output = Input.vibrate_handheld
	_clock = clock if clock.is_valid() else Time.get_ticks_msec


func set_suspended(value: bool) -> void:
	_suspended = value


func request(profile_name: StringName) -> bool:
	if not enabled or _suspended or not _output.is_valid() or not PROFILES.has(profile_name):
		return false
	var profile: Vector2i = PROFILES[profile_name]
	var now: int = _clock.call()
	var interval := PRIORITY_INTERVAL_MS if profile.y > _last_priority else INTERVAL_MS
	if now - _last_time < interval:
		return false
	_last_time = now
	_last_priority = profile.y
	_output.call(profile.x)
	return true
