class_name PulseWave
extends RefCounted
## Each house has an arrival time on the SAME advancing front. Jumping never
## clears it. A fast player can be several buildings ahead of the falling edge.
var clock := 0.0
var due := 0.0
var active := false
var warning := 0.0
var bonus := 0.0

func start() -> void:
	active = true
	due = 0.76

func advance(dt: float) -> void:
	if active:
		clock += minf(dt, EscapeRules.MAX_TIMER_STEP)

func arrive(roof: RooftopGeometry, safe_time: float, nominal_leg: float,
		streak: int, shortcut: bool, relief: bool) -> void:
	var progress := clampf(roof.step_index / 38.0, 0.0, 1.0)
	# The wave follows the *course* rhythm, not the player's last hold.
	# A nominal leg is a centre jump, including its flight.
	var interval := nominal_leg + lerpf(0.22, -0.09, progress)
	var reserve := lerpf(2.08, 1.55, progress)
	bonus = (0.18 if streak >= 2 else 0.0) + (0.36 if shortcut else 0.0)
	if relief:
		bonus += 0.46
	warning = safe_time + 0.08
	if roof.step_index == 1:
		interval = 1.46
	# Bound the lead without reversing the order of falling buildings. A spent
	# lead can never eat the reaction + charge budget for either exit.
	var floor_time := maxf(due + 0.16, clock + safe_time)
	due = maxf(floor_time, minf(due + interval, clock + reserve)) + bonus
