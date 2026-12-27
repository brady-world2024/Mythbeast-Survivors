extends CenterContainer
## A contextual action and short status labels inside the existing safe play area.

signal interaction_requested

const English = preload("res://data/localization/english.gd")
const NOTICE_SECONDS := 3.1

@onready var button: Button = %Interact

var _notice_remaining := 0.0
var _last_trial_second := -2


func _ready() -> void:
	button.pressed.connect(interaction_requested.emit)
	set_process(false)


func offer(event_name: String) -> void:
	button.visible = not event_name.is_empty()
	if button.visible:
		if %EventNotice.text == tr(English.EVENT_DISCOVERY):
			announce("")
		button.text = tr(English.EVENT_ACTION) % tr(event_name)
		button.accessibility_name = button.text


func announce(message: String) -> void:
	if button.visible and message == English.EVENT_DISCOVERY:
		return
	%EventNotice.text = tr(message)
	%EventNotice.visible = not message.is_empty()
	_notice_remaining = NOTICE_SECONDS
	set_process(%EventNotice.visible)


func show_trial(seconds: float) -> void:
	var second := ceili(seconds) if seconds >= 0.0 else -1
	if second == _last_trial_second:
		return
	_last_trial_second = second
	%TrialClock.visible = second >= 0
	if second >= 0:
		if %EventNotice.text == tr(English.TRIAL_PREPARE):
			announce("")
		%TrialClock.text = tr(English.TRIAL_TIME) % second


func clear() -> void:
	offer("")
	announce("")
	show_trial(-1.0)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_notice_remaining -= delta
	if _notice_remaining <= 0.0:
		announce("")
