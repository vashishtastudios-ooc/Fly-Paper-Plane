class_name MachineSounds
extends Node3D
## The Toy Factory's machines, heard from where they are: presses slam, gears tick, arms whirr,
## lasers buzz. They get louder as the plane comes near, so a player hears what's ahead.

## How each kind of machine sounds. stop: when it comes to a halt after moving; fast: as it
## swings past its top speed; tick: every so many radians it turns; loop: all the time.
const VOICES := {
	"press": {"stop": "slam", "db": 3.0, "speed": 6.0},
	"shutter": {"stop": "clang", "db": -1.0, "speed": 1.0},
	"crate": {"loop": "belt", "db": 0.0},
	"gear": {"tick": "tock", "db": 2.0, "step": 0.32},
	"paint": {"fast": "swish", "db": -9.0, "speed": 3.4},
	"robot": {"fast": "servo", "db": 0.0, "speed": 2.2},
	"toy": {"loop": "belt", "db": 0.0},
	"fan": {"loop": "fan", "db": 5.0},
	"laser": {"loop": "hum", "db": -5.0},
	"ram": {"stop": "thud", "db": 4.0, "speed": 1.2},
}
const AHEAD := 46.0
const BEHIND := 10.0

var machines: Array[Dictionary] = []
var _shots: Array[AudioStreamPlayer3D] = []
var _next := 0
var _loops := {}             # sound -> AudioStreamPlayer3D
## Per machine: last place, last turn, whether it was moving fast, and the turn since a tick.
var _seen := {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in 8:
		_shots.append(_player())
	for sound in ["belt", "fan", "hum"]:
		var p := _player()
		p.volume_db = -60.0
		_loops[sound] = p


func _player() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.unit_size = 7.0
	p.max_distance = 60.0
	p.max_db = 6.0
	p.attenuation_filter_cutoff_hz = 9000.0
	add_child(p)
	return p


func _physics_process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var quiet: bool = Game.state == Game.State.MENU
	var at := -cam.global_position.z
	var nearest := {}
	for i in machines.size():
		var m := machines[i]
		var ahead := float(m.s) - at
		if quiet or ahead > AHEAD or ahead < -BEHIND or not VOICES.has(m.kind):
			_seen.erase(i)
			continue
		var v: Dictionary = VOICES[m.kind]
		var body: Node3D = m.body
		if v.has("loop"):
			var d := body.global_position.distance_to(cam.global_position)
			if not nearest.has(v.loop) or d < nearest[v.loop][0]:
				nearest[v.loop] = [d, body.global_position, v.db]
		if m.fn != null and not v.has("loop"):
			_listen(i, v, body, delta)
	for sound in _loops:
		var p: AudioStreamPlayer3D = _loops[sound]
		var want := -60.0
		if nearest.has(sound):
			want = nearest[sound][2]
			p.global_position = nearest[sound][1] if p.volume_db < -40.0 else p.global_position.lerp(nearest[sound][1], 1.0 - exp(-10.0 * delta))
			if not p.playing and Audio.stream(sound):
				p.stream = Audio.stream(sound)
				p.play()
		p.volume_db = lerpf(p.volume_db, want, 1.0 - exp(-(5.0 if want > -50.0 else 2.0) * delta))
		if p.playing and p.volume_db < -52.0 and want < -50.0:
			p.stop()


## Plays a machine's one-off sounds from how it moves.
func _listen(i: int, v: Dictionary, body: Node3D, delta: float) -> void:
	# The far end of an arm or pendulum moves, not its hinge: follow a point out there as well.
	var tip := body.global_transform * Vector3(3.5, -4.0, 0)
	if not _seen.has(i):
		_seen[i] = {"at": body.global_position, "tip": tip, "turn": body.global_basis, "fast": false, "since": 0.0}
		return
	var o: Dictionary = _seen[i]
	var speed := maxf(body.global_position.distance_to(o.at), tip.distance_to(o.tip)) / maxf(delta, 0.001)
	var down: bool = body.global_position.y <= o.at.y + 0.001
	if v.has("tick"):
		o.since += (o.turn as Basis).get_rotation_quaternion().angle_to(body.global_basis.get_rotation_quaternion())
		if o.since > v.step:
			o.since = 0.0
			_shot(v.tick, body.global_position, v.db, 0.86 + 0.09 * (i % 5))
	elif speed < 60.0:
		if v.has("fast") and not o.fast and speed > v.speed and tip.distance_to(get_viewport().get_camera_3d().global_position) < 32.0:
			_shot(v.fast, body.global_position + Vector3(0, -2.0, 0), v.db, randf_range(0.8, 1.1))
		if v.has("stop") and o.fast and speed < v.speed * 0.2 and (v.stop != "slam" or down):
			_shot(v.stop, body.global_position, v.db, randf_range(0.92, 1.08))
		if speed > v.speed:
			o.fast = true
		elif speed < v.speed * (0.2 if v.has("stop") else 0.7):
			o.fast = false
	o.at = body.global_position
	o.tip = tip
	o.turn = body.global_basis


func _shot(sound: String, at: Vector3, db: float, pitch: float) -> void:
	var s := Audio.stream(sound)
	if s == null:
		return
	var p := _shots[_next]
	_next = (_next + 1) % _shots.size()
	p.stream = s
	p.global_position = at
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()
	played[sound] = int(played.get(sound, 0)) + 1


## How often each one-off has played (for tests).
var played := {}
