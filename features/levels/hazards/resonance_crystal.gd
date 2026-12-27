extends Node2D
## Renders a TimedHazard's state and plays the accompanying crystal cues.

const Comfort = preload("res://features/presentation/comfort.gd")
const Feedback = preload("res://features/presentation/feedback.gd")
const TimedHazard = preload("res://features/levels/hazards/timed_hazard.gd")

const SHADOW := Color("#1b15305e")
const PURPLE := Color("#6655ac")
const FACET := Color("#638ee0")
const CYAN := Color("#83f4f2")
const EDGE := Color("#d8feff")
const DANGER := Color("#ffcfa0")
const IDLE_REDRAW_STEP := 0.075
static var _shard := PackedVector2Array([
	Vector2(-15, -2), Vector2(-17, -19), Vector2(-12, -39), Vector2(-4, -48),
	Vector2(6, -46), Vector2(14, -34), Vector2(17, -14), Vector2(12, -3),
	Vector2(1, 1),
])
static var _facet := PackedVector2Array([
	Vector2(-4, -46), Vector2(7, -34), Vector2(0, -6), Vector2(-8, -17),
])

@onready var _hazard := get_parent() as TimedHazard

var _breath := 0.0
var _until_redraw := 0.0


func _ready() -> void:
	_hazard.warning_started.connect(_charge)
	_hazard.pulsed.connect(_pulse)


func _process(delta: float) -> void:
	_breath = fposmod(_breath + delta * 2.4, TAU)
	_until_redraw -= delta
	if _hazard.state != TimedHazard.State.IDLE or _until_redraw <= 0.0:
		_until_redraw = IDLE_REDRAW_STEP
		queue_redraw()


func _draw() -> void:
	if _hazard.definition == null:
		return
	var progress := _hazard.phase_progress()
	match _hazard.state:
		TimedHazard.State.WARNING:
			_draw_warning(_hazard.definition.radius, progress)
		TimedHazard.State.RECOVERY:
			_draw_pulse(_hazard.definition.radius, progress)
	var charge := progress if _hazard.state == TimedHazard.State.WARNING else 0.0
	_draw_crystals(charge)


func _draw_warning(radius: float, progress: float) -> void:
	var contact := _hazard.warning_contact()
	var tint := Color("#f57e67") if contact.is_finite() else Color("#bc87e8")
	draw_circle(Vector2.ZERO, radius, Color(tint, 0.13 + progress * 0.10))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color("#422056e8"), 5.5, true)
	for index in 12:
		var angle := index * TAU / 12.0
		draw_arc(Vector2.ZERO, radius, angle, angle + 0.27, 5, DANGER, 2.5, true)
	var angle := -PI * 0.5 + TAU * progress
	draw_arc(Vector2.ZERO, radius, -PI * 0.5, angle, 72, EDGE, 3.5, true)
	draw_circle(Vector2.from_angle(angle) * radius, 4.0, EDGE)


func _draw_pulse(radius: float, progress: float) -> void:
	var flash := clampf(1.0 - progress * 3.5, 0.0, 1.0)
	if flash <= 0.0:
		return
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(CYAN, flash), 2.0 + flash * 3.0, true)
	if not Comfort.reduced_effects:
		draw_circle(Vector2.ZERO, radius, Color(0.57, 0.85, 1.0, flash * 0.19))


func _draw_crystals(charge: float) -> void:
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, 31.0, SHADOW)
	var glow := (0.12 + charge * 0.22) if not Comfort.reduced_effects else 0.12
	draw_circle(Vector2.ZERO, 37.0, Color(CYAN, glow))
	_draw_shard(Vector2(-18, 0), -0.24, 0.52, charge)
	_draw_shard(Vector2(17, 2), 0.29, 0.61, charge)
	_draw_shard(Vector2.ZERO, 0.04, 1.0, charge)
	draw_set_transform(Vector2.ZERO)
	var lift := 0.0 if Comfort.reduced_effects else sin(_breath) * 2.5
	draw_line(Vector2(-1, -29 + lift), Vector2(-1, -43 + lift), Color(EDGE, 0.55 + charge * 0.4), 2.2, true)
	draw_circle(Vector2(5, -34 + lift), 2.0 + charge, Color(EDGE, 0.45 + charge * 0.5))


func _draw_shard(offset: Vector2, tilt: float, size: float, charge: float) -> void:
	draw_set_transform(offset, tilt, Vector2.ONE * size)
	draw_colored_polygon(_shard, PURPLE.lerp(CYAN, charge * 0.48))
	draw_colored_polygon(_facet, FACET.lerp(EDGE, charge * 0.62))
	draw_polyline(_shard, Color("#30245f"), 2.6, true)
	draw_line(_shard[-1], _shard[0], Color("#30245f"), 2.6, true)
	draw_line(Vector2(-12, -37), Vector2(-5, -45), Color(CYAN, 0.68), 2.4, true)


func _charge() -> void:
	Feedback.sound(self, &"frost")
	queue_redraw()


func _pulse(_hit_player: bool) -> void:
	Feedback.sound(self, &"crystal_pulse")
	queue_redraw()
