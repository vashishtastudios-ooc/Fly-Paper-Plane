class_name CityHome
extends "res://props/open_house.gd"
## A whole floor of a City Rooftops building with its windows thrown open, so the paper plane can
## fly in one side and bank out of another (flight 4, "Knock, Knock"). CityBlock builds the
## building round it (see a lot's "hollow"); this builds the outer walls of that floor and
## everything inside. Origin = ground at the centre of the lot, local +X east, +Z south.
## `layout`: "loft" (an artist's studio), "disco" (a dance studio under a mirror ball), "bakery"
## (a kitchen) or "plants" (a plant shop).

enum { N, S, W, E }

const WT := 0.3
const HALF := 7.5
const GREENS := [Color("#4f8a45"), Color("#6fa850"), Color("#8fc05f"), Color("#3f7a52"), Color("#a9c96a")]

## Height of the room's floor above the ground, and of its ceiling above the floor.
var floor_y := 12.6
var room_h := 6.0
var brick := false

## The slowly turning thing in the room (a mobile or the mirror ball), if any.
var _spin: Node3D
var _spin_speed := 0.3
## The mirror ball's spots of light on the walls, and their directions from the ball.
var _dots: MultiMeshInstance3D
var _dot_dirs: Array[Vector3] = []
var _ball := Vector3.ZERO
var _dot_a := 0.0


func _layout(b: MeshBuilder) -> void:
	_built = true
	width = HALF * 2.0
	depth = HALF * 2.0
	hw = HALF
	hd = HALF
	_rng.seed = seed_value
	match layout:
		"disco": _disco(b)
		"bakery": _bakery(b)
		"plants": _plants(b)
		_: _loft(b)


func _after_build() -> void:
	super()
	match layout:
		"loft": _loft_mobile()
		"disco": _mirror_ball()
		"bakery": _menu_board()
	set_process(_spin != null)


func _draw_distance() -> float:
	return 220.0


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > 80.0:
		return
	_spin.rotation.y += delta * _spin_speed
	if _dots:
		_dot_a += delta * _spin_speed
		_place_dots()


# --- The shell ---------------------------------------------------------------------------------

## Windows in a wall: centred at `u` along it, `w` wide, from y0 to y1 above the floor.
static func _open(u: float, w: float, y0: float, y1: float) -> Dictionary:
	return {"x0": u - w * 0.5, "x1": u + w * 0.5, "y0": y0, "y1": y1, "kind": "open"}


static func _glass(u: float, w: float, y0: float, y1: float) -> Dictionary:
	return {"x0": u - w * 0.5, "x1": u + w * 0.5, "y0": y0, "y1": y1, "kind": "glass"}


## A box on one face: u0..u1 along it, y0..y1 up (from the floor), d0..d1 inward from outside.
func _face_aabb(face: int, u0: float, u1: float, y0: float, y1: float, d0: float, d1: float) -> AABB:
	var a: Vector3
	var c: Vector3
	match face:
		N:
			a = Vector3(u0, y0, -HALF + d0)
			c = Vector3(u1, y1, -HALF + d1)
		S:
			a = Vector3(u0, y0, HALF - d1)
			c = Vector3(u1, y1, HALF - d0)
		W:
			a = Vector3(-HALF + d0, y0, u0)
			c = Vector3(-HALF + d1, y1, u1)
		_:
			a = Vector3(HALF - d1, y0, u0)
			c = Vector3(HALF - d0, y1, u1)
	return AABB(a + Vector3(0, floor_y, 0), c - a)


func _fbox(b: MeshBuilder, kind: String, face: int, u0: float, u1: float, y0: float, y1: float, d0: float, d1: float, col: Color) -> void:
	var r := _face_aabb(face, u0, u1, y0, y1, d0, d1)
	b.box_mm(_m(kind), r.position, r.end, col)


static func _outward(face: int) -> Vector3:
	return [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT][face]


## A point in the room: y is measured from its floor.
func _at(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, floor_y + y, z)


## The four outer walls with their windows (holes: one list per face N, S, W, E), the corners,
## the floor and the ceiling.
func _shell(b: MeshBuilder, holes: Array, paper: Color, floor_kind: String, floor_col: Color, steel: bool) -> void:
	var ext := "brick" if brick else "plaster"
	var e := HALF - WT
	for face in 4:
		for r in _rects(-e, e, 0.0, room_h, holes[face]):
			_fbox(b, ext, face, r[0], r[1], r[2], r[3], 0.0, WT * 0.5, wall_color)
			_fbox(b, "plaster", face, r[0], r[1], r[2], r[3], WT * 0.5, WT, paper)
			var c := _face_aabb(face, r[0], r[1], r[2], r[3], 0.0, WT)
			add_box("wall", c.get_center(), c.size)
		for h: Dictionary in holes[face]:
			_hole_trim(b, face, h, steel)
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var p := _at(cx * (HALF - WT * 0.5), room_h * 0.5, cz * (HALF - WT * 0.5))
			b.box_at(_m(ext), p, Vector3(WT, room_h, WT), wall_color)
			add_box("wall", p, Vector3(WT, room_h, WT))
	b.box_mm(_m(floor_kind), _at(-e, 0, -e), _at(e, 0.03, e), floor_col, 4)
	var cy := room_h - 0.03
	b.quad(_m("plaster"), _at(-e, cy, -e), _at(e, cy, -e), _at(e, cy, e), _at(-e, cy, e), Color("#f6f1e6"))


## Frame and sill round a window; glass and glazing bars in the shut ones.
func _hole_trim(b: MeshBuilder, face: int, h: Dictionary, steel: bool) -> void:
	var open: bool = h.kind == "open"
	var col := Color("#3b3f46") if steel else Color("#f6f1e6")
	# The open windows wear a warm painted frame, so the way through reads at a glance.
	if open:
		col = Color("#f2b64a")
	var f := 0.12 if open else 0.07
	# The frame covers the cut edge of the wall, a hair proud of it so the two never flicker.
	var lip := 0.015
	for x in [h.x0 - f, h.x1 - lip]:
		_fbox(b, "solid", face, x, x + f + lip, h.y0 - f, h.y1 + f, -0.05, WT + 0.04, col)
	_fbox(b, "solid", face, h.x0, h.x1, h.y1 - lip, h.y1 + f - 0.005, -0.045, WT + 0.035, col)
	_fbox(b, "solid", face, h.x0 - f - 0.05, h.x1 + f + 0.05, h.y0 - 0.1, h.y0 + lip, -0.16, WT + 0.1, Color("#e4dccd"))
	sun_openings.append({"center": _face_aabb(face, h.x0, h.x1, h.y0, h.y1, 0.0, 0.0).get_center(),
		"size": Vector2(h.x1 - h.x0, h.y1 - h.y0), "normal": _outward(face), "floor": floor_y, "reach": HALF * 2.0 - 1.0,
		"room": AABB(Vector3(-HALF + WT, floor_y, -HALF + WT), Vector3(HALF - WT, 0, HALF - WT) * 2.0 + Vector3(0, room_h, 0))})
	if open:
		# The casements, swung right back against the outside wall.
		for s in [-1.0, 1.0]:
			var x: float = h.x0 - f - 0.75 if s < 0.0 else h.x1 + f + 0.05
			if absf(x + 0.35) > HALF - 0.4:
				continue
			_fbox(b, "solid", face, x, x + 0.7, h.y0, h.y1, -0.1, -0.04, col)
			_fbox(b, "glass", face, x + 0.08, x + 0.62, h.y0 + 0.08, h.y1 - 0.08, -0.12, -0.02, Color("#5f86a6"))
			for k in range(1, 3):
				var y := lerpf(h.y0, h.y1, k / 3.0)
				_fbox(b, "solid", face, x + 0.04, x + 0.66, y - 0.03, y + 0.03, -0.14, 0.0, col)
		return
	_fbox(b, "glass_clear", face, h.x0, h.x1, h.y0, h.y1, WT * 0.5 - 0.015, WT * 0.5 + 0.015, Color("#cfe6f2"))
	var c := _face_aabb(face, h.x0, h.x1, h.y0, h.y1, 0.05, WT - 0.05)
	add_box("glass", c.get_center(), c.size)
	var nx := maxi(2, int(round((h.x1 - h.x0) / 0.9)))
	var ny := maxi(2, int(round((h.y1 - h.y0) / 0.9)))
	for i in range(1, nx):
		var x := lerpf(h.x0, h.x1, float(i) / nx)
		_fbox(b, "solid", face, x - 0.025, x + 0.025, h.y0, h.y1, 0.1, 0.2, col)
	for i in range(1, ny):
		var y := lerpf(h.y0, h.y1, float(i) / ny)
		_fbox(b, "solid", face, h.x0, h.x1, y - 0.025, y + 0.025, 0.1, 0.2, col)


## A few exposed beams across the ceiling.
func _beams(b: MeshBuilder, n: int, col: Color) -> void:
	for i in n:
		var z := lerpf(-HALF + 1.6, HALF - 1.6, float(i) / (n - 1))
		b.box_mm(_m("wood"), _at(-HALF + WT, room_h - 0.3, z - 0.12), _at(HALF - WT, room_h - 0.03, z + 0.12), col)


func _label(text: String, at: Vector3, yaw: float, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIKit.display_font()
	l.font_size = size
	l.pixel_size = 0.005
	l.modulate = col
	l.outline_size = 0
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 60.0
	add_child(l)
	return l


# --- The artist's loft: in through the south window, bank right, out of the east one -----------

func _loft(b: MeshBuilder) -> void:
	_shell(b, [
		[_glass(-4.6, 3.6, 0.5, 5.0), _glass(0.0, 3.6, 0.5, 5.0), _glass(4.6, 3.6, 0.5, 5.0)],
		[_open(-4.9, 3.8, 0.5, 4.3), _glass(0.6, 2.6, 0.5, 2.5), _glass(4.6, 2.6, 3.6, 5.2)],
		[_glass(4.9, 2.4, 0.9, 3.2)],
		[_open(-3.8, 4.6, 0.4, 4.3), _glass(1.4, 2.6, 0.5, 2.5), _glass(4.9, 2.6, 3.6, 5.2)],
	], Color("#f3efe6"), "wood", Color("#c9a27e"), true)
	_beams(b, 5, Color("#8a6a52"))
	var solid := _m("solid")
	var wood := _m("wood")
	var paints := [Color("#e8546a"), Color("#2f8fd6"), Color("#f2c14e"), Color("#3fae7a"), Color("#8a5aa8"), Color("#f28a3c")]
	# Years of paint on the floorboards.
	for i in 60:
		var p := _at(_rng.randf_range(-6.8, 4.0), 0.03, _rng.randf_range(-6.8, 1.0))
		var r := _rng.randf_range(0.04, 0.2) * (2.0 if i % 9 == 0 else 1.0)
		b.cylinder(solid, Transform3D(Basis(), p), r, r, 0.004 + (i % 5) * 0.001, 9, paints[i % paints.size()])
	# Huge canvases leaning along the west wall, and two more on easels.
	_canvas(b, Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -0.06), _at(-6.95, 1.75, -4.6)), Vector2(3.4, 3.2), paints, 0)
	_canvas(b, Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -0.06), _at(-6.95, 1.5, -0.9)), Vector2(2.8, 2.7), paints, 1)
	_easel(b, _at(-4.6, 0, -3.4), 0.9, paints, 2)
	_easel(b, _at(-1.9, 0, -5.3), 0.15, paints, 3)
	# A work table crowded with paint pots and brushes in jars.
	_furn(b, "wood", _at(1.4, 0.82, -6.9), _at(4.6, 0.9, -5.9), Color("#a87a4f"))
	for lx in [1.5, 4.5]:
		for lz in [-6.8, -6.0]:
			b.box_mm(wood, _at(lx - 0.05, 0, lz - 0.05), _at(lx + 0.05, 0.82, lz + 0.05), Color("#8a6a52"))
	for i in 12:
		var p := _at(1.6 + (i % 6) * 0.5, 0.9, -6.65 + (0.45 if i >= 6 else 0.0) + _rng.randf_range(-0.05, 0.05))
		b.cylinder(_m("metal"), Transform3D(Basis(), p), 0.1, 0.1, 0.2, 10, Color("#d5d9dc"))
		b.cylinder(solid, Transform3D(Basis(), p + Vector3(0, 0.2, 0)), 0.095, 0.095, 0.006, 10, paints[i % 6])
	for j in 2:
		var jar := _at(2.4 + j * 1.3, 0.9, -6.05)
		b.cylinder(_m("glass"), Transform3D(Basis(), jar), 0.07, 0.08, 0.18, 8, Color("#a9c9db"))
		for k in 5:
			var a := TAU * k / 5.0
			b.box(wood, Transform3D(Basis(Vector3(sin(a), 0, cos(a)), 0.25), jar + Vector3(0, 0.28, 0)), Vector3(0.015, 0.36, 0.015), Color("#e0b27a"))
	# A sculpture of painted hoops on a plinth.
	b.cylinder(_m("stone"), Transform3D(Basis(), _at(-5.4, 0, -6.2)), 0.5, 0.5, 0.45, 14, Color("#e6dccb"))
	for k in 4:
		var ring := PackedVector3Array()
		var basis := Basis(Vector3.UP, k * 0.8) * Basis(Vector3.RIGHT, PI * 0.5)
		for i in 21:
			var a := TAU * i / 20.0
			ring.append(_at(-5.4, 1.35, -6.2) + basis * Vector3(cos(a), 0, sin(a)) * (0.85 - k * 0.14))
		b.tube(solid, ring, 0.05, 6, paints[k])
	add_cylinder("furniture", _at(-5.4, 0, -6.2), 0.85, 2.2)
	# The sleeping platform on posts over a sofa corner, with a ladder up to it.
	var mz := 2.9
	b.box_mm(wood, _at(1.0, mz, 2.4), _at(HALF - WT, mz + 0.18, HALF - WT), Color("#b98a5e"))
	add_box("furniture", _at(4.1, mz + 0.09, 4.8), Vector3(6.2, 0.18, 4.8))
	for p in [Vector2(1.15, 2.55), Vector2(4.2, 2.55), Vector2(1.15, 6.9)]:
		b.box_mm(wood, _at(p.x - 0.09, 0, p.y - 0.09), _at(p.x + 0.09, mz, p.y + 0.09), Color("#8a6a52"))
		add_box("furniture", _at(p.x, mz * 0.5, p.y), Vector3(0.18, mz, 0.18))
	for seg in [[1.05, 2.45, 7.2, 2.5], [1.05, 2.45, 1.1, 5.9]]:
		for yy in [0.45, 0.9]:
			b.box_mm(_m("metal"), _at(seg[0], mz + yy, seg[1]), _at(seg[2], mz + yy + 0.05, seg[3]), Color("#3b3f46"))
	for k in 6:
		b.box_mm(_m("metal"), _at(1.05 + k * 1.22, mz + 0.18, 2.45), _at(1.1 + k * 1.22, mz + 0.95, 2.5), Color("#3b3f46"))
	add_box("furniture", _at(4.1, mz + 0.55, 2.47), Vector3(6.2, 0.9, 0.08))
	add_box("furniture", _at(1.08, mz + 0.55, 4.2), Vector3(0.08, 0.9, 3.5))
	for k in 8:
		b.box_mm(wood, _at(0.7, 0.35 * (k + 1), 6.0), _at(0.76, 0.35 * (k + 1) + 0.05, 6.6), Color("#c9a27e"))
	for z in [5.97, 6.6]:
		b.box_mm(wood, _at(0.68, 0, z), _at(0.78, mz + 0.9, z + 0.05), Color("#8a6a52"))
	_bed(b, _at(4.6, mz + 0.18, 4.6), _at(6.6, mz + 0.18, 7.1), Color("#e0a43a"), 0.35)
	_floor_lamp(b, _at(3.8, mz + 0.18, 6.7))
	_rug(b, Vector2(2.4, 3.2), Vector2(6.2, 6.4), floor_y + 0.03, Color("#c8423b"), Color("#f2d58f"))
	_sofa(b, _at(6.1, 0, 3.4), _at(7.1, 0, 5.9), Vector3.LEFT, Color("#2f6f8f"))
	_armchair(b, _at(3.2, 0, 6.3), Vector3.FORWARD, Color("#e0a43a"))
	_furn(b, "wood", _at(4.2, 0.0, 4.2), _at(5.2, 0.36, 5.0), Color("#a87a4f"))
	_plant(b, _at(-6.6, 0, 2.6), 1.7)
	_plant(b, _at(6.6, 0, -6.6), 1.5)
	_plant(b, _at(6.8, 0, -0.9), 1.1)
	_lights.append([_at(-2.0, 4.6, -1.0), Color("#ffe6c2"), 1.1, 11.0])
	_lights.append([_at(4.4, 2.3, 4.8), Color("#ffb870"), 1.0, 5.5])


## A painting: a pale canvas with a few big brushy shapes (facing +Z of xf).
func _canvas(b: MeshBuilder, xf: Transform3D, size: Vector2, paints: Array, style: int) -> void:
	var solid := _m("solid")
	b.box(_m("wood"), xf * Transform3D(Basis(), Vector3(0, 0, -0.04)), Vector3(size.x + 0.04, size.y + 0.04, 0.06), Color("#b98a5e"))
	b.box(_m("plaster"), xf, Vector3(size.x, size.y, 0.03), Color("#fbf6ea"))
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	var s := minf(size.x, size.y)
	var z := 0.016
	match style:
		0:
			# Sunrise over blue hills.
			b.cylinder(solid, xf * Transform3D(flat, Vector3(size.x * 0.12, size.y * 0.12, z)), s * 0.26, s * 0.26, 0.004, 24, paints[5])
			for k in 3:
				b.box(solid, xf * Transform3D(Basis(Vector3.BACK, 0.12 - k * 0.1), Vector3((k - 1) * 0.12, -size.y * (0.16 + k * 0.1), z + 0.004 * (k + 1))), Vector3(size.x * 0.84, size.y * 0.14, 0.004), (paints[1] as Color).darkened(k * 0.16))
		1:
			# Bubbles.
			for k in 5:
				var p := Vector3(sin(k * 2.2) * size.x * 0.26, cos(k * 1.7) * size.y * 0.27, z + k * 0.004)
				b.cylinder(solid, xf * Transform3D(flat, p), s * (0.2 - k * 0.025), s * (0.2 - k * 0.025), 0.004, 20, paints[k])
		2:
			# Dancing stripes.
			for k in 6:
				b.box(solid, xf * Transform3D(Basis(Vector3.BACK, 0.25 * sin(k * 1.9)), Vector3(lerpf(-0.32, 0.32, k / 5.0) * size.x, 0, z + k * 0.003)), Vector3(size.x * 0.1, size.y * 0.72, 0.004), paints[k])
		_:
			# A red paper plane on blue.
			b.box(solid, xf * Transform3D(Basis(), Vector3(0, 0, z)), Vector3(size.x * 0.88, size.y * 0.88, 0.004), Color("#8fc7e8"))
			var zz := z + 0.006
			b.poly(solid, PackedVector3Array([xf * Vector3(size.x * 0.3, size.y * 0.26, zz), xf * Vector3(-size.x * 0.32, size.y * 0.08, zz), xf * Vector3(-size.x * 0.08, -size.y * 0.04, zz)]), paints[0])
			b.poly(solid, PackedVector3Array([xf * Vector3(size.x * 0.3, size.y * 0.26, zz), xf * Vector3(-size.x * 0.08, -size.y * 0.04, zz), xf * Vector3(size.x * 0.06, -size.y * 0.3, zz)]), (paints[0] as Color).darkened(0.25))


func _easel(b: MeshBuilder, at: Vector3, yaw: float, paints: Array, style: int) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var wood := _m("wood")
	for s in [-1.0, 1.0]:
		b.box(wood, Transform3D(basis * Basis(Vector3.BACK, s * 0.12), at + basis * Vector3(s * 0.35, 1.0, 0)), Vector3(0.06, 2.05, 0.05), Color("#c9a27e"))
	b.box(wood, Transform3D(basis * Basis(Vector3.RIGHT, 0.3), at + basis * Vector3(0, 0.95, -0.35)), Vector3(0.05, 2.0, 0.05), Color("#c9a27e"))
	b.box(wood, Transform3D(basis, at + basis * Vector3(0, 0.75, 0.06)), Vector3(1.0, 0.05, 0.14), Color("#c9a27e"))
	_canvas(b, Transform3D(basis * Basis(Vector3.RIGHT, -0.08), at + basis * Vector3(0, 1.45, 0.08)), Vector2(1.3, 1.3), paints, style)
	add_cylinder("furniture", at, 0.6, 2.1)


## A mobile of little paper planes turning slowly under the beams.
func _loft_mobile() -> void:
	_spin = Node3D.new()
	_spin.name = "Mobile"
	_spin.position = _at(-0.6, 5.55, -0.4)
	_spin_speed = 0.22
	var mb := MeshBuilder.new()
	var cols := [Color("#e8546a"), Color("#f2c14e"), Color("#6fb4e8"), Color("#7fd08c"), Color("#f6f1e6")]
	mb.cylinder(_m("metal"), Transform3D(), 0.01, 0.01, 0.42, 4, Color("#3b3f46"))
	for k in 5:
		var a := TAU * k / 5.0
		var tip := Vector3(cos(a), 0, sin(a)) * (1.2 + (k % 2) * 0.45)
		mb.tube(_m("metal"), PackedVector3Array([Vector3.ZERO, tip]), 0.012, 4, Color("#3b3f46"))
		var drop := 0.45 + (k % 3) * 0.2
		mb.tube(_m("rope"), PackedVector3Array([tip, tip - Vector3(0, drop, 0)]), 0.006, 3, Color("#6b5a4a"))
		var p := tip - Vector3(0, drop + 0.03, 0)
		var basis := Basis(Vector3.UP, -a)
		for s in [-1.0, 1.0]:
			mb.poly(_m("cloth"), PackedVector3Array([p + basis * Vector3(0, 0, -0.32), p + basis * Vector3(s * 0.27, 0.1, 0.2), p + basis * Vector3(0, -0.05, 0.2)]), cols[k])
	_spin.add_child(mb.build_instance("Model", false))
	add_child(_spin)


# --- The dance studio: in from the east, under the mirror ball, out west across the alley ------

func _disco(b: MeshBuilder) -> void:
	_shell(b, [
		[_glass(-5.0, 2.6, 1.0, 4.6), _glass(5.0, 2.6, 1.0, 4.6)],
		[],
		[_open(-2.0, 3.6, 0.35, 3.5), _glass(3.6, 2.4, 1.0, 4.2)],
		[_open(2.0, 3.6, 0.35, 3.6), _glass(-3.8, 2.4, 1.0, 4.2)],
	], Color("#6a5a98"), "wood", Color("#b98a5e"), true)
	var solid := _m("solid")
	var metal := _m("metal")
	var e := HALF - WT
	var tiles := [Color("#ff6f9f"), Color("#ffc857"), Color("#5cc8ff"), Color("#9b7bff"), Color("#6fe0a8")]
	# A lit-up dance floor of coloured squares.
	b.box_mm(metal, _at(-4.95, 0.0, -3.15), _at(4.95, 0.05, 3.15), Color("#33303a"), 63 - 8)
	for ix in 8:
		for iz in 5:
			var c: Color = tiles[(ix * 3 + iz * 2) % 5]
			c = c.darkened(0.55 if (ix + iz) % 3 == 0 else 0.25)
			b.box_mm(_m("glow"), _at(-4.8 + ix * 1.2 + 0.04, 0.03, -3.0 + iz * 1.2 + 0.04), _at(-4.8 + (ix + 1) * 1.2 - 0.04, 0.07, -3.0 + (iz + 1) * 1.2 - 0.04), c, 4)
	# Mirrors and a ballet barre along the south wall, with neon stripes over them.
	for k in 6:
		var x0 := -6.6 + k * 2.2
		b.box_mm(_m("glass"), _at(x0 + 0.04, 0.35, e - 0.04), _at(x0 + 2.16, 2.9, e), Color("#b9cfe6"))
		b.box_mm(solid, _at(x0 - 0.02, 0.3, e - 0.06), _at(x0 + 0.04, 2.95, e), Color("#f6f1e6"))
	b.box_mm(_m("wood"), _at(-6.6, 1.05, e - 0.3), _at(6.6, 1.11, e - 0.24), Color("#d9b07a"))
	for k in 5:
		b.box_mm(metal, _at(-5.6 + k * 2.8, 1.06, e - 0.28), _at(-5.56 + k * 2.8, 1.1, e), Color("#d4a63a"))
	for k in 3:
		b.box_mm(_m("glow"), _at(-6.6, 3.25 + k * 0.16, e - 0.04), _at(6.6, 3.31 + k * 0.16, e - 0.01), tiles[k])
	# The DJ's corner between the north windows: decks and tall speakers.
	_furn(b, "wood", _at(-1.3, 0, -6.5), _at(1.3, 1.0, -5.7), Color("#4a3f6b"))
	b.box_mm(_m("glow"), _at(-1.32, 0.45, -5.69), _at(1.32, 0.52, -5.67), tiles[0])
	for s in [-1.0, 1.0]:
		b.cylinder(solid, Transform3D(Basis(), _at(s * 0.7, 1.0, -6.1)), 0.3, 0.3, 0.04, 18, Color("#2a2830"))
		b.cylinder(solid, Transform3D(Basis(), _at(s * 0.7, 1.04, -6.1)), 0.1, 0.1, 0.008, 12, tiles[0] if s < 0.0 else tiles[1])
		for k in 2:
			var sp := _at(s * 2.35, k * 1.1, -6.6)
			_furn(b, "solid", sp + Vector3(-0.45, 0, -0.45), sp + Vector3(0.45, 1.08, 0.45), Color("#2f2d38"))
			for cone in [[0.32, 0.22], [0.78, 0.13]]:
				b.cylinder(solid, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), sp + Vector3(0, cone[0], 0.45)), cone[1], cone[1] * 0.7, 0.03, 14, Color("#77748a"))
	b.box_mm(solid, _at(-0.2, 1.0, -6.3), _at(0.2, 1.08, -5.95), Color("#d5d9dc"))
	# Streamers swooping from the middle of the ceiling to the corners.
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		var end := _at(clampf(cos(a) * 9.0, -e + 0.1, e - 0.1), room_h - 0.7, clampf(sin(a) * 9.0, -e + 0.1, e - 0.1))
		var pts := PackedVector3Array()
		for i in 11:
			var t := i / 10.0
			pts.append(_at(0, room_h - 0.2, 0).lerp(end, t) - Vector3(0, 2.4 * t * (1.0 - t), 0))
		b.tube(_m("cloth"), pts, 0.035, 4, tiles[k % 5])
	# Beanbags for a breather, and balloons that got away.
	for p in [[-5.6, 5.7, 0], [-4.3, 6.2, 1], [5.9, 5.6, 2]]:
		b.sphere(solid, _at(p[0], 0.32, p[1]), Vector3(0.6, 0.36, 0.6), 6, 12, tiles[p[2]])
		b.sphere(solid, _at(p[0], 0.62, p[1] + 0.2), Vector3(0.45, 0.35, 0.3), 5, 10, (tiles[p[2]] as Color).darkened(0.08))
		add_cylinder("furniture", _at(p[0], 0, p[1]), 0.6, 0.9)
	for k in 7:
		var p := _at(_rng.randf_range(-6.4, 6.4), room_h - 0.4, _rng.randf_range(3.6, 6.6) * (1.0 if k % 2 == 0 else -1.0))
		b.sphere(solid, p, Vector3(0.24, 0.29, 0.24), 6, 10, tiles[k % 5])
		b.tube(_m("rope"), PackedVector3Array([p - Vector3(0, 0.29, 0), p + Vector3(0.05, -0.9, 0.03)]), 0.006, 3, Color("#f6f1e6"))
	_lights.append([_at(-3.5, 3.4, -2.5), Color("#ff7fb0"), 1.6, 9.0])
	_lights.append([_at(3.5, 3.4, 2.5), Color("#6fb8ff"), 1.6, 9.0])
	_ball = _at(0, 4.35, 0)
	b.cylinder(metal, Transform3D(Basis(), _ball + Vector3(0, 0.5, 0)), 0.02, 0.02, room_h - 4.85, 5, Color("#3b3f46"))
	add_sphere("lamp", _ball, 0.55)


## The turning mirror ball, and the spots of light it throws round the room.
func _mirror_ball() -> void:
	_spin = Node3D.new()
	_spin.name = "MirrorBall"
	_spin.position = _ball
	_spin_speed = 0.5
	var mb := MeshBuilder.new()
	var glass := _m("glass")
	var rows := 10
	for i in rows:
		var t0 := PI * i / rows + 0.02
		var t1 := PI * (i + 1) / rows - 0.02
		var n := maxi(5, int(sin((t0 + t1) * 0.5) * 20.0))
		for k in n:
			var a0 := TAU * (k + 0.06) / n
			var a1 := TAU * (k + 0.94) / n
			var q := []
			for c in [[t0, a0], [t1, a0], [t1, a1], [t0, a1]]:
				q.append(Vector3(sin(c[0]) * sin(c[1]), cos(c[0]), sin(c[0]) * cos(c[1])) * 0.55)
			var shade := 0.72 + 0.28 * fmod(absf(sin(i * 12.9 + k * 78.2) * 43.7), 1.0)
			mb.quad(glass, q[0], q[1], q[2], q[3], Color(shade, shade, shade))
	mb.sphere(_m("solid"), Vector3.ZERO, Vector3(0.53, 0.53, 0.53), 8, 14, Color("#5b5a68"))
	_spin.add_child(mb.build_instance("Model", false))
	add_child(_spin)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.material = Mats.additive(Color(1, 1, 1, 0.6), TexGen.get_tex("soft_dot"))
	mm.mesh = quad
	var cols := [Color("#ffd6e6"), Color("#fff1c9"), Color("#cfeaff"), Color("#e0d4ff")]
	var count := 44 if Settings.is_mobile else 90
	for k in count:
		# Evenly spread directions, skipping straight up.
		var y := 0.75 - 1.6 * (k + 0.5) / count
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var a := k * 2.39996
		_dot_dirs.append(Vector3(cos(a) * r, y, sin(a) * r))
	mm.instance_count = _dot_dirs.size()
	for k in _dot_dirs.size():
		mm.set_instance_color(k, cols[k % cols.size()])
	_dots = MultiMeshInstance3D.new()
	_dots.name = "BallLights"
	_dots.multimesh = mm
	_dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dots.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_dots.custom_aabb = AABB(_at(-HALF, 0, -HALF), Vector3(HALF * 2.0, room_h, HALF * 2.0))
	_dots.visibility_range_end = 60.0
	add_child(_dots)
	_place_dots()


## Each spot sits where its ray from the ball meets the room's walls, floor or ceiling.
func _place_dots() -> void:
	var lo := _at(-HALF + WT + 0.06, 0.09, -HALF + WT + 0.06)
	var hi := _at(HALF - WT - 0.06, room_h - 0.08, HALF - WT - 0.06)
	var turn := Basis(Vector3.UP, _dot_a)
	for k in _dot_dirs.size():
		var d := turn * _dot_dirs[k]
		var t := INF
		var n := Vector3.UP
		for ax in 3:
			if absf(d[ax]) < 0.001:
				continue
			var lim: float = hi[ax] if d[ax] > 0.0 else lo[ax]
			var tt := (lim - _ball[ax]) / d[ax]
			if tt < t:
				t = tt
				n = Vector3.ZERO
				n[ax] = -signf(d[ax])
		var up := Vector3.UP if absf(n.y) < 0.5 else Vector3.BACK
		var s := 0.3 + t * 0.035
		_dots.multimesh.set_instance_transform(k, Transform3D(Basis.looking_at(-n, up).scaled(Vector3(s, s, s)), _ball + d * t))


# --- The bakery kitchen: in from the alley, past the ovens, out over the park street ------------

func _bakery(b: MeshBuilder) -> void:
	_shell(b, [
		[_glass(-4.6, 2.6, 0.95, 2.45), _glass(0.0, 2.2, 0.95, 2.45), _glass(4.9, 2.6, 0.95, 2.45)],
		[],
		[_open(1.0, 3.4, 0.35, 2.6), _glass(-4.4, 2.4, 0.6, 2.4), _glass(5.4, 2.0, 0.6, 2.4)],
		[_open(-2.0, 3.4, 0.35, 2.6), _glass(3.6, 2.2, 0.6, 2.4)],
	], Color("#f8e6c4"), "solid", Color("#efe2c8"), false)
	var solid := _m("solid")
	var wood := _m("wood")
	var metal := _m("metal")
	var e := HALF - WT
	# A checkerboard floor.
	for ix in 14:
		for iz in 14:
			if (ix + iz) % 2 == 0:
				var p := _at(-e + ix * 1.028, 0.032, -e + iz * 1.028)
				b.box_mm(solid, p, p + Vector3(1.028, 0.004, 1.028), Color("#cf7f5a"), 4)
	# The long brick oven on the south wall, its mouths glowing, with a peel leaning on it.
	_furn(b, "brick", _at(-4.4, 0, e - 1.2), _at(2.6, 2.1, e), Color("#ffe3d0"))
	b.box_mm(_m("stone"), _at(-4.5, 2.1, e - 1.28), _at(2.7, 2.25, e), Color("#e6dccb"))
	var zf := e - 1.2
	for k in 3:
		var ox := -3.2 + k * 2.3
		var face_out := Basis(Vector3.RIGHT, -PI * 0.5)
		b.cylinder(_m("glow"), Transform3D(face_out, _at(ox, 1.0, zf + 0.01)), 0.62, 0.62, 0.03, 20, Color("#ff9a3c"))
		b.cylinder(_m("glow"), Transform3D(face_out, _at(ox, 0.9, zf + 0.0)), 0.36, 0.36, 0.04, 16, Color("#ffd27a"))
		b.box_mm(_m("stone"), _at(ox - 0.85, 0.4, zf - 0.22), _at(ox + 0.85, 0.6, zf), Color("#d9cdb8"))
		for i in 9:
			var a := PI * i / 8.0
			b.box(_m("brick"), Transform3D(Basis(Vector3.BACK, a), _at(ox + cos(a) * 0.72, 1.0 + sin(a) * 0.72, zf - 0.04)), Vector3(0.2, 0.26, 0.1), Color("#e9a98a") if i % 2 == 0 else Color("#d98f70"))
		for l in 2:
			_loaf(b, _at(ox - 0.25 + l * 0.5, 0.6, zf - 0.1), 0.8, 0.0)
	b.box(wood, Transform3D(Basis(Vector3.BACK, 0.12), _at(3.1, 1.2, e - 0.25)), Vector3(0.07, 2.2, 0.05), Color("#d9b07a"))
	b.box(wood, Transform3D(Basis(Vector3.BACK, 0.12), _at(2.95, 2.3, e - 0.25)), Vector3(0.5, 0.55, 0.04), Color("#d9b07a"))
	# The big work table with dough, flour and a rolling pin, copper pans hanging over it.
	_furn(b, "wood", _at(-3.2, 0.82, 3.1), _at(2.6, 0.94, 4.6), Color("#d9b07a"))
	for lx in [-3.05, 2.45]:
		for lz in [3.25, 4.45]:
			b.box_mm(wood, _at(lx - 0.07, 0, lz - 0.07), _at(lx + 0.07, 0.82, lz + 0.07), Color("#a87a4f"))
	b.cylinder(solid, Transform3D(Basis(), _at(-0.6, 0.94, 3.8)), 0.7, 0.7, 0.006, 20, Color("#fffdf6"))
	for k in 7:
		b.sphere(solid, _at(-1.2 + (k % 4) * 0.36, 1.02, 3.55 + (0.42 if k >= 4 else 0.0)), Vector3(0.15, 0.1, 0.15), 4, 9, Color("#f4e3c0"))
	b.cylinder(wood, Transform3D(Basis(Vector3.BACK, PI * 0.5), _at(1.2, 1.01, 3.6)), 0.06, 0.06, 0.6, 10, Color("#c9925a"))
	b.cylinder(_m("glass"), Transform3D(Basis(), _at(1.8, 0.94, 4.1)), 0.16, 0.3, 0.22, 14, Color("#8fb8d6"))
	for k in 3:
		_loaf(b, _at(-2.7, 0.95, 3.4 + k * 0.4), 1.1, 0.0)
	b.box_mm(metal, _at(-2.8, 2.5, 3.83), _at(2.2, 2.54, 3.87), Color("#3b3f46"))
	for x in [-2.7, 2.1]:
		b.box_mm(metal, _at(x - 0.015, 2.5, 3.835), _at(x + 0.015, 3.0, 3.865), Color("#3b3f46"))
	for k in 8:
		var p := _at(-2.6 + k * 0.65, 2.2, 3.85)
		var pr := 0.2 - (k % 3) * 0.035
		b.box_mm(metal, p + Vector3(-0.015, 0.0, -0.01), p + Vector3(0.015, 0.32, 0.01), Color("#b4743a"))
		b.cylinder(metal, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p + Vector3(0, -pr, -0.04)), pr, pr, 0.07, 16, Color("#d98c4a"))
	# Racks of fresh loaves along the north wall between the windows, and cakes on the counters.
	for x in [-2.2, 2.4]:
		for sh in 4:
			b.box_mm(wood, _at(x - 0.85, 0.35 + sh * 0.55, -e), _at(x + 0.85, 0.4 + sh * 0.55, -e + 0.55), Color("#b98a5e"))
			for l in 4:
				_loaf(b, _at(x - 0.62 + l * 0.42, 0.4 + sh * 0.55, -e + 0.28), 0.85, PI * 0.5 if sh % 2 == 0 else 0.0)
		for s in [-1.0, 1.0]:
			b.box_mm(wood, _at(x + s * 0.85 - 0.04, 0, -e), _at(x + s * 0.85 + 0.04, 2.4, -e + 0.55), Color("#8a6a52"))
		add_box("furniture", _at(x, 1.2, -e + 0.28), Vector3(1.8, 2.4, 0.56))
	_furn(b, "wood", _at(-6.6, 0, -6.1), _at(-5.4, 0.9, -5.0), Color("#8fc2b0"))
	_furn(b, "wood", _at(4.0, 0, -6.4), _at(6.8, 0.9, -5.6), Color("#8fc2b0"))
	var icing := [Color("#ffb3cf"), Color("#fff4d6"), Color("#b98a5e"), Color("#c9b3f0")]
	for k in 4:
		_cake(b, _at(4.4 + k * 0.68, 0.9, -6.0), 0.26, icing[k], 1 + k % 2)
	_cake(b, _at(-6.0, 0.9, -5.55), 0.42, Color("#ffb3cf"), 3)
	# Flour sacks in the corner and a trolley of trays.
	for p in [Vector3(5.6, 0, 6.4), Vector3(6.4, 0, 6.3), Vector3(6.0, 0, 5.7), Vector3(6.0, 0.62, 6.2)]:
		var q := _at(p.x, p.y, p.z)
		b.sphere(_m("cloth"), q + Vector3(0, 0.35, 0), Vector3(0.36, 0.4, 0.3), 5, 9, Color("#f0e4cc"))
		b.box(solid, Transform3D(Basis(), q + Vector3(0, 0.36, -0.29)), Vector3(0.3, 0.18, 0.02), Color("#c8423b"))
	add_box("furniture", _at(6.0, 0.6, 6.1), Vector3(1.6, 1.2, 1.4))
	for sh in 6:
		b.box_mm(metal, _at(-6.6, 0.25 + sh * 0.3, 4.3), _at(-5.7, 0.28 + sh * 0.3, 5.6), Color("#c9ced2"))
		for l in 3:
			b.sphere(solid, _at(-6.15, 0.33 + sh * 0.3, 4.55 + l * 0.4), Vector3(0.2, 0.07, 0.12), 3, 8, Color("#e0a050"))
	for c in [Vector2(-6.6, 4.3), Vector2(-5.7, 4.3), Vector2(-6.6, 5.6), Vector2(-5.7, 5.6)]:
		b.cylinder(metal, Transform3D(Basis(), _at(c.x, 0.05, c.y)), 0.02, 0.02, 2.0, 5, Color("#9aa3a8"))
	add_box("furniture", _at(-6.15, 1.0, 4.95), Vector3(1.0, 2.0, 1.4))
	# Enamel lamps in two rows: the way through runs between them.
	for x in [-4.2, 0.0, 4.2]:
		var mid := lerpf(1.0, -2.0, (x + HALF) / (HALF * 2.0))
		for s in [-1.0, 1.0]:
			_pendant(b, _at(x, 2.45, mid + s * 1.8), floor_y + room_h, Color("#c8423b"))
	_lights.append([_at(0, 2.2, 2.0), Color("#ffcf94"), 1.3, 8.0])
	_lights.append([_at(-1.0, 1.0, 5.0), Color("#ff9a4a"), 1.5, 4.5])


## A loaf of bread, 0.34 m long (times `s`), along X or (yaw = a quarter turn) along Z.
func _loaf(b: MeshBuilder, at: Vector3, s: float, yaw: float) -> void:
	var along_z := absf(sin(yaw)) > 0.7
	var r := Vector3(0.18, 0.1, 0.1) * s
	if along_z:
		r = Vector3(r.z, r.y, r.x)
	b.sphere(_m("solid"), at + Vector3(0, r.y * 0.75, 0), r, 4, 9, Color("#d08a42"))
	b.sphere(_m("solid"), at + Vector3(0, r.y * 1.1, 0), r * Vector3(0.82, 0.8, 0.82), 3, 8, Color("#e3a75a"))


func _cake(b: MeshBuilder, at: Vector3, r: float, col: Color, tiers: int) -> void:
	var solid := _m("solid")
	b.cylinder(solid, Transform3D(Basis(), at), r * 0.5, r * 0.3, 0.1, 12, Color("#fbf8f0"))
	b.cylinder(solid, Transform3D(Basis(), at + Vector3(0, 0.1, 0)), r * 1.15, r * 1.15, 0.02, 18, Color("#fbf8f0"))
	var y := 0.12
	for k in tiers:
		var rr := r * (1.0 - k * 0.27)
		b.cylinder(solid, Transform3D(Basis(), at + Vector3(0, y, 0)), rr, rr, r * 0.62, 18, col if k % 2 == 0 else Color("#fff8ea"))
		for i in 8:
			var a := TAU * i / 8.0
			b.sphere(solid, at + Vector3(cos(a) * rr * 0.86, y + r * 0.64, sin(a) * rr * 0.86), Vector3.ONE * r * 0.12, 3, 6, Color("#e8546a") if i % 2 == 0 else Color("#fffdf6"))
		y += r * 0.62


func _menu_board() -> void:
	var z := HALF - WT
	var mb := MeshBuilder.new()
	mb.box_mm(_m("wood"), _at(3.5, 1.35, z - 0.05), _at(6.3, 2.6, z), Color("#7a5a40"))
	mb.box_mm(_m("solid"), _at(3.6, 1.45, z - 0.06), _at(6.2, 2.5, z - 0.01), Color("#2f3a36"))
	add_child(mb.build_instance("Board", false))
	_label("Fresh today\ncroissants & rye", _at(4.9, 1.98, z - 0.07), PI, 56, Color("#fbf6ea"))


# --- The plant shop: in off the street, round the old tree, out to the rooftop party ------------

func _plants(b: MeshBuilder) -> void:
	_shell(b, [
		[_open(3.7, 4.2, 0.35, 3.6), _glass(-0.6, 3.0, 0.5, 5.2), _glass(-4.6, 3.4, 0.5, 5.2)],
		[_glass(-4.4, 3.4, 0.5, 5.2), _glass(0.2, 3.4, 0.5, 5.2), _glass(4.8, 3.4, 0.5, 5.2)],
		[_open(3.8, 3.6, 0.35, 3.8), _glass(-0.4, 3.0, 0.5, 5.2), _glass(-4.6, 3.2, 0.5, 5.2)],
		[],
	], Color("#e6efdc"), "paving", Color("#e9dcc6"), false)
	var solid := _m("solid")
	var wood := _m("wood")
	var fol := _m("foliage")
	var e := HALF - WT
	_beams(b, 5, Color("#8a6a52"))
	# The old olive tree in its big pot: the way through bends round it.
	var t := _at(-4.2, 0, -4.2)
	b.cylinder(_m("solid"), Transform3D(Basis(), t), 0.85, 1.1, 0.9, 18, Color("#d98a64"))
	b.cylinder(solid, Transform3D(Basis(), t + Vector3(0, 0.82, 0)), 1.18, 1.18, 0.14, 18, Color("#c46a4a"))
	b.tube(wood, PackedVector3Array([t + Vector3(0, 0.9, 0), t + Vector3(0.12, 1.8, 0.05), t + Vector3(-0.05, 2.6, 0.1), t + Vector3(0.2, 3.4, 0)]), 0.2, 8, Color("#8a6f58"))
	for k in 5:
		var a := TAU * k / 5.0
		var tip := t + Vector3(cos(a) * 1.1, 3.6 + (k % 2) * 0.4, sin(a) * 1.1)
		b.tube(wood, PackedVector3Array([t + Vector3(0, 2.5, 0.08), t + Vector3(cos(a) * 0.5, 3.1, sin(a) * 0.5), tip]), 0.08, 6, Color("#8a6f58"))
		b.sphere(fol, tip + Vector3(0, 0.25, 0), Vector3(0.95, 0.7, 0.95), 5, 10, GREENS[k])
	b.sphere(fol, t + Vector3(0.1, 4.5, 0), Vector3(1.15, 0.8, 1.15), 5, 11, GREENS[1])
	add_cylinder("furniture", t, 1.15, 1.05)
	add_cylinder("tree", t, 0.3, 3.4)
	add_sphere("tree", t + Vector3(0, 4.1, 0), 1.5)
	# Stepped stands full of pots down the east wall.
	for st in 3:
		var top := 1.35 - st * 0.45
		_furn(b, "wood", _at(e - 0.55 * (st + 1), 0, -1.6), _at(e - 0.55 * st, top, 6.4), Color("#b98a5e"))
		for k in 9:
			_pot(b, _at(e - 0.55 * st - 0.28, top, -1.2 + k * 0.9 + _rng.randf_range(-0.1, 0.1)), _rng.randf_range(0.75, 1.15), st + k)
	# Shelves above them, trailing ivy.
	for sh in 2:
		b.box_mm(wood, _at(e - 0.4, 2.5 + sh * 1.1, -2.0), _at(e, 2.56 + sh * 1.1, 6.6), Color("#a87a4f"))
		for k in 8:
			var p := _at(e - 0.22, 2.56 + sh * 1.1, -1.5 + k * 1.1)
			_pot(b, p, 0.7, k + sh)
			for v in 4:
				b.sphere(fol, p + Vector3(-0.2, -0.1 - v * 0.2, 0.06 * sin(v * 2.0 + k)), Vector3(0.1, 0.13, 0.1), 3, 6, GREENS[(k + v) % 5])
	# A long potting bench under the south windows: seedlings and a watering can.
	_furn(b, "wood", _at(-5.6, 0.78, 6.3), _at(3.4, 0.88, 7.1), Color("#c9a27e"))
	for lx in [-5.5, -2.5, 0.5, 3.3]:
		b.box_mm(wood, _at(lx - 0.05, 0, 6.35), _at(lx + 0.05, 0.78, 7.05), Color("#8a6a52"))
	for k in 11:
		_pot(b, _at(-5.2 + k * 0.72, 0.88, 6.7 + _rng.randf_range(-0.12, 0.12)), _rng.randf_range(0.55, 0.9), k)
	b.cylinder(_m("metal"), Transform3D(Basis(), _at(3.0, 0.88, 6.6)), 0.15, 0.13, 0.28, 12, Color("#5f9ab8"))
	b.tube(_m("metal"), PackedVector3Array([_at(2.9, 0.95, 6.6), _at(2.6, 1.2, 6.6)]), 0.025, 5, Color("#5f9ab8"))
	# Baskets hanging from the beams, high enough to fly under.
	for p in [Vector3(-5.6, 4.45, 2.0), Vector3(-2.4, 4.3, 5.2), Vector3(1.2, 4.3, 3.6), Vector3(4.6, 4.3, 1.0), Vector3(1.4, 4.2, -2.2), Vector3(5.6, 4.1, -3.6), Vector3(0.9, 4.2, -5.8)]:
		_basket(b, _at(p.x, p.y, p.z))
	# Big leafy things filling the corners.
	_fern(b, _at(6.6, 0, -5.6), 0.95)
	_fern(b, _at(-6.4, 0, 0.5), 1.2)
	_fern(b, _at(-1.4, 0, -6.4), 1.3)
	# An island of palms and flowers in the middle of the floor, low enough to skim over.
	for p in [Vector3(-0.4, 0, 2.6), Vector3(0.9, 0, 1.6), Vector3(-1.6, 0, 1.5), Vector3(0.0, 0, 0.6)]:
		b.box_mm(wood, _at(p.x - 0.55, 0, p.z - 0.45), _at(p.x + 0.55, 0.35, p.z + 0.45), Color("#8a6a52"))
		for k in 3:
			_pot(b, _at(p.x - 0.33 + k * 0.33, 0.35, p.z + (0.12 if k == 1 else -0.12)), 0.95, int(p.x * 7.0 + 20.0) + k)
	add_box("furniture", _at(-0.4, 0.4, 1.6), Vector3(3.5, 0.8, 2.9))
	# The counter, with a till and buckets of cut flowers beside it.
	_furn(b, "wood", _at(-6.3, 0, -1.6), _at(-5.1, 1.0, -0.8), Color("#7fae9a"))
	b.box_mm(solid, _at(-5.95, 1.0, -1.4), _at(-5.45, 1.28, -1.0), Color("#c8423b"))
	var petals := [Color("#ff8fb3"), Color("#ffd15c"), Color("#fbf8f0"), Color("#c98ff0"), Color("#ff7a5c")]
	for k in 5:
		var p := _at(-2.2 + k * 0.5, 0, -4.6 + (k % 2) * 0.4)
		b.cylinder(_m("metal"), Transform3D(Basis(), p), 0.16, 0.2, 0.42, 10, Color("#c9ced2"))
		for f in 7:
			var a := TAU * f / 7.0
			var head := p + Vector3(cos(a) * 0.17, 0.72 + (f % 3) * 0.08, sin(a) * 0.17)
			b.tube(solid, PackedVector3Array([p + Vector3(0, 0.35, 0), head]), 0.01, 3, GREENS[0])
			b.sphere(solid, head, Vector3(0.075, 0.06, 0.075), 3, 7, petals[k])
	_lights.append([_at(0.5, 4.4, 1.5), Color("#fff0cc"), 1.2, 10.0])


func _pot(b: MeshBuilder, at: Vector3, s: float, k: int) -> void:
	var cols := [Color("#d98a64"), Color("#f0e4cc"), Color("#8fb8c9"), Color("#e0a43a"), Color("#c46a4a")]
	b.cylinder(_m("solid"), Transform3D(Basis(), at), 0.11 * s, 0.16 * s, 0.24 * s, 10, cols[k % 5])
	var g: Color = GREENS[(k * 3) % 5]
	var fol := _m("foliage")
	match k % 4:
		0:
			b.sphere(fol, at + Vector3(0, 0.42 * s, 0), Vector3(0.22, 0.24, 0.22) * s, 4, 8, g)
		1:
			# Spiky snake plant.
			for i in 6:
				var a := TAU * i / 6.0
				b.cylinder(fol, Transform3D(Basis(Vector3(sin(a), 0, cos(a)), 0.22), at + Vector3(0, 0.2 * s, 0)), 0.045 * s, 0.0, 0.6 * s, 4, g)
		2:
			b.sphere(fol, at + Vector3(0, 0.34 * s, 0), Vector3(0.2, 0.15, 0.2) * s, 3, 8, g)
			for i in 6:
				var a := TAU * i / 6.0
				b.sphere(_m("solid"), at + Vector3(cos(a) * 0.14, 0.44 + 0.03 * (i % 2), sin(a) * 0.14) * s, Vector3.ONE * 0.05 * s, 3, 6, [Color("#ff8fb3"), Color("#ffd15c"), Color("#c98ff0")][k % 3])
		_:
			# A cactus with a flower on top.
			b.sphere(fol, at + Vector3(0, 0.42 * s, 0), Vector3(0.12, 0.26, 0.12) * s, 5, 8, Color("#5f9a5a"))
			b.sphere(_m("solid"), at + Vector3(0, 0.69 * s, 0), Vector3(0.06, 0.04, 0.06) * s, 3, 6, Color("#ff7a9c"))


func _basket(b: MeshBuilder, at: Vector3) -> void:
	for k in 3:
		var q := Vector3(cos(TAU * k / 3.0), 0, sin(TAU * k / 3.0)) * 0.28
		b.tube(_m("rope"), PackedVector3Array([at + q, Vector3(at.x, floor_y + room_h - 0.2, at.z)]), 0.008, 3, Color("#8a6a52"))
	b.cylinder(_m("wood"), Transform3D(Basis(), at - Vector3(0, 0.25, 0)), 0.14, 0.3, 0.25, 12, Color("#a87a4f"))
	b.sphere(_m("foliage"), at + Vector3(0, 0.12, 0), Vector3(0.42, 0.26, 0.42), 4, 9, GREENS[1])
	for k in 7:
		var a := TAU * k / 7.0
		for v in 3 + k % 2:
			b.sphere(_m("foliage"), at + Vector3(cos(a) * (0.36 + v * 0.02), -0.02 - v * 0.17, sin(a) * (0.36 + v * 0.02)), Vector3(0.1, 0.11, 0.1), 3, 6, GREENS[(k + v) % 5])
	add_sphere("furniture", at, 0.4)


func _fern(b: MeshBuilder, at: Vector3, s: float) -> void:
	b.cylinder(_m("solid"), Transform3D(Basis(), at), 0.26 * s, 0.34 * s, 0.45 * s, 14, Color("#f0e4cc"))
	for k in 11:
		var a := TAU * k / 11.0 + 0.2
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.13 * s
		var lift := 1.5 + (k % 3) * 0.3
		var p0 := at + Vector3(0, 0.42 * s, 0)
		var p1 := at + (d * 0.4 + Vector3(0, lift * 0.75, 0)) * s
		var p2 := at + (d * 0.95 + Vector3(0, lift * 0.62, 0)) * s
		var g: Color = GREENS[k % 5]
		for flip in 2:
			var q1 := PackedVector3Array([p0, p1 - side, p1 + side])
			var q2 := PackedVector3Array([p1 - side, p2, p1 + side])
			if flip == 1:
				q1.reverse()
				q2.reverse()
			b.poly(_m("foliage"), q1, g)
			b.poly(_m("foliage"), q2, g.lightened(0.08))
	add_cylinder("furniture", at, 0.5 * s, 1.5 * s)
