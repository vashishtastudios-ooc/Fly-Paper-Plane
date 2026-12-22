class_name SnowTerrain
extends RefCounted
## Snowpeak Mountain's ground: one long valley run down from the summit (z = 0) to the village
## (z about -1850), 550 m lower. Everything is described along the run by `s` = metres down it
## (s = -z): the middle of the run (centre), the height of its floor, how wide the floor is, and
## how high and steep the walls beside it are. The tables are worked out once, a value per metre.

const S0 := -160
const S1 := 2040
const SUMMIT_Y := 585.0
## Where things are, in metres down the run.
const LEDGE := 418.0
const TUNNEL := Vector2(700.0, 792.0)
const LODGE := 905.0
const GORGE := Vector2(1006.0, 1402.0)
const CAVE := Vector2(1176.0, 1292.0)
const ICEFALL := 1420.0
const LAKE := Vector2(1450.0, 1562.0)
const VILLAGE := Vector2(1600.0, 1836.0)
const SQUARE := 1866.0
const BOUNDS_SIDE := 75.0

## Steepness (metres down per metre along) from each s on.
const SLOPES := [[-160, 0.42], [-14, 0.0], [20, 0.52], [118, 0.33], [400, 0.95], [438, 0.28], [676, 0.3], [812, 0.05], [928, 0.46],
	[1006, 0.34], [1402, 1.02], [1440, 0.0], [1572, 0.15], [1840, 0.0]]
## Half width of the floor, height of the walls and how far they take to rise, from each s on.
const SHAPE := [[-160, 9, 10, 16], [-14, 15, 5, 22], [24, 17, 9, 24], [118, 21, 7, 24], [400, 27, 14, 18], [438, 33, 8, 28], [660, 19, 9, 20],
	[690, 12, 12, 16], [800, 20, 8, 22], [840, 40, 6, 26], [945, 15, 20, 13], [1006, 8.5, 34, 7], [1395, 9.5, 36, 8], [1412, 22, 40, 20], [1446, 58, 12, 30], [1600, 40, 5, 34]]

## The racing line down the whole mountain: [s, metres right of the middle, metres above the
## floor]. The flights, the slalom flags and the gaps in the scenery all come from this.
const LINE := [[0, 0, 1.7], [22, 0, 3.6], [60, 0, 5.5], [112, 4, 5.0], [160, 9, 4.0], [208, -9, 4.0], [256, 9, 4.0], [304, -9, 4.0], [352, 7, 4.2],
	[395, 0, 5.5], [420, 0, 7.5], [450, 0, 6.0], [492, -13, 4.6], [540, -3, 4.2], [585, 13, 4.4], [632, -7, 4.4], [672, 0, 3.6], [700, 0, 3.0],
	[730, 1.6, 2.9], [762, -1.6, 2.9], [792, 0, 3.2], [825, -3, 5.5], [880, -11, 7.0], [930, -5, 7.0], [975, 0, 7.5], [1006, 0, 7.0],
	[1042, -2.4, 4.6], [1086, 2.6, 11.5], [1130, -2.4, 4.6], [1176, 0, 5.0], [1212, 2.7, 5.0], [1252, -2.7, 5.0], [1292, 0, 5.0],
	[1345, 1.5, 4.4], [1385, 0, 7.0], [1412, 0, 9.5], [1440, 0, 7.0], [1466, 0, 2.6], [1492, 4.5, 2.0], [1520, -4.5, 2.0], [1550, 0, 2.6],
	[1590, 0, 5.0], [1640, 3, 4.8], [1690, -3, 4.8], [1740, 3, 4.6], [1790, 0, 4.4], [1836, 0, 3.4], [1866, 0, 0.4]]

static var _h := PackedFloat32Array()
static var _c := PackedFloat32Array()
static var _w := PackedFloat32Array()
static var _wall := PackedFloat32Array()
static var _run := PackedFloat32Array()


static func _setup() -> void:
	if not _h.is_empty():
		return
	var n := S1 - S0 + 1
	var slope := PackedFloat32Array()
	var w := PackedFloat32Array()
	var wall := PackedFloat32Array()
	var run := PackedFloat32Array()
	for a in [slope, w, wall, run, _c]:
		a.resize(n)
	for i in n:
		var s := float(S0 + i)
		slope[i] = _step_at(SLOPES, s, 1)
		w[i] = _step_at(SHAPE, s, 1)
		wall[i] = _step_at(SHAPE, s, 2)
		run[i] = _step_at(SHAPE, s, 3)
		# The run swings from side to side, straightening out at the top and in the village.
		var k := smoothstep(30.0, 170.0, s) * (1.0 - smoothstep(1440.0, 1610.0, s))
		_c[i] = (24.0 * sin(s * 0.0108) + 13.0 * sin(s * 0.0225 + 1.2)) * k
	slope = _soften(slope, 7)
	_w = _soften(w, 9)
	_wall = _soften(wall, 9)
	_run = _soften(run, 9)
	_h.resize(n)
	var y := 0.0
	for i in n:
		_h[i] = y
		y -= slope[i]
	var lift := SUMMIT_Y - _h[-S0]
	for i in n:
		_h[i] += lift


static func _step_at(table: Array, s: float, col: int) -> float:
	var v: float = table[0][col]
	for row in table:
		if s >= row[0]:
			v = row[col]
	return v


## Two passes of a running average `r` metres either way.
static func _soften(a: PackedFloat32Array, r: int) -> PackedFloat32Array:
	for pass_i in 2:
		var out := PackedFloat32Array()
		out.resize(a.size())
		var sum := 0.0
		for i in range(-r, r + 1):
			sum += a[clampi(i, 0, a.size() - 1)]
		for i in a.size():
			out[i] = sum / (2 * r + 1)
			sum += a[clampi(i + r + 1, 0, a.size() - 1)] - a[clampi(i - r, 0, a.size() - 1)]
		a = out
	return a


static func _at(t: PackedFloat32Array, s: float) -> float:
	var f := clampf(s - S0, 0.0, float(S1 - S0) - 0.001)
	var i := int(f)
	return lerpf(t[i], t[i + 1], f - i)


## x of the middle of the run.
static func centre(s: float) -> float:
	_setup()
	return _at(_c, s)


## Height of the floor of the run.
static func floor_y(s: float) -> float:
	_setup()
	return _at(_h, s)


static func half_width(s: float) -> float:
	_setup()
	return _at(_w, s)


static func wall_run(s: float) -> float:
	_setup()
	return _at(_run, s)


static func wall_height(s: float) -> float:
	_setup()
	return _at(_wall, s)


## Heading of the run at s (yaw: forward = (-sin, 0, -cos)).
static func yaw(s: float) -> float:
	return atan2(-(centre(s + 1.0) - centre(s - 1.0)), 2.0)


## World position `u` metres right of the middle at s, `up` above the floor of the run.
static func at(s: float, u := 0.0, up := 0.0) -> Vector3:
	return Vector3(centre(s) + u, floor_y(s) + up, -s)


static func ground_height(x: float, z: float) -> float:
	_setup()
	var s := -z
	var f := absf(x - _at(_c, s)) - _at(_w, s)
	var h := _at(_h, s)
	if f <= 0.0:
		return h
	var run := _at(_run, s)
	h += _at(_wall, s) * smoothstep(0.0, run, f)
	if f > run * 0.6:
		# The mountainside climbing away from the run, with shoulders and gullies.
		var o := f - run * 0.6
		var side := 1.0 if x > _at(_c, s) else -1.0
		h += o * 0.24 + minf(o * 0.2, 26.0) * sin(s * 0.021 + side * 1.7 + x * 0.013) * sin(s * 0.0083 - x * 0.019 + side)
		h += maxf(o - 90.0, 0.0) * 0.35
	return h


static func water_name(_x: float, _z: float) -> String:
	return "the icy stream"


static func out_of_bounds(p: Vector3) -> bool:
	var s := -p.z
	if s < -60.0 or s > 1960.0:
		return true
	var f := absf(p.x - centre(s)) - half_width(s) - wall_run(s)
	return f > BOUNDS_SIDE or p.y > floor_y(s) + 150.0


## The racing line at s: (metres right of the middle, metres above the floor).
static func line(s: float) -> Vector2:
	var i := 0
	while i < LINE.size() - 2 and s > LINE[i + 1][0]:
		i += 1
	var a: Array = LINE[i]
	var b: Array = LINE[i + 1]
	var f := clampf((s - a[0]) / float(b[0] - a[0]), 0.0, 1.0)
	var p: Array = LINE[maxi(i - 1, 0)]
	var q: Array = LINE[mini(i + 2, LINE.size() - 1)]
	var out := Vector2.ZERO
	for k in 2:
		# Smooth through every point, level at the tips of the bends (no overshoot).
		var d := float(b[0] - a[0])
		var m0 := _tip(p[k + 1], a[k + 1], b[k + 1], float(a[0] - p[0]), d) * d
		var m1 := _tip(a[k + 1], b[k + 1], q[k + 1], d, float(q[0] - b[0])) * d
		var f2 := f * f
		var f3 := f2 * f
		out[k] = (2 * f3 - 3 * f2 + 1) * a[k + 1] + (f3 - 2 * f2 + f) * m0 + (-2 * f3 + 3 * f2) * b[k + 1] + (f3 - f2) * m1
	return out


static func _tip(a: float, b: float, c: float, d0: float, d1: float) -> float:
	if (b - a) * (c - b) <= 0.0 or d0 <= 0.0 or d1 <= 0.0:
		return 0.0
	return 2.0 / (d0 / (b - a) + d1 / (c - b))


## World position on the racing line (the floor's bumps smoothed out over `soft` metres).
static func line_at(s: float, soft := 22.0) -> Vector3:
	var l := line(s)
	var y := 0.0
	for k in range(-4, 5):
		y += floor_y(s + soft * k / 4.0)
	return Vector3(centre(s) + l.x, y / 9.0 + l.y, -s)


## Keeps the camera inside the narrow parts of the run, so a gorge wall never lifts it out.
static func keep_inside(p: Vector3) -> Vector3:
	var s := -p.z
	var w := half_width(s)
	if w < 14.0:
		var c := centre(s)
		p.x = clampf(p.x, c - w + 0.3, c + w - 0.3)
	return p
