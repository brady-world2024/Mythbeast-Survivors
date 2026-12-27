extends RefCounted
## Rolls valid offers and owns the pending treasure bonus for one run.

const English = preload("res://data/localization/english.gd")
const Player = preload("res://features/player/player.gd")
const Rules = preload("res://data/definitions/treasure_reward_rules.gd")
const DEFAULT_RULES := preload("res://data/progression/treasure_reward_rules.tres")
const ESSENCE_ICON := preload("res://assets/progression/star_essence.svg")
const HEALING_ICON := preload("res://assets/abilities/healing_sprite.svg")
const SURGE_ICON := preload("res://assets/abilities/arcane_bolt.svg")
const ABILITY_BOOST := &"ability_boost"
const HEALING_DEW := &"healing_dew"
const ESSENCE_CACHE := &"star_essence_cache"
const ARCANE_SURGE := &"arcane_surge"

var pending_essence: int:
	get:
		return _pending_essence

var _rules: Rules
var _essence_capacity: int
var _pending_essence := 0
var _surge_stacks := 0


func _init(rules: Rules = DEFAULT_RULES, essence_capacity: int = -1) -> void:
	_rules = DEFAULT_RULES if rules == null else rules
	_essence_capacity = essence_capacity


func roll(player: Player, rng: RandomNumberGenerator, count: int = 3) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	if not player.abilities.is_active():
		return cards
	var upgrades := player.abilities.roll_choices(rng, 1)
	if not upgrades.is_empty():
		var ability := upgrades[0]
		var rank := player.abilities.rank_of(ability.id) + 1
		cards.append({
			"id": ABILITY_BOOST, "name": tr(English.ABILITY_BOOST), "icon": ability.icon,
			"description": tr(English.BOOST_ABILITY_FORMAT) % [tr(ability.display_name), rank, ability.max_rank],
			"detail": ability.describe_upgrade(rank), "ability_id": ability.id, "rank": rank,
		})
	if _can_heal(player):
		cards.append({
			"id": HEALING_DEW, "name": tr(English.HEALING_DEW), "icon": HEALING_ICON,
			"description": tr(English.DEW_HEAL_FORMAT) % _heal_amount(player),
		})
	var cache := _cache_amount()
	if cache > 0:
		cards.append({
			"id": ESSENCE_CACHE, "name": tr(English.STAR_ESSENCE_CACHE), "icon": ESSENCE_ICON,
			"description": tr(English.CACHE_REWARD_FORMAT) % cache, "essence": cache,
		})
	if _can_surge():
		cards.append({
			"id": ARCANE_SURGE, "name": tr(English.ARCANE_SURGE), "icon": SURGE_ICON,
			"description": tr(English.SURGE_DAMAGE_FORMAT) % roundi(_rules.surge_damage_bonus * 100.0),
			"detail": tr(English.SURGE_STACKS_FORMAT) % [_surge_stacks + 1, _rules.surge_stack_limit],
		})

	var offer_count := clampi(count, 0, cards.size())
	for index in offer_count:
		var picked := rng.randi_range(index, cards.size() - 1)
		var original := cards[index]
		cards[index] = cards[picked]
		cards[picked] = original
	cards.resize(offer_count)
	return cards


func apply(player: Player, card: Dictionary) -> bool:
	if not player.abilities.is_active():
		return false
	match StringName(card.get("id", &"")):
		ABILITY_BOOST:
			var id := StringName(card.get("ability_id", &""))
			return int(card.get("rank", 0)) == player.abilities.rank_of(id) + 1 and player.abilities.apply_upgrade(id)
		HEALING_DEW:
			if not _can_heal(player):
				return false
			player.health.heal(_heal_amount(player))
		ESSENCE_CACHE:
			var cache := _cache_amount()
			if cache <= 0 or int(card.get("essence", 0)) != cache:
				return false
			_pending_essence += cache
		ARCANE_SURGE:
			if not _can_surge() or not player.abilities.set_run_magic_bonus(
				ARCANE_SURGE, (_surge_stacks + 1) * _rules.surge_damage_bonus
			):
				return false
			_surge_stacks += 1
		_:
			return false
	return true


func _can_heal(player: Player) -> bool:
	return _rules.healing_fraction > 0.0 and player.health.current < player.health.maximum


func _heal_amount(player: Player) -> int:
	return mini(player.health.maximum - player.health.current,
		maxi(1, roundi(player.health.maximum * _rules.healing_fraction)))


func _cache_amount() -> int:
	if _essence_capacity < 0:
		return _rules.cache_essence
	return mini(_rules.cache_essence, _essence_capacity - _pending_essence)


func _can_surge() -> bool:
	return _rules.surge_damage_bonus > 0.0 and _surge_stacks < _rules.surge_stack_limit
