class_name ChargeTimer
extends RefCounted
## How long the jump button has been held, in seconds of charge.
##
## The hold is the sum of process deltas: frame-rate independent, and exactly
## the charge drawn on the last rendered frame. A delta cannot see two cases,
## so the timer also reads a microsecond clock:
##
##  * Godot caps one process delta at max_physics_steps_per_frame /
##    physics_ticks_per_second (8/60 s). Alongside the delta sum runs a
##    wall-clock twin (the press frame's delta, then the time between ticks);
##    once a delta reaches the cap the hold is the larger of the two.
##  * Input is dispatched at the start of a frame, before _process. A release
##    that waited through a stall is handled before any delta has counted
##    that stall. The delta sum already holds one frame for the end of the
##    hold: the press frame's delta, which ran before the press was seen. On
##    release, when the time since the last tick is a stall (at least 2.5
##    normal frames, so one dropped frame is not), that stand-in is replaced
##    by the time really waited, so
##    the hold equals the time between the press and release handlers, the
##    same clock Ranked uses. Nothing is counted twice: a tick counts the time
##    up to itself and the release counts only the time after the last tick.
##
## Below the stall threshold nothing changes: at a steady frame rate the jump
## uses exactly the charge on screen.
##
## The clock is injectable (deterministic tests pass a ManualClock). Real-frame
## harnesses that run under --fixed-fps or Movie Maker, where deltas are
## synthetic and wall time means nothing, set use_wall_clock = false so their
## results follow engine time only.

## A release this many normal frames after the last tick counts as a stall.
## A normal frame is the shorter of the press frame and the last frame.
const STALL_FACTOR := 2.5
## Shortest frame the stall test assumes (a 240 Hz display).
const MIN_FRAME := 1.0 / 240.0

static var use_wall_clock: bool = true

## Returns the current time in microseconds.
var clock: Callable = Time.get_ticks_usec
## The hold never exceeds this (JumpTuning.max_charge_time).
var max_time: float = 1.4

## Seconds of charge after the last tick (or the release).
var held: float = 0.0
## Sum of process deltas since the press.
var plain: float = 0.0
## Wall-clock twin of the hold.
var wall: float = 0.0
var ticks: int = 0
var first_delta: float = 0.0
var last_delta: float = 0.0
var long_frame: bool = false
## Wall time from the last tick to the release handler, in seconds.
var release_gap: float = 0.0
## Seconds the release added for a stall after the last tick (0 if none).
var stall_added: float = 0.0
var _tick_us: int = -1


static func delta_cap() -> float:
	return float(Engine.max_physics_steps_per_frame) / float(Engine.physics_ticks_per_second)


func press() -> void:
	held = 0.0
	plain = 0.0
	wall = 0.0
	ticks = 0
	first_delta = 0.0
	last_delta = 0.0
	long_frame = false
	release_gap = 0.0
	stall_added = 0.0
	_tick_us = -1


## Counts one process frame while the button is held; returns the hold.
func tick(delta: float) -> float:
	var now: int = clock.call()
	if ticks == 0:
		first_delta = delta
		wall += delta
	else:
		wall += (now - _tick_us) / 1000000.0
	_tick_us = now
	last_delta = delta
	ticks += 1
	plain += delta
	if use_wall_clock and delta >= delta_cap() * 0.9:
		long_frame = true
	held = minf(_base(), max_time)
	return held


## Ends the hold when the release is handled; returns the final hold.
func release() -> float:
	release_gap = 0.0
	stall_added = 0.0
	if ticks == 0 or not use_wall_clock:
		return held
	var gap: float = (int(clock.call()) - _tick_us) / 1000000.0
	release_gap = gap
	var normal := maxf(minf(first_delta, last_delta), MIN_FRAME)
	if gap < STALL_FACTOR * normal or gap <= first_delta:
		return held
	var final := minf(_base() - first_delta + gap, max_time)
	if final > held:
		stall_added = final - held
		held = final
	return held


func _base() -> float:
	return maxf(plain, wall) if long_frame else plain


## A clock that only moves when told to; for deterministic tests.
class ManualClock:
	extends RefCounted
	var usec: int = 1000000

	func now() -> int:
		return usec

	func advance(seconds: float) -> void:
		usec += int(round(seconds * 1000000.0))
