extends RefCounted
## Presentation preference loaded by the app. Gameplay never reads this value.

const FeedbackPreferences = preload("res://core/persistence/feedback_preferences.gd")
const SHAKE_SCALES := [0.0, 0.58, 0.82, 1.0]

static var reduced_effects := false
static var vibration := true
static var screen_shake: int = FeedbackPreferences.Shake.LOW
static var damage_numbers := true
static var hit_flash := true


static func apply(settings: Dictionary) -> void:
	var feedback := FeedbackPreferences.normalize(settings.get("feedback"))
	reduced_effects = bool(settings.get("reduced_effects", false))
	vibration = feedback.vibration
	screen_shake = feedback.screen_shake
	damage_numbers = feedback.damage_numbers
	hit_flash = feedback.hit_flash


static func shake_scale() -> float:
	return 0.0 if reduced_effects else SHAKE_SCALES[clampi(screen_shake, 0, SHAKE_SCALES.size() - 1)]
