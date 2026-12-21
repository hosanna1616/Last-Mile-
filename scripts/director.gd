class_name Director
extends Node
## The AI Director: a small RULE-BASED system (no machine learning) that picks a
## "reality glitch" event every 30-45 s, based on how the crew is doing.
##
## Fairness rules (so it entertains instead of punishing):
##  * never in the first 20 s or the last 25 s of a shift, never two in a row
##  * never the same event twice in a row
##  * crews that are struggling (long gap since last delivery, many crashes)
##    only get HELPFUL or neutral events (rush-hour tip boost, low gravity)
##  * crews that are cruising (clean deliveries, few crashes) get the spicier
##    events (slippery streets)
##  * no slippery streets while a lit Panic Parcel is out there

signal event_started(title: String, subtitle: String)
signal event_ended

# Global modifiers read by Player / Box / DeliveryManager (reset when nothing is active).
static var gravity_mult := 1.0
static var slip_factor := 1.0
static var tip_mult := 1.0

var active_name := ""
var active_left := 0.0

var _dm: DeliveryManager
var _next_in := 25.0
var _last := ""
var _crashes := 0.0              # recent crash heat, decays over time
var _since_delivery := 0.0
var _last_delivered := 0


func setup(dm: DeliveryManager) -> void:
	_dm = dm
	add_to_group("director")


func on_crash(_pos: Vector3, _impact: float) -> void:
	_crashes += 1.0


func _exit_tree() -> void:
	_reset_modifiers()


func _process(delta: float) -> void:
	if _dm == null:
		return
	if _dm.state != DeliveryManager.State.PLAYING:
		if active_name != "":
			_end_event()
		_next_in = 25.0
		_since_delivery = 0.0
		_last_delivered = 0
		_crashes = 0.0
		return
	_since_delivery += delta
	if _dm.delivered != _last_delivered:
		_last_delivered = _dm.delivered
		_since_delivery = 0.0
	_crashes = maxf(0.0, _crashes - delta * 0.05)

	if active_name != "":
		active_left -= delta
		if active_left <= 0.0 or _dm.time_left < 8.0:
			_end_event()
		return
	_next_in -= delta
	if _next_in <= 0.0:
		_try_event()


func _try_event() -> void:
	if _dm.time_left < 25.0:
		_next_in = 5.0
		return
	var bomb_live := false
	for b in get_tree().get_nodes_in_group("boxes"):
		if b is PanicParcel and b._armed:
			bomb_live = true
	var struggling := _since_delivery > 75.0 or _crashes >= 4.0
	var skilled: bool = _dm.delivered >= 2 and _crashes < 1.5 and _since_delivery < 60.0

	var weights := {"low_gravity": 3.0, "slippery": 2.0, "rush": 1.0, "security_sweep": 2.5}
	if struggling:
		weights["slippery"] = 0.0
		weights["security_sweep"] = 0.0
		weights["rush"] = 5.0
	elif skilled:
		weights["slippery"] = 4.0
		weights["security_sweep"] = 4.0
		weights["rush"] = 0.5
	if bomb_live or _dm.time_left < 60.0:
		weights["slippery"] = 0.0
	if _last != "":
		weights[_last] = 0.0

	var total := 0.0
	for k in weights:
		total += weights[k]
	if total <= 0.0:
		_next_in = 10.0
		return
	var roll := randf() * total
	for k in weights:
		roll -= weights[k]
		if roll <= 0.0:
			_start_event(k)
			return


func _start_event(kind: String) -> void:
	_last = kind
	active_name = kind
	active_left = randf_range(12.0, 16.0)
	match kind:
		"low_gravity":
			gravity_mult = 0.4
			event_started.emit("LOW GRAVITY STREETS", "Everything weighs less. Hold on to your parcels!")
		"slippery":
			slip_factor = 0.15
			event_started.emit("SLIPPERY STREETS", "Somebody spilled gravy EVERYWHERE.")
		"security_sweep":
			for i in 2:
				var drone := SecurityDrone.new()
				drone.position = Vector3(-28.0 if i == 0 else 28.0, 3.5, randf_range(-20.0, 20.0))
				get_parent().add_child(drone)
			event_started.emit("SECURITY SWEEP", "Drones are hunting couriers! Drop the parcel and shoot them (G).")
		"rush":
			tip_mult = 2.0
			event_started.emit("RUSH HOUR!", "Customers are desperate - tips are DOUBLED.")
	Sfx.play("whistle", 0.7)


func _end_event() -> void:
	if active_name == "security_sweep":
		for dr in get_tree().get_nodes_in_group("drones"):
			dr.queue_free()
	active_name = ""
	active_left = 0.0
	_reset_modifiers()
	_next_in = randf_range(30.0, 45.0)
	event_ended.emit()


static func _reset_modifiers() -> void:
	gravity_mult = 1.0
	slip_factor = 1.0
	tip_mult = 1.0
