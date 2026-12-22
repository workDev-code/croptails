## Preview-only fake model for the simplified Stardew-style Chicken MVP mock.
##
## This is intentionally NOT the game's chicken system. It does not preload or
## call ChickenState, ChickenProduction, ChickenNest or any gameplay scene.
## Needs, Condition, Friendship and Personality are intentionally absent; care
## is just two daily flags (fed_today, petted_today) and laying uses fixed
## per-chicken cycles.
extends RefCounted

const CARE_ORDER: Array[StringName] = [&"feed", &"pet"]
const CARE_LABELS := {
	&"feed": "Feed",
	&"pet": "Pet",
}
const CARE_KEYS := {
	&"feed": "F",
	&"pet": "E",
}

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
		"id": &"mo", "name": "Mo", "lay_interval": 44.0, "lay_elapsed": 29.0,
		"fed_today": false, "petted_today": false,
	})
	roster.append({
		"id": &"pip", "name": "Pip", "lay_interval": 52.0, "lay_elapsed": 41.0,
		"fed_today": true, "petted_today": true,
	})
	roster.append({
		"id": &"coco", "name": "Coco", "lay_interval": 48.0, "lay_elapsed": 20.0,
		"fed_today": false, "petted_today": false,
	})
	roster.append({
		"id": &"bean", "name": "Bean", "lay_interval": 56.0, "lay_elapsed": 10.0,
		"fed_today": true, "petted_today": false,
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


# --- simple daily care -------------------------------------------------------

func can_care(action: StringName) -> bool:
	if not CARE_ORDER.has(action):
		return false
	var chicken: Dictionary = selected_chicken()
	if action == &"feed":
		return not bool(chicken["fed_today"])
	return not bool(chicken["petted_today"])


func apply_care(action: StringName) -> Dictionary:
	if not CARE_ORDER.has(action):
		return _fail("Unknown care action")
	var chicken: Dictionary = selected_chicken()
	var chicken_name := str(chicken["name"])
	if action == &"feed":
		if bool(chicken["fed_today"]):
			return _fail("%s already fed today" % chicken_name)
		chicken["fed_today"] = true
		var feed_message := "%s ate some grain" % chicken_name
		last_message = feed_message
		last_event = &"care"
		return {"ok": true, "reason": "", "message": feed_message, "action": action}
	if bool(chicken["petted_today"]):
		return _fail("%s already got a pet today" % chicken_name)
	chicken["petted_today"] = true
	var pet_message := "%s enjoyed the pet" % chicken_name
	last_message = pet_message
	last_event = &"care"
	return {"ok": true, "reason": "", "message": pet_message, "action": action}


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
		# Fixed cycle: feeding, petting and time of day never scale the clock.
		var interval := float(chicken["lay_interval"])
		var elapsed := float(chicken["lay_elapsed"])
		chicken["lay_elapsed"] = minf(interval, elapsed + delta)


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
