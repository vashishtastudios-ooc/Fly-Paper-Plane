extends Node
## Flies flights by themselves for filming: the simple follower, or the precise one.
var main: Node
var plane: PaperPlane
var level: LevelRuntime
var _last_off := 0.0
var _simple: Node
var _precise: Node
func setup(m: Node) -> void:
	main = m
	_simple = load("res://tools/autopilot_test.gd").new()
	_precise = load("res://tools/pilot.gd").new()
func begin(index: int, precise: bool) -> void:
	var p := _precise if precise else _simple
	p.main = main
	p.plane = main.plane
	p.level = main.level
	p._last_off = 0.0
	p._log_t = -100000.0
	main.plane.autopilot = p._autopilot
