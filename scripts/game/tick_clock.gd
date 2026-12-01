class_name TickClock
extends Node
## Accumulator-based simulation clock with hitstop support.

signal ticked

@export var interval: float = 0.15

var running: bool = false

var _accum: float = 0.0
var _hitstop_remaining: float = 0.0


func _process(delta: float) -> void:
	if running:
		advance(delta)


## Advances the clock by `delta` seconds, emitting `ticked` at most once per call.
func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	var effective_delta: float = delta
	if _hitstop_remaining > 0.0:
		if delta <= _hitstop_remaining:
			_hitstop_remaining -= delta
			return
		effective_delta = delta - _hitstop_remaining
		_hitstop_remaining = 0.0
	_accum += effective_delta
	if interval > 0.0 and _accum >= interval:
		_accum -= interval
		# Discard backlog after a single tick so lag spikes never burst multiple steps.
		if _accum >= interval:
			_accum = 0.0
		ticked.emit()


## Freezes clock progression for at least `seconds` seconds.
func hitstop(seconds: float) -> void:
	if seconds <= 0.0:
		return
	_hitstop_remaining = maxf(_hitstop_remaining, seconds)


## Clears accumulated tick time and any active hitstop.
func reset_accumulator() -> void:
	_accum = 0.0
	_hitstop_remaining = 0.0


## Returns normalized [0.0, 1.0] progress toward the next tick.
func progress() -> float:
	if interval <= 0.0:
		return 1.0
	return clampf(_accum / interval, 0.0, 1.0)
