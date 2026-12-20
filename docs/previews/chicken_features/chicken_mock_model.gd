## Preview-only fake model for the Chicken NPC feature mock.
##
## This is intentionally NOT the game's chicken system. It does not preload or
## call ChickenState, ChickenProduction, ChickenNest or any gameplay scene. The
## numbers below are illustrative UI values so the four feature proposals can
## be reviewed interactively before real implementation starts.
extends RefCounted

const NEED_FULLNESS := &"fullness"
const NEED_ENERGY := &"energy"
const NEED_CLEANLINESS := &"cleanliness"
const NEED_ORDER: Array[StringName] = [NEED_FULLNESS, NEED_ENERGY, NEED_CLEANLINESS]

const NEED_LABELS := {
	NEED_FULLNESS: "Fullness",
	NEED_ENERGY: "Energy",
	NEED_CLEANLINESS: "Cleanliness",
}
const NEED_SHORT_NOTES := {
	NEED_FULLNESS: "Feed",
	NEED_ENERGY: "Rest",
	NEED_CLEANLINESS: "Brush",
}
## Satisfaction lost per simulated second. UI displays these as 0..100 bars.
const NEED_DECAY_PER_SEC := {
	NEED_FULLNESS: 0.0045,
	NEED_ENERGY: 0.0035,
	NEED_CLEANLINESS: 0.0030,
}
const CONDITION_WEIGHTS := {
	NEED_FULLNESS: 0.40,
	NEED_ENERGY: 0.35,
	NEED_CLEANLINESS: 0.25,
}

const PERSONALITY_LABELS := {
	&"CALM": "Calm",
	&"CURIOUS": "Curious",
	&"ACTIVE": "Active",
}
const PERSONALITY_NOTES := {
	&"CALM": "Steady walk, longer rests",
	&"CURIOUS": "Explores, likes company",
	&"ACTIVE": "Faster walk, short rests",
}

const CARE_ORDER: Array[StringName] = [&"feed", &"brush", &"rest", &"pet"]
const CARE_LABELS := {
	&"feed": "Feed",
	&"brush": "Brush",
	&"rest": "Rest",
	&"pet": "Pet",
}
const CARE_KEYS := {
	&"feed": "F",
	&"brush": "B",
	&"rest": "R",
	&"pet": "P",
}
const CARE_DEFS := {
	&"feed": {
		"need": NEED_FULLNESS,
		"gain": 0.32,
		"friendship": 1,
		"cooldown": 0.0,
		"full_word": "full",
		"result_noun": "Fullness",
	},
	&"brush": {
		"need": NEED_CLEANLINESS,
		"gain": 0.38,
		"friendship": 1,
		"cooldown": 0.0,
		"full_word": "clean",
		"result_noun": "Cleanliness",
	},
	&"rest": {
		"need": NEED_ENERGY,
		"gain": 0.36,
		"friendship": 1,
		"cooldown": 0.0,
		"full_word": "rested",
		"result_noun": "Energy",
	},
	&"pet": {
		"need": &"",
		"gain": 0.0,
		"friendship": 4,
		"cooldown": 2.0,
		"full_word": "",
		"result_noun": "Bond",
	},
}

const PET_COOLDOWN := 2.0
const FRIENDLY_AT := 25
const CLOSE_AT := 60
const BEST_FRIEND_AT := 85

var chickens: Array[Dictionary] = []
var selected_index: int = 0
var nest_capacity: int = 3
var eggs_waiting: int = 1
var eggs_collected: int = 0
var total_laid: int = 0
var sim_time: float = 0.0
var nest_full_hold: bool = false
var last_message: String = ""
var last_event: StringName = &""


func _init() -> void:
	reset()


## Restores the hand-picked preview starting point. Called on load and by the
## preview's Reset button.
func reset() -> void:
	chickens = _initial_chickens()
	selected_index = 0
	nest_capacity = 3
	eggs_waiting = 1
	eggs_collected = 0
	total_laid = 0
	sim_time = 0.0
	nest_full_hold = false
	last_message = ""
	last_event = &""


func _initial_chickens() -> Array[Dictionary]:
	var roster: Array[Dictionary] = []
	roster.append({
		"id": &"mo",
		"name": "Mo",
		"personality": &"CALM",
		"needs": {NEED_FULLNESS: 0.78, NEED_ENERGY: 0.72, NEED_CLEANLINESS: 0.62},
		"friendship": 34,
		"lay_interval": 44.0,
		"lay_elapsed": 29.0,
		"cooldowns": {},
	})
	roster.append({
		"id": &"pip",
		"name": "Pip",
		"personality": &"CURIOUS",
		"needs": {NEED_FULLNESS: 0.54, NEED_ENERGY: 0.68, NEED_CLEANLINESS: 0.40},
		"friendship": 58,
		"lay_interval": 52.0,
		"lay_elapsed": 41.0,
		"cooldowns": {},
	})
	roster.append({
		"id": &"coco",
		"name": "Coco",
		"personality": &"ACTIVE",
		"needs": {NEED_FULLNESS: 0.32, NEED_ENERGY: 0.44, NEED_CLEANLINESS: 0.58},
		"friendship": 18,
		"lay_interval": 48.0,
		"lay_elapsed": 20.0,
		"cooldowns": {},
	})
	roster.append({
		"id": &"bean",
		"name": "Bean",
		"personality": &"CALM",
		"needs": {NEED_FULLNESS: 0.46, NEED_ENERGY: 0.30, NEED_CLEANLINESS: 0.36},
		"friendship": 72,
		"lay_interval": 56.0,
		"lay_elapsed": 10.0,
		"cooldowns": {},
	})
	return roster


# --- selection ---------------------------------------------------------------

func select_chicken(index: int) -> bool:
	if index < 0 or index >= chickens.size():
		return false
	selected_index = index
	return true


func selected_chicken() -> Dictionary:
	return chickens[selected_index]


# --- needs, condition, friendship -------------------------------------------

func condition_score(chicken: Dictionary) -> float:
	var needs: Dictionary = chicken["needs"]
	return 0.40 * float(needs[NEED_FULLNESS]) \
		+ 0.35 * float(needs[NEED_ENERGY]) \
		+ 0.25 * float(needs[NEED_CLEANLINESS])


func condition_label(chicken: Dictionary) -> String:
	var score := condition_score(chicken)
	if score >= 0.68:
		return "Strong"
	if score >= 0.40:
		return "Fair"
	return "Needs care"


## Condition turns a 0..1 score into a 0.5..1.0 production multiplier.
func condition_rate(chicken: Dictionary) -> float:
	return clampf(0.5 + 0.5 * condition_score(chicken), 0.5, 1.0)


func friendship_tier(chicken: Dictionary) -> String:
	var value := int(chicken["friendship"])
	if value >= BEST_FRIEND_AT:
		return "Best friend"
	if value >= CLOSE_AT:
		return "Close"
	if value >= FRIENDLY_AT:
		return "Friendly"
	return "Shy"


## Mock proposal: higher friendship unlocks +5%, +10%, +15% lay speed.
func friendship_rate(chicken: Dictionary) -> float:
	var value := int(chicken["friendship"])
	if value >= BEST_FRIEND_AT:
		return 1.15
	if value >= CLOSE_AT:
		return 1.10
	if value >= FRIENDLY_AT:
		return 1.05
	return 1.0


func production_rate(chicken: Dictionary) -> float:
	return condition_rate(chicken) * friendship_rate(chicken)


func friendship_effect_text(chicken: Dictionary) -> String:
	var rate := friendship_rate(chicken)
	if is_equal_approx(rate, 1.0):
		return "Reach 25 bond for x1.05 lay rate"
	return "Lay speed x%.2f from bond" % rate


func condition_effect_text(chicken: Dictionary) -> String:
	return "Lay speed x%.2f from condition" % condition_rate(chicken)


# --- care actions ------------------------------------------------------------

func apply_care(action: StringName) -> Dictionary:
	if not CARE_DEFS.has(action):
		return _fail("Unknown care action")
	var chicken: Dictionary = selected_chicken()
	var chicken_name := str(chicken["name"])
	var cooldowns: Dictionary = chicken["cooldowns"]
	if float(cooldowns.get(action, 0.0)) > 0.0:
		return _fail("%s needs a moment before Pet again" % chicken_name)
	var definition: Dictionary = CARE_DEFS[action]
	if action == &"pet":
		if int(chicken["friendship"]) >= 100:
			return _fail("%s already adores you" % chicken_name)
		cooldowns[action] = float(definition["cooldown"])
		chicken["friendship"] = mini(100, int(chicken["friendship"]) + int(definition["friendship"]))
		var pet_message := "%s enjoyed the pet  (Bond +%d)" % [chicken_name, int(definition["friendship"])]
		last_message = pet_message
		last_event = &"care"
		return {"ok": true, "reason": "", "message": pet_message, "action": action}

	var need_id: StringName = definition["need"]
	var needs: Dictionary = chicken["needs"]
	var current := float(needs[need_id])
	if current >= 0.999:
		return _fail("%s is already %s" % [chicken_name, str(definition["full_word"])])
	var before := current
	needs[need_id] = clampf(current + float(definition["gain"]), 0.0, 1.0)
	chicken["friendship"] = mini(100, int(chicken["friendship"]) + int(definition["friendship"]))
	var cooldown := float(definition["cooldown"])
	if cooldown > 0.0:
		cooldowns[action] = cooldown
	var gained_pct := roundi((float(needs[need_id]) - before) * 100.0)
	var message := "%s %s  (%s +%d, Bond +%d)" % [
		chicken_name,
		_care_verb(action),
		str(definition["result_noun"]),
		gained_pct,
		int(definition["friendship"]),
	]
	last_message = message
	last_event = &"care"
	return {"ok": true, "reason": "", "message": message, "action": action}


func cooldown_for(action: StringName) -> float:
	var cooldowns: Dictionary = selected_chicken()["cooldowns"]
	return float(cooldowns.get(action, 0.0))


func _care_verb(action: StringName) -> String:
	match action:
		&"feed":
			return "ate some grain"
		&"brush":
			return "got a good brush"
		&"rest":
			return "took a short rest"
	return "was cared for"


# --- production and nest -----------------------------------------------------

func is_ready(chicken: Dictionary) -> bool:
	return float(chicken["lay_elapsed"]) >= float(chicken["lay_interval"])


func ready_count() -> int:
	var count := 0
	for chicken in chickens:
		if is_ready(chicken):
			count += 1
	return count


func nest_is_full() -> bool:
	return eggs_waiting >= nest_capacity


## Advances the mock simulation. Returns the number of eggs laid during this
## call. Small fixed steps keep fast-forward behaviour continuous.
func advance(seconds: float) -> int:
	if not _finite(seconds) or seconds <= 0.0:
		return 0
	var laid := 0
	var remaining := seconds
	while remaining > 0.0001:
		var step := minf(remaining, 0.25)
		_step(step)
		remaining -= step
		sim_time += step
		laid += _lay_ready_in_order()
	return laid


func _step(delta: float) -> void:
	for chicken in chickens:
		var needs: Dictionary = chicken["needs"]
		for need_id in NEED_ORDER:
			var decay := float(NEED_DECAY_PER_SEC[need_id]) * delta
			needs[need_id] = maxf(0.0, float(needs[need_id]) - decay)
		var cooldowns: Dictionary = chicken["cooldowns"]
		for action in cooldowns.keys():
			cooldowns[action] = maxf(0.0, float(cooldowns[action]) - delta)
		var interval := float(chicken["lay_interval"])
		var elapsed := float(chicken["lay_elapsed"])
		elapsed = minf(interval, elapsed + production_rate(chicken) * delta)
		chicken["lay_elapsed"] = elapsed


func _lay_ready_in_order() -> int:
	var laid := 0
	for chicken in chickens:
		if nest_is_full():
			break
		if not is_ready(chicken):
			continue
		eggs_waiting += 1
		total_laid += 1
		laid += 1
		chicken["lay_elapsed"] = 0.0
		last_message = "%s laid an egg  (Nest %d/%d)" % [str(chicken["name"]), eggs_waiting, nest_capacity]
		last_event = &"lay"
	nest_full_hold = nest_is_full() and ready_count() > 0
	return laid


func collect_egg() -> bool:
	if eggs_waiting <= 0:
		_fail("Nest is empty")
		return false
	eggs_waiting -= 1
	eggs_collected += 1
	last_message = "Collected 1 egg  (Inventory %d)" % eggs_collected
	last_event = &"collect"
	nest_full_hold = nest_is_full() and ready_count() > 0
	return true


func blocking_count() -> int:
	if not nest_is_full():
		return 0
	return ready_count()


# --- display helpers ---------------------------------------------------------

func format_time(seconds: float) -> String:
	var total := maxi(0, int(ceil(seconds)))
	return "%02d:%02d" % [total / 60, total % 60]


func _fail(message: String) -> Dictionary:
	last_message = message
	last_event = &"info"
	return {"ok": false, "reason": message, "message": message}


func _finite(value: float) -> bool:
	return not is_nan(value) and not is_inf(value)
