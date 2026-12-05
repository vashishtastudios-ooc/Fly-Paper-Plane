extends Prop
## A house on Rowan Row with its windows and doors thrown open so the paper plane can fly
## straight through the furnished rooms. Origin = ground at the center of the footprint.
## The flight enters through the north wall (local +Z) and leaves through the south wall (-Z).
## `layout` picks the floor plan:
## - "attic": the launch bedroom under the roof, with an open gable window (and with
##   `north_window`, an open window in the north gable too, so the flight passes through)
## - "bedroom": upstairs bedroom and study joined by a doorway (and a little hatch)
## - "stairwell": upstairs landing over a double-height stairwell, french doors below
## - "cottage": one storey, kitchen and sitting room joined by an archway (the landing rug)
## - "greenhouse": a glass greenhouse with open doors at both ends
## Willow Close (flight 7):
## - "library": double-height library, in high on one side and out low on the other
## - "garage": one storey, in through the roller door, over a little car, out the back window
## - "stair_up": in under the landing, up the stairwell on warm air, out an upstairs window
## - "den": one storey, in through the garden doors to the dog's bed (the landing spot)
## Juniper Row (flight 9):
## - "playroom": upstairs playroom with toys hanging from the ceiling to weave between
## - "music_room": one storey, past the piano and drums, between the harp and the double bass

const T := 0.25
const GF := 0.4
const GC := 3.4
const UF := 3.6
const UC := 6.6
const AF := 6.8
const COTTAGE_CEIL := 3.6
const COTTAGE_EAVE := 3.8
const GH_WALL := 2.3
const GARAGE_EAVE := 3.4
const GARAGE_CEIL := 3.2
## Center of the dog's bed in the den (local), the landing spot of flight 7.
const DOG_BED := Vector3(0.4, 0.0, -2.2)
## The playroom's hanging toys (local): balloon, dragon and rocket, alternating sides.
const PLAY_TOYS := [Vector3(1.2, 5.05, 2.0), Vector3(-1.2, 5.0, -0.4), Vector3(1.15, 5.0, -2.7)]

@export var layout := "bedroom"
@export var width := 11.0
@export var depth := 10.0
@export var wall_color := Color("#a9c9db")
@export var roof_color := Color("#b8644a")
@export var shutter_color := Color("#3f6f8f")
@export var door_color := Color("#c8423b")
@export var seed_value := 1
## Attic only: an open window in the north gable as well (flight 6 flies in from the treehouse).
@export var north_window := false

var hw := 5.5
var hd := 5.0
var _rng := RandomNumberGenerator.new()
var _built := false
## Interior lights: [position, color, energy, range].
var _lights: Array = []
## The outer windows, for the sunbeams (see WindowBeams): {center, size, normal, floor, reach}
## in local space.
var sun_openings: Array = []
## Playroom: the toy train's track radii (x, z), and its cars running round it.
var _train_r := Vector2.ZERO
var _train_cars: Array[Node3D] = []
var _train_a := 2.9
const TRAIN_SPEED := 0.45
const TRAIN_GAP := 0.36


func _build(b: MeshBuilder) -> void:
	_layout(b)


func _build_colliders() -> void:
	# A swapped-in "Model" skips _build; run the layout anyway for its colliders.
	if not _built:
		_layout(MeshBuilder.new())


func _after_build() -> void:
	if _train_r != Vector2.ZERO:
		_build_train()
	set_process(not _train_cars.is_empty())
	for l in _lights:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = l[3]
		o.shadow_enabled = false
		add_child(o)


func _layout(b: MeshBuilder) -> void:
	_built = true
	hw = width * 0.5
	hd = depth * 0.5
	_rng.seed = seed_value
	match layout:
		"attic": _attic(b)
		"stairwell": _stairwell(b)
		"cottage": _cottage(b)
		"greenhouse": _greenhouse(b)
		"library": _library(b)
		"garage": _garage(b)
		"stair_up": _stair_up(b)
		"den": _den(b)
		"playroom": _playroom(b)
		"music_room": _music_room(b)
		_: _bedroom(b)


# --- Floor plans ------------------------------------------------------------------------------

## Launch bedroom in the roof of a two-storey house. The kid stands near the north gable and
## throws out through the open window in the south gable.
func _attic(b: MeshBuilder) -> void:
	var rise := 4.4
	var in_col := Color("#f6ead2")
	var solid := _m("solid")
	var wood := _m("wood")
	_body_shell(b, AF)
	_trims(b, AF)
	for y in [2.0, 5.1]:
		for x in [-2.8, 2.8]:
			_win(Vector3.BACK, x, y)
			_win(Vector3.FORWARD, x, y)
		for s in [-1.0, 1.0]:
			_win(Vector3(s, 0, 0), -1.6, y)
			_win(Vector3(s, 0, 0), 1.6, y)
	_front_door(b, Vector3.BACK, 0.0)
	b.box_mm(wood, Vector3(-hw + 0.1, AF - 0.04, -hd + 0.1), Vector3(hw - 0.1, AF, hd - 0.1), Color("#c9a27e"), 4)
	_attic_roof(b, rise)
	var apex := AF + rise
	# South gable around the open window.
	_gable_window(b, -hd, -1.0, rise, in_col)
	if north_window:
		_gable_window(b, hd, 1.0, rise, in_col)
	else:
		_gable_piece(b, [Vector2(-hw, AF), Vector2(hw, AF), Vector2(0, apex)], hd, 1.0, in_col)
		# A round window in the north gable, above the kid.
		b.cylinder(_m("window_lit"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, AF + rise * 0.55, hd + 0.01)), 0.38, 0.38, 0.05, 12, Color("#3d5a78"))
		b.cylinder(solid, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, AF + rise * 0.55, hd)), 0.46, 0.46, 0.04, 12, Mats.TRIM)

	# Furniture (kept low under the sloping roof).
	_rug(b, Vector2(-1.5, -2.8), Vector2(1.5, 2.6), AF, Color("#d9675a"), Color("#f2c14e"))
	_bed(b, Vector3(-4.4, AF, -0.8), Vector3(-2.5, AF, 1.7), Color("#6fb4e8"), 0.3)
	_furn(b, "solid", Vector3(2.8, AF, 1.4), Vector3(3.9, AF + 0.5, 2.2), Color("#c8423b"))
	b.box_mm(solid, Vector3(2.75, AF + 0.5, 1.35), Vector3(3.95, AF + 0.58, 2.25), Color("#e0a13a"))
	_bookshelf(b, Vector3(3.2, AF, -2.8), Vector3(3.9, AF + 0.95, -1.0), Vector3.LEFT)
	_furn(b, "wood", Vector3(-3.9, AF, -3.7), Vector3(-2.7, AF + 0.72, -2.7), Color("#b07a4f"))
	_desk_lamp(b, Vector3(-3.1, AF + 0.72, -3.4))
	b.box_mm(solid, Vector3(-3.7, AF + 0.72, -3.5), Vector3(-3.35, AF + 0.75, -3.0), Color("#fbf8f0"))
	# Paper planes on the floor and model planes hanging from the ridge.
	for p in [Vector3(1.9, AF + 0.01, 0.4), Vector3(-1.9, AF + 0.01, -1.6), Vector3(0.9, AF + 0.01, -3.3)]:
		_paper_plane(b, p, _rng.randf() * TAU, 0.0)
	for hp in [Vector3(-1.2, 9.9, -1.0), Vector3(1.4, 10.1, 0.9), Vector3(1.8, 9.7, -2.6)]:
		var top := AF + rise * (1.0 - absf(hp.x) / hw)
		b.tube(_m("rope"), PackedVector3Array([hp, Vector3(hp.x, top, hp.z)]), 0.006, 3, Color("#e8e2d2"))
		_paper_plane(b, hp, _rng.randf() * TAU, 0.25)
	# Fairy lights along both slopes.
	for s in [-1.0, 1.0]:
		var x: float = s * 3.3
		var y := AF + rise * (1.0 - 3.3 / hw) - 0.12
		var pts := PackedVector3Array()
		var z := -hd + 0.5
		var k := 0
		while z <= hd - 0.5:
			var p := Vector3(x, y - 0.1 * absf(sin(z * 1.6)), z)
			pts.append(p)
			b.sphere(_m("glow"), p + Vector3(0, -0.04, 0), Vector3(0.035, 0.045, 0.035), 3, 5, [Color("#ffd27a"), Color("#ff9ec4"), Color("#9fe3ff")][k % 3])
			z += 0.45
			k += 1
		b.tube(_m("rope"), pts, 0.006, 3, Color("#4a4640"))
	# Posters on the inside of the north gable.
	_picture(b, Vector3(-1.9, 7.8, hd - T - 0.01), Vector3.FORWARD, Vector2(0.8, 0.6), Color("#a9c9db"))
	_picture(b, Vector3(1.9, 7.8, hd - T - 0.01), Vector3.FORWARD, Vector2(0.6, 0.8), Color("#f2d58f"))
	_lights.append([Vector3(0, 9.6, 0.5), Color("#ffe2b8"), 1.0, 7.5])


## An attic gable (at z_out, facing +1 north / -1 south) around an open window 2.6 m wide.
func _gable_window(b: MeshBuilder, z_out: float, facing: float, rise: float, in_col: Color) -> void:
	var apex := AF + rise
	var hx0 := -1.3
	var hx1 := 1.3
	var hy0 := 7.0
	var hy1 := 9.2
	var r0 := _gable_x(hy0, rise)
	var r1 := _gable_x(hy1, rise)
	_gable_piece(b, [Vector2(-hw, AF), Vector2(hw, AF), Vector2(r0, hy0), Vector2(-r0, hy0)], z_out, facing, in_col)
	_gable_piece(b, [Vector2(-r0, hy0), Vector2(hx0, hy0), Vector2(hx0, hy1), Vector2(-r1, hy1)], z_out, facing, in_col)
	_gable_piece(b, [Vector2(hx1, hy0), Vector2(r0, hy0), Vector2(r1, hy1), Vector2(hx1, hy1)], z_out, facing, in_col)
	_gable_piece(b, [Vector2(-r1, hy1), Vector2(r1, hy1), Vector2(0, apex)], z_out, facing, in_col)
	_opening(b, _hole(hx0, hx1, hy0, hy1), z_out, facing, T, true)
	_sun_opening(_hole(hx0, hx1, hy0, hy1), z_out, facing, AF)


## Upstairs bedroom (north) and study (south) joined by a doorway, with a small hatch to the left
## of the door (the bonus ring). The ground floor is closed.
func _bedroom(b: MeshBuilder) -> void:
	var bed_col := Color("#d5e6f0")
	var study_col := Color("#f3e3bf")
	var solid := _m("solid")
	_body_shell(b, UF)
	_trims(b, AF)
	for x in [-2.8, 2.8]:
		_win(Vector3.BACK, x, 2.0)
		_win(Vector3.FORWARD, x, 2.0)
	_win(Vector3.FORWARD, 0.0, 2.0)
	_front_door(b, Vector3.BACK, 0.0)
	for s in [-1.0, 1.0]:
		for z in [-2.6, 2.6]:
			_win(Vector3(s, 0, 0), z, 2.0)
			_win(Vector3(s, 0, 0), z, 5.1)
	_floor(b, UF, -hd + T, hd - T, Color("#c9a27e"))
	var north := [_hole(-1.2, 1.2, 4.1, 6.3), _hole(2.6, 4.4, 4.4, 6.1, "glass"), _hole(-3.9, -1.7, 4.3, 6.1)]
	_cross_wall(b, hd, 1.0, -hw, hw, UF, AF, north, wall_color, bed_col)
	var south := [_hole(-0.7, 1.7, 4.1, 6.3), _hole(-3.9, -1.7, 4.3, 6.1), _hole(3.0, 4.6, 4.4, 6.1, "glass")]
	_cross_wall(b, -hd, -1.0, -hw, hw, UF, AF, south, wall_color, study_col)
	_side_walls(b, UF, AF)
	_side_plaster(b, UF, UC, 0.1, hd - T, bed_col)
	_side_plaster(b, UF, UC, -hd + T, -0.1, study_col)
	var inner := [_hole(-0.9, 0.9, UF, 5.9, "door"), _hole(-3.3, -2.0, 4.5, 5.7, "hatch")]
	_cross_wall(b, 0.1, 1.0, -hw + T, hw - T, UF, UC, inner, bed_col, study_col, false, 0.2)
	_ceiling(b, UC, AF, -hd + T, hd - T)
	_roof(b, AF, 4.0)

	# Bedroom: bunk bed, desk, toy box, radiator under the open window, lamp and a mobile.
	_rug(b, Vector2(-1.8, 1.0), Vector2(1.8, 3.9), UF, Color("#6fb4e8"), Color("#fbf8f0"))
	_bunk_bed(b, Vector3(-5.25, UF, 1.2), Vector3(-4.15, UF, 3.6))
	_furn(b, "wood", Vector3(4.2, UF, 1.2), Vector3(5.25, UF + 0.75, 3.0), Color("#d6b48c"))
	_chair(b, Vector3(3.75, UF, 2.1), Color("#e8873a"))
	_desk_lamp(b, Vector3(4.8, UF + 0.75, 2.6))
	_furn(b, "solid", Vector3(3.5, UF, 3.8), Vector3(4.5, UF + 0.5, 4.6), Color("#3f7d4f"))
	_radiator(b, 0.0, hd - T - 0.08, UF, 1.0)
	_pendant(b, Vector3(2.4, 5.9, 2.4), UC, Color("#f2c14e"))
	for k in 5:
		var a := TAU * k / 5.0
		var mp := Vector3(-1.9 + cos(a) * 0.35, 6.05 - 0.12 * (k % 2), 3.0 + sin(a) * 0.35)
		b.tube(_m("rope"), PackedVector3Array([mp, Vector3(mp.x, UC, mp.z)]), 0.005, 3, Color("#e8e2d2"))
		b.sphere(solid, mp, Vector3(0.09, 0.09, 0.09), 3, 6, [Color("#e8546a"), Color("#f2c14e"), Color("#6fb4e8"), Color("#7fd08c"), Color("#c38be8")][k])
	_picture(b, Vector3(-hw + T + 0.01, 5.2, 4.2), Vector3.RIGHT, Vector2(0.7, 0.9), Color("#f2d58f"))
	_picture(b, Vector3(hw - T - 0.01, 5.3, 3.9), Vector3.LEFT, Vector2(0.9, 0.6), Color("#e9b7a1"))
	# Study: bookshelf, armchair, desk with a globe, lamp and a plant.
	_rug(b, Vector2(-1.6, -4.0), Vector2(1.6, -1.0), UF, Color("#7c4f9e"), Color("#f2c14e"))
	_bookshelf(b, Vector3(-5.25, UF, -4.6), Vector3(-4.85, UF + 2.5, -0.5), Vector3.RIGHT)
	_armchair(b, Vector3(-3.6, UF, -3.7), Vector3.BACK, Color("#3f7d4f"))
	_furn(b, "wood", Vector3(4.0, UF, -4.2), Vector3(5.25, UF + 0.76, -2.2), Color("#a87a4f"))
	_chair(b, Vector3(3.55, UF, -3.2), Color("#2f6f8f"))
	_globe(b, Vector3(4.7, UF + 0.76, -3.8))
	_pendant(b, Vector3(-1.9, 5.9, -2.6), UC, Color("#e8546a"))
	_plant(b, Vector3(2.3, UF, -4.3), 1.0)
	_picture(b, Vector3(hw - T - 0.01, 5.3, -1.2), Vector3.LEFT, Vector2(1.0, 0.7), Color("#b9d6a8"))
	_lights.append([Vector3(0, 6.1, 2.5), Color("#ffe2b8"), 0.8, 6.0])
	_lights.append([Vector3(0, 6.1, -2.5), Color("#ffe2b8"), 0.8, 6.0])


## Upstairs landing (north part) that ends at a banister above a double-height stairwell.
## The flight dives down the stairwell and leaves through the french doors below.
func _stairwell(b: MeshBuilder) -> void:
	var hall_col := Color("#f5ecdc")
	var living_col := Color("#e3eedb")
	var solid := _m("solid")
	var wood := _m("wood")
	var slab_z := 0.5
	_plinth(b)
	_trims(b, AF)
	_front_door(b, Vector3.BACK, 0.0)
	_floor(b, GF, -hd + T, hd - T, Color("#b98f68"))
	for s in [-1.0, 1.0]:
		for z in [-4.5, 0.0, 4.5]:
			_win(Vector3(s, 0, 0), z, 2.0)
			_win(Vector3(s, 0, 0), z, 5.1)
	var north := [_hole(-1.2, 1.2, 4.1, 6.3), _hole(-3.9, -1.7, 4.3, 6.1), _hole(2.6, 4.4, 4.4, 6.1, "glass"),
		_hole(-4.2, -2.2, 1.2, 2.8, "glass"), _hole(2.2, 4.2, 1.2, 2.8, "glass")]
	_cross_wall(b, hd, 1.0, -hw, hw, 0.0, AF, north, wall_color, hall_col)
	var south := [_hole(-1.4, 1.4, GF, 2.8, "french"), _hole(-4.4, -2.6, 1.2, 2.8, "glass"), _hole(2.6, 4.4, 1.2, 2.8, "glass"),
		_hole(-4.4, -2.6, 4.4, 6.1, "glass"), _hole(2.6, 4.4, 4.4, 6.1, "glass")]
	_cross_wall(b, -hd, -1.0, -hw, hw, 0.0, AF, south, wall_color, living_col)
	_side_walls(b, 0.0, AF)
	_side_plaster(b, GF, UC, -hd + T, hd - T, living_col)
	# Landing slab over the north part, ceiling over everything.
	b.box_mm(_m("plaster"), Vector3(-hw + T, GC, slab_z), Vector3(hw - T, UF - 0.04, hd - T), Color("#fbf7ee"))
	b.box_mm(wood, Vector3(-hw + T, UF - 0.04, slab_z), Vector3(hw - T, UF, hd - T), Color("#c9a27e"))
	add_box("wall", Vector3(0, (GC + UF) * 0.5, (slab_z + hd) * 0.5), Vector3(width, UF - GC, hd - slab_z))
	_ceiling(b, UC, AF, -hd + T, hd - T)
	_roof(b, AF, 4.0)

	# Stairs along the east wall, rising north to the landing.
	var steps := 13
	var run := 0.53
	var rise := (UF - GF) / steps
	var z0 := slab_z - steps * run
	for k in steps:
		var za := z0 + k * run
		var top := GF + (k + 1) * rise
		b.box_mm(wood, Vector3(3.6, GF, za), Vector3(hw - T, top, za + run), Color("#a87a4f"))
		b.box_mm(solid, Vector3(3.6, top - 0.02, za), Vector3(hw - T, top + 0.01, za + run * 0.4), Color("#d9675a"))
		add_box("furniture", Vector3((3.6 + hw - T) * 0.5, (GF + top) * 0.5, za + run * 0.5), Vector3(hw - T - 3.6, top - GF, run))
	var rail := PackedVector3Array([Vector3(3.62, GF + 0.95, z0), Vector3(3.62, UF + 0.95, slab_z)])
	b.tube(wood, rail, 0.035, 5, Color("#7a5236"))
	for k in steps:
		var zz := z0 + (k + 0.5) * run
		var ty := GF + (k + 1) * rise
		b.box_mm(solid, Vector3(3.6, ty, zz - 0.02), Vector3(3.65, ty + 0.95 - rise * 0.5, zz + 0.02), Mats.TRIM)
	# Banister along the edge of the landing.
	var x := -hw + T
	while x <= 3.6:
		b.box_mm(solid, Vector3(x - 0.025, UF, slab_z - 0.02), Vector3(x + 0.025, UF + 0.72, slab_z + 0.03), Mats.TRIM)
		x += 0.22
	b.box_mm(wood, Vector3(-hw + T, UF + 0.7, slab_z - 0.05), Vector3(3.65, UF + 0.78, slab_z + 0.06), Color("#7a5236"))
	add_box("banister", Vector3((-hw + T + 3.65) * 0.5, UF + 0.4, slab_z), Vector3(3.65 + hw - T, 0.8, 0.2))

	# Landing: runner, bookshelf, grandfather clock, plant and family photos.
	_rug(b, Vector2(-0.8, 1.0), Vector2(0.8, 6.3), UF, Color("#2f6f8f"), Color("#f2c14e"))
	_bookshelf(b, Vector3(-hw + T, UF, 1.4), Vector3(-hw + T + 0.4, UF + 2.2, 5.6), Vector3.RIGHT)
	_grandfather_clock(b, Vector3(4.85, UF, 3.3))
	_plant(b, Vector3(3.4, UF, 6.0), 1.1)
	for k in 3:
		_picture(b, Vector3(hw - T - 0.01, 5.1 + 0.2 * (k % 2), 1.6 + k * 0.7), Vector3.LEFT, Vector2(0.45, 0.55), [Color("#e9b7a1"), Color("#a9c9db"), Color("#f2d58f")][k])
	# Stairwell: a chandelier off to one side.
	_chandelier(b, Vector3(2.3, 5.3, -3.4), UC)
	# Living room under the stairwell: sofa, coffee table, armchair, plants by the french doors.
	_rug(b, Vector2(-4.2, -5.6), Vector2(-0.9, -1.4), GF, Color("#c8423b"), Color("#fbf3dc"))
	_sofa(b, Vector3(-hw + T, GF, -5.2), Vector3(-hw + T + 0.9, GF, -1.6), Vector3.RIGHT, Color("#6b8fb5"))
	_furn(b, "wood", Vector3(-3.3, GF, -4.1), Vector3(-2.1, GF + 0.42, -2.7), Color("#a87a4f"))
	b.cylinder(solid, Transform3D(Basis(), Vector3(-2.6, GF + 0.42, -3.2)), 0.05, 0.05, 0.1, 8, Color("#fbf8f0"))
	_armchair(b, Vector3(-2.6, GF, -0.4), Vector3.FORWARD, Color("#e0a13a"))
	for s in [-1.0, 1.0]:
		_plant(b, Vector3(s * 2.1, GF, -hd + T + 0.45), 1.4)
	_floor_lamp(b, Vector3(-4.7, GF, -0.9))
	# Dining area under the landing.
	_furn(b, "wood", Vector3(-1.5, GF, 2.4), Vector3(1.5, GF + 0.76, 4.6), Color("#a87a4f"))
	for cx in [-0.8, 0.8]:
		for cz in [2.0, 5.0]:
			_chair(b, Vector3(cx, GF, cz), Color("#3f7d4f"))
	_pendant(b, Vector3(0, 2.75, 3.5), GC, Color("#f2c14e"), false)
	_picture(b, Vector3(-hw + T + 0.01, 1.9, -3.4), Vector3.RIGHT, Vector2(1.3, 0.8), Color("#a9c9db"))
	_lights.append([Vector3(0, 5.8, -3.0), Color("#ffe2b8"), 1.0, 8.0])
	_lights.append([Vector3(0, 2.9, 3.6), Color("#ffe2b8"), 0.7, 5.5])
	_lights.append([Vector3(0, 6.1, 3.6), Color("#ffe2b8"), 0.7, 5.5])


## One-storey cottage: kitchen (north) through an archway into the sitting room, where the
## landing rug lies in front of the fire.
func _cottage(b: MeshBuilder) -> void:
	var kit_col := Color("#f8f0dc")
	var sit_col := Color("#f2dcc8")
	var solid := _m("solid")
	var wood := _m("wood")
	var wall_z := 0.6
	_plinth(b)
	_trims(b, COTTAGE_EAVE)
	_floor(b, GF, -hd + T, hd - T, Color("#b98f68"))
	for s in [-1.0, 1.0]:
		for z in [-3.0, 3.0]:
			_win(Vector3(s, 0, 0), z, 2.1)
	var north := [_hole(-1.2, 1.2, GF, 2.7, "door"), _hole(2.4, 4.4, 1.4, 3.0), _hole(-4.4, -2.6, 1.4, 3.0, "glass")]
	_cross_wall(b, hd, 1.0, -hw, hw, 0.0, COTTAGE_EAVE, north, wall_color, kit_col)
	var south := [_hole(-4.4, -2.8, 1.4, 3.0, "glass"), _hole(2.8, 4.4, 1.4, 3.0, "glass")]
	_cross_wall(b, -hd, -1.0, -hw, hw, 0.0, COTTAGE_EAVE, south, wall_color, sit_col)
	_side_walls(b, 0.0, COTTAGE_EAVE)
	_side_plaster(b, GF, COTTAGE_CEIL, wall_z, hd - T, kit_col)
	_side_plaster(b, GF, COTTAGE_CEIL, -hd + T, wall_z - 0.2, sit_col)
	_cross_wall(b, wall_z, 1.0, -hw + T, hw - T, GF, COTTAGE_CEIL, [_hole(-1.6, 1.6, GF, 2.8, "arch")], kit_col, sit_col, false, 0.2)
	_ceiling(b, COTTAGE_CEIL, COTTAGE_EAVE, -hd + T, hd - T)
	_roof(b, COTTAGE_EAVE, 4.2)
	# Chimney on the south gable, above the fireplace.
	var ridge := COTTAGE_EAVE + 4.2
	b.box_mm(_m("brick"), Vector3(-0.5, COTTAGE_EAVE, -hd + 0.2), Vector3(0.5, ridge + 1.0, -hd + 1.1), Color.WHITE)
	b.box_mm(_m("stone"), Vector3(-0.6, ridge + 1.0, -hd + 0.1), Vector3(0.6, ridge + 1.14, -hd + 1.2), Color("#cfc6b6"))
	add_box("wall", Vector3(0, (COTTAGE_EAVE + ridge + 1.14) * 0.5, -hd + 0.65), Vector3(1.2, ridge + 1.14 - COTTAGE_EAVE, 1.1))

	# Kitchen: counters, fridge, stove, table and chairs, a pan rack and the cat's bowl.
	var cab := Color("#7fa58f")
	var top := Color("#efe7d6")
	_furn(b, "wood", Vector3(-hw + T, GF, 0.9), Vector3(-4.6, GF + 0.88, 4.3), cab)
	b.box_mm(solid, Vector3(-hw + T, GF + 0.88, 0.85), Vector3(-4.55, GF + 0.94, 4.35), top)
	b.box_mm(wood, Vector3(-hw + T, 2.3, 0.9), Vector3(-4.9, 3.1, 4.3), cab)
	_furn(b, "solid", Vector3(-hw + T, GF, 4.5), Vector3(-4.5, GF + 1.9, 5.5), Color("#f4f0e6"))
	b.box_mm(_m("metal"), Vector3(-4.52, GF + 1.0, 4.6), Vector3(-4.48, GF + 1.5, 4.66), Color("#9aa3a8"))
	_furn(b, "wood", Vector3(4.6, GF, 0.9), Vector3(hw - T, GF + 0.88, 5.5), cab)
	b.box_mm(solid, Vector3(4.55, GF + 0.88, 0.85), Vector3(hw - T, GF + 0.94, 5.55), top)
	b.box_mm(_m("metal"), Vector3(4.65, GF + 0.94, 1.4), Vector3(5.2, GF + 0.97, 2.2), Color("#3a3a3a"))
	for bz in [1.6, 2.0]:
		b.cylinder(_m("metal"), Transform3D(Basis(), Vector3(4.92, GF + 0.97, bz)), 0.11, 0.11, 0.02, 10, Color("#5b6270"))
	b.cylinder(_m("metal"), Transform3D(Basis(), Vector3(4.92, GF + 0.99, 1.6)), 0.12, 0.1, 0.18, 10, Color("#c8423b"))
	b.box_mm(_m("metal"), Vector3(4.7, GF + 0.9, 3.4), Vector3(5.15, GF + 0.95, 4.2), Color("#c9ced2"))
	_furn(b, "wood", Vector3(-3.9, GF, 1.8), Vector3(-2.2, GF + 0.78, 3.8), Color("#c9975a"))
	for cz in [2.3, 3.3]:
		_chair(b, Vector3(-4.3, GF, cz), Color("#c8423b"))
		_chair(b, Vector3(-1.8, GF, cz), Color("#c8423b"))
	b.cylinder(solid, Transform3D(Basis(), Vector3(-3.05, GF + 0.78, 2.8)), 0.22, 0.28, 0.1, 10, Color("#fbf8f0"))
	for k in 4:
		b.sphere(solid, Vector3(-3.05 + (k - 1.5) * 0.11, GF + 0.92, 2.8 + (k % 2) * 0.08), Vector3(0.06, 0.06, 0.06), 3, 6, [Color("#d8433b"), Color("#f2c14e"), Color("#7fae55"), Color("#e8873a")][k])
	_pendant(b, Vector3(-3.05, 2.9, 2.8), COTTAGE_CEIL, Color("#2f6f8f"))
	# Pan rack over the east counter.
	b.box_mm(_m("metal"), Vector3(3.6, 3.0, 2.0), Vector3(3.66, 3.04, 4.6), Color("#5b6270"))
	for k in 5:
		var pz := 2.2 + k * 0.55
		b.tube(_m("metal"), PackedVector3Array([Vector3(3.63, 3.0, pz), Vector3(3.63, 2.75, pz)]), 0.008, 3, Color("#5b6270"))
		b.cylinder(_m("metal"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(3.7, 2.62, pz)), 0.14, 0.14, 0.06, 10, Color("#b8644a") if k % 2 == 0 else Color("#9aa3a8"))
	add_box("lamp", Vector3(3.63, 2.8, 3.3), Vector3(0.3, 0.5, 2.8))
	# Drying herbs across the window.
	var herbs := PackedVector3Array([Vector3(2.4, 3.2, hd - T - 0.12), Vector3(3.4, 3.12, hd - T - 0.12), Vector3(4.4, 3.2, hd - T - 0.12)])
	b.tube(_m("rope"), herbs, 0.008, 3, Color("#c9a27e"))
	for k in 5:
		var hp := Vector3(2.6 + k * 0.42, 3.05, hd - T - 0.12)
		b.sphere(_m("foliage"), hp, Vector3(0.07, 0.14, 0.07), 3, 5, Color("#7a9a4a"))
	b.cylinder(solid, Transform3D(Basis(), Vector3(-1.9, GF, 4.9)), 0.13, 0.15, 0.07, 10, Color("#6fb4e8"))
	_rug(b, Vector2(-0.9, 3.4), Vector2(0.9, 5.4), GF, Color("#e0a13a"), Color("#7a5236"))

	# Sitting room: round rug (the landing spot), fireplace, armchairs, the cat, books and a lamp.
	var rug_c := Vector3(0, GF, -2.6)
	b.cylinder(solid, Transform3D(Basis(), rug_c), 1.95, 1.95, 0.018, 28, Color("#f2c14e"))
	b.cylinder(solid, Transform3D(Basis(), rug_c), 1.75, 1.75, 0.022, 28, Color("#c8423b"))
	b.cylinder(solid, Transform3D(Basis(), rug_c), 1.1, 1.1, 0.026, 24, Color("#e8873a"))
	_fireplace(b, -hd + T)
	_armchair(b, Vector3(-3.1, GF, -3.0), Vector3.RIGHT, Color("#7c4f9e"))
	_armchair(b, Vector3(3.1, GF, -3.0), Vector3.LEFT, Color("#3f7d4f"))
	# (The cat sits in the middle of the rug: props/cat, placed by the town.)
	_bookshelf(b, Vector3(-hw + T, GF, -1.6), Vector3(-hw + T + 0.4, GF + 2.1, 0.2), Vector3.RIGHT)
	_floor_lamp(b, Vector3(4.6, GF, -4.9))
	_furn(b, "wood", Vector3(4.2, GF, -1.4), Vector3(4.9, GF + 0.6, -0.7), Color("#a87a4f"))
	b.cylinder(solid, Transform3D(Basis(), Vector3(4.55, GF + 0.6, -1.05)), 0.06, 0.05, 0.08, 8, Color("#fbf8f0"))
	_picture(b, Vector3(-hw + T + 0.01, 2.0, -3.6), Vector3.RIGHT, Vector2(0.9, 0.7), Color("#b9d6a8"))
	_picture(b, Vector3(hw - T - 0.01, 2.0, -2.6), Vector3.LEFT, Vector2(0.7, 0.9), Color("#e6c3da"))
	_lights.append([Vector3(0, 3.0, 3.2), Color("#ffe2b8"), 0.8, 6.0])
	_lights.append([Vector3(0, 3.0, -2.2), Color("#ffe2b8"), 0.7, 6.0])
	_lights.append([Vector3(0, 0.9, -4.7), Color("#ff9a4a"), 1.3, 4.5])


## Glass greenhouse on a low brick base with doors open at both ends.
func _greenhouse(b: MeshBuilder) -> void:
	var glass := _m("glass_clear")
	var solid := _m("solid")
	var brick := _m("brick")
	var frame := Color("#f4f0e6")
	var pane := Color(0.85, 0.95, 1.0)
	var rise := 1.0
	var ridge := GH_WALL + rise
	var door := 1.1
	b.box_mm(_m("paving"), Vector3(-door, 0.0, -hd), Vector3(door, 0.04, hd), Color("#e8e1d3"), 4)
	# Long sides: brick base, glass, frame posts.
	for s in [-1.0, 1.0]:
		var xo: float = s * hw
		b.box_mm(brick, Vector3(minf(xo, xo - s * 0.18), 0, -hd), Vector3(maxf(xo, xo - s * 0.18), 0.5, hd), Color.WHITE)
		b.box_mm(glass, Vector3(xo - 0.015, 0.5, -hd), Vector3(xo + 0.015, GH_WALL, hd), pane)
		var z := -hd
		while z <= hd + 0.01:
			b.box_mm(solid, Vector3(xo - 0.04, 0.5, z - 0.03), Vector3(xo + 0.04, GH_WALL, z + 0.03), frame)
			z += depth / 6.0
		b.box_mm(solid, Vector3(xo - 0.05, GH_WALL - 0.05, -hd), Vector3(xo + 0.05, GH_WALL + 0.03, hd), frame)
		add_box("greenhouse", Vector3(xo - s * 0.05, GH_WALL * 0.5, 0), Vector3(0.2, GH_WALL, depth))
	# Ends: glass either side of the doorway and in the gable, doors swung open.
	for f in [-1.0, 1.0]:
		var ze: float = f * hd
		for s in [-1.0, 1.0]:
			var xa: float = s * door
			var xb: float = s * hw
			b.box_mm(glass, Vector3(minf(xa, xb), 0.0, ze - 0.015), Vector3(maxf(xa, xb), GH_WALL, ze + 0.015), pane)
			b.box_mm(solid, Vector3(xa - 0.04, 0, ze - 0.04), Vector3(xa + 0.04, GH_WALL, ze + 0.04), frame)
			add_box("greenhouse", Vector3((xa + xb) * 0.5, GH_WALL * 0.5, ze), Vector3(absf(xb - xa), GH_WALL, 0.12))
			# Door leaf swung outward.
			var dir := Vector3(-s * cos(1.75), 0, f * sin(1.75))
			var c := Vector3(xa, GH_WALL * 0.5, ze) + dir * (door * 0.5)
			var basis := Basis(Vector3.UP, atan2(-dir.z, dir.x))
			b.box(glass, Transform3D(basis, c), Vector3(door - 0.06, GH_WALL - 0.08, 0.02), pane)
			b.box(solid, Transform3D(basis, c + Vector3(0, GH_WALL * 0.5 - 0.04, 0)), Vector3(door, 0.05, 0.04), frame)
			b.box(solid, Transform3D(basis, c - Vector3(0, GH_WALL * 0.5 - 0.04, 0)), Vector3(door, 0.05, 0.04), frame)
			b.box(solid, Transform3D(basis, c + dir * (door * 0.5)), Vector3(0.05, GH_WALL, 0.04), frame)
		b.box_mm(solid, Vector3(-hw, GH_WALL - 0.04, ze - 0.04), Vector3(hw, GH_WALL + 0.03, ze + 0.04), frame)
		var tri := PackedVector3Array([Vector3(-hw, GH_WALL, ze), Vector3(hw, GH_WALL, ze), Vector3(0, ridge, ze)])
		b.poly(glass, tri, pane)
		add_convex("greenhouse", PackedVector3Array([Vector3(-hw, GH_WALL, ze - 0.06), Vector3(hw, GH_WALL, ze - 0.06), Vector3(0, ridge, ze - 0.06),
			Vector3(-hw, GH_WALL, ze + 0.06), Vector3(hw, GH_WALL, ze + 0.06), Vector3(0, ridge, ze + 0.06)]))
	# Roof panes, ridge and rafters.
	var angle := atan2(rise, hw)
	var slope_len := hw / cos(angle)
	for s in [-1.0, 1.0]:
		var mid := Vector3(s * hw * 0.5, GH_WALL + rise * 0.5, 0)
		var basis := Basis(Vector3.FORWARD, s * angle)
		b.box(glass, Transform3D(basis, mid), Vector3(slope_len, 0.02, depth), pane)
		var z := -hd
		while z <= hd + 0.01:
			b.box(solid, Transform3D(basis, Vector3(mid.x, mid.y, z) + basis * Vector3(0, 0.03, 0)), Vector3(slope_len, 0.05, 0.05), frame)
			z += depth / 6.0
		add_box_xf("greenhouse", Transform3D(basis, mid + basis * Vector3(0, 0.08, 0)), Vector3(slope_len + 0.1, 0.2, depth + 0.1))
	b.box_mm(solid, Vector3(-0.05, ridge - 0.04, -hd - 0.05), Vector3(0.05, ridge + 0.05, hd + 0.05), frame)
	# Potting benches, plants and tomatoes along both sides; a watering can in the aisle.
	for s in [-1.0, 1.0]:
		var x0: float = s * 1.35
		var x1: float = s * (hw - 0.2)
		b.box_mm(_m("wood"), Vector3(minf(x0, x1), 0.82, -hd + 0.3), Vector3(maxf(x0, x1), 0.88, hd - 0.3), Color("#a87a4f"))
		for lz in [-hd + 0.35, hd - 0.35]:
			b.box_mm(_m("wood"), Vector3(minf(x0, x1), 0, lz - 0.03), Vector3(minf(x0, x1) + 0.06, 0.82, lz + 0.03), Color("#8a6a52"))
			b.box_mm(_m("wood"), Vector3(maxf(x0, x1) - 0.06, 0, lz - 0.03), Vector3(maxf(x0, x1), 0.82, lz + 0.03), Color("#8a6a52"))
		add_box("furniture", Vector3((x0 + x1) * 0.5, 0.44, 0), Vector3(absf(x1 - x0), 0.88, depth - 0.6))
		var z := -hd + 0.6
		while z < hd - 0.4:
			var px: float = s * 1.68
			b.cylinder(brick, Transform3D(Basis(), Vector3(px, 0.88, z)), 0.1, 0.13, 0.18, 8, Color("#c46a4a"))
			var g := Color("#5f8f45").lerp(Color("#8ab45e"), _rng.randf())
			b.sphere(_m("foliage"), Vector3(px, 1.2 + _rng.randf() * 0.1, z), Vector3(0.24, 0.26, 0.24), 4, 7, g)
			if _rng.randf() < 0.6:
				for k in 3:
					b.sphere(solid, Vector3(px + _rng.randf_range(-0.15, 0.15), 1.1 + _rng.randf() * 0.25, z + _rng.randf_range(-0.15, 0.15)), Vector3(0.045, 0.045, 0.045), 3, 5, Color("#d8433b"))
			z += 0.62
	b.cylinder(_m("metal"), Transform3D(Basis(), Vector3(0.75, 0.04, 1.8)), 0.12, 0.11, 0.25, 10, Color("#3f7d4f"))
	b.tube(_m("metal"), PackedVector3Array([Vector3(0.85, 0.2, 1.8), Vector3(1.05, 0.34, 1.8)]), 0.015, 4, Color("#3f7d4f"))


# --- Willow Close (flight 7) --------------------------------------------------------------------

## Double-height library: in through an open upstairs window (north, east of center), down past
## tall bookshelves and a chandelier, out through a low window (south, west of center).
func _library(b: MeshBuilder) -> void:
	var in_col := Color("#efe3cc")
	var solid := _m("solid")
	var wood := _m("wood")
	_plinth(b)
	_trims(b, AF)
	_floor(b, GF, -hd + T, hd - T, Color("#a87a4f"))
	for s in [-1.0, 1.0]:
		for z in [-2.6, 2.6]:
			_win(Vector3(s, 0, 0), z, 2.0)
			_win(Vector3(s, 0, 0), z, 5.1)
	var north := [_hole(0.6, 3.0, 4.0, 6.2), _hole(-3.9, -1.7, 1.2, 2.8, "glass"), _hole(1.7, 3.9, 1.2, 2.8, "glass"),
		_hole(-3.9, -1.7, 4.3, 6.1, "glass")]
	_cross_wall(b, hd, 1.0, -hw, hw, 0.0, AF, north, wall_color, in_col)
	var south := [_hole(-3.0, -0.6, 1.2, 3.2), _hole(1.7, 3.9, 1.2, 2.8, "glass"), _hole(1.7, 3.9, 4.3, 6.1, "glass"),
		_hole(-3.9, -1.7, 4.3, 6.1, "glass")]
	_cross_wall(b, -hd, -1.0, -hw, hw, 0.0, AF, south, wall_color, in_col)
	_side_walls(b, 0.0, AF)
	_side_plaster(b, GF, UC, -hd + T, hd - T, in_col)
	_ceiling(b, UC, AF, -hd + T, hd - T)
	_roof(b, AF, 4.0)

	# Tall bookshelves on both walls, with a gap in the middle for a reading nook and a ladder.
	for s in [-1.0, 1.0]:
		var x0: float = s * (hw - T)
		var x1: float = s * (hw - T - 0.45)
		var normal := Vector3.RIGHT if s < 0 else Vector3.LEFT
		for zr in [[0.7, hd - T - 0.3], [-hd + T + 0.3, -0.7]]:
			_bookshelf(b, Vector3(minf(x0, x1), GF, zr[0]), Vector3(maxf(x0, x1), 4.2, zr[1]), normal)
	# Rolling ladder against the east shelves.
	var lx := hw - T - 0.55
	for dz in [-0.22, 0.22]:
		b.tube(wood, PackedVector3Array([Vector3(lx - 0.45, GF, 2.4 + dz), Vector3(lx, 4.1, 2.4 + dz)]), 0.03, 4, Color("#7a5236"))
	for k in 9:
		var t := (k + 0.5) / 9.0
		b.box_mm(wood, Vector3(lx - 0.45 * (1.0 - t) - 0.02, GF + 3.7 * t, 2.16), Vector3(lx - 0.45 * (1.0 - t) + 0.02, GF + 3.7 * t + 0.03, 2.64), Color("#a87a4f"))
	add_box_xf("furniture", Transform3D(Basis(Vector3.BACK, -atan2(0.45, 3.7)), Vector3(lx - 0.22, (GF + 4.1) * 0.5, 2.4)), Vector3(0.08, 3.75, 0.55))
	# Reading table, chairs, desk lamp, armchair and a globe on a stand.
	_rug(b, Vector2(-2.6, -2.6), Vector2(2.6, 2.6), GF, Color("#2f5560"), Color("#e0a13a"))
	_furn(b, "wood", Vector3(-1.0, GF, -0.9), Vector3(1.0, GF + 0.76, 0.9), Color("#8a6a52"))
	for cz in [-1.3, 1.3]:
		_chair(b, Vector3(0.0, GF, cz), Color("#c8423b"))
	_desk_lamp(b, Vector3(0.5, GF + 0.76, 0.3))
	b.box_mm(solid, Vector3(-0.6, GF + 0.76, -0.4), Vector3(-0.1, GF + 0.82, 0.0), Color("#3f7d4f"))
	_armchair(b, Vector3(-3.6, GF, 0.0), Vector3.RIGHT, Color("#7c4f9e"))
	_floor_lamp(b, Vector3(-3.7, GF, -1.0))
	_furn(b, "wood", Vector3(3.3, GF, -3.6), Vector3(3.7, GF + 0.6, -3.2), Color("#7a5236"))
	_globe(b, Vector3(3.5, GF + 0.6, -3.4))
	_chandelier(b, Vector3(-0.2, 5.6, 1.2), UC)
	_pendant(b, Vector3(-3.1, 3.6, -3.0), UC, Color("#2f6f8f"))
	_picture(b, Vector3(0, 3.6, hd - T - 0.01), Vector3.FORWARD, Vector2(1.4, 0.9), Color("#b9d6a8"))
	_lights.append([Vector3(0, 5.2, 1.0), Color("#ffe2b8"), 1.0, 8.0])
	_lights.append([Vector3(0, 2.8, -2.5), Color("#ffe2b8"), 0.7, 6.0])


## One-storey garage: in through the open roller door (west of center), over a little car, out
## through the open back window (east of center). Workbench and bikes along the walls.
func _garage(b: MeshBuilder) -> void:
	var in_col := Color("#e6e0d2")
	var solid := _m("solid")
	var wood := _m("wood")
	var metal := _m("metal")
	_plinth(b)
	_trims(b, GARAGE_EAVE)
	b.box_mm(_m("stone"), Vector3(-hw + T, GF - 0.04, -hd + T), Vector3(hw - T, GF, hd - T), Color("#bdb8ae"), 4)
	add_box("floor", Vector3(0, GF * 0.5, 0), Vector3(width - T * 2.0, GF, depth - T * 2.0))
	for s in [-1.0, 1.0]:
		_win(Vector3(s, 0, 0), 0.0, 2.0)
	var north := [_hole(-2.8, 0.4, GF, 2.9, "french"), _hole(1.4, 3.4, 1.4, 2.6, "glass")]
	_cross_wall(b, hd, 1.0, -hw, hw, 0.0, GARAGE_EAVE, north, wall_color, in_col)
	var south := [_hole(-0.6, 1.8, 1.0, 2.8), _hole(-3.4, -1.6, 1.4, 2.6, "glass")]
	_cross_wall(b, -hd, -1.0, -hw, hw, 0.0, GARAGE_EAVE, south, wall_color, in_col)
	_side_walls(b, 0.0, GARAGE_EAVE)
	_side_plaster(b, GF, GARAGE_CEIL, -hd + T, hd - T, in_col)
	_ceiling(b, GARAGE_CEIL, GARAGE_EAVE, -hd + T, hd - T)
	_roof(b, GARAGE_EAVE, 2.6)
	# The roller door, rolled up above the opening.
	b.cylinder(metal, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.45, 3.05, hd - T - 0.2)), 0.15, 0.15, 3.3, 10, Color("#c9ced2"))
	add_box("lamp", Vector3(-1.2, 3.05, hd - T - 0.2), Vector3(3.3, 0.3, 0.3))
	# A little car (low, so there's room to skim over it).
	var cc := Vector3(-0.6, GF, -0.3)
	var paint := Color("#e8546a")
	b.box_mm(solid, cc + Vector3(-0.85, 0.2, -2.1), cc + Vector3(0.85, 0.72, 2.1), paint)
	b.box_mm(solid, cc + Vector3(-0.75, 0.72, -1.1), cc + Vector3(0.75, 1.12, 0.9), paint.lightened(0.05))
	b.box_mm(_m("glass"), cc + Vector3(-0.72, 0.74, -1.12), cc + Vector3(0.72, 1.08, 0.92), Color("#a9c9db"))
	b.box_mm(solid, cc + Vector3(-0.77, 1.1, -1.12), cc + Vector3(0.77, 1.15, 0.92), Color("#fbf8f0"))
	for wx in [-0.8, 0.8]:
		for wz in [-1.35, 1.35]:
			b.cylinder(solid, Transform3D(Basis(Vector3.BACK, PI * 0.5), cc + Vector3(wx + 0.1, 0.27, wz)), 0.27, 0.27, 0.2, 12, Color("#2a2522"))
	for lz in [-2.11, 2.11]:
		for lx in [-0.55, 0.55]:
			b.box_mm(_m("glow"), cc + Vector3(lx - 0.15, 0.45, lz - 0.01), cc + Vector3(lx + 0.15, 0.58, lz + 0.01), Color("#fff1c9") if lz < 0 else Color("#ff6b5a"))
	add_box("furniture", cc + Vector3(0, 0.46, 0), Vector3(1.9, 0.72, 4.2))
	add_box("furniture", cc + Vector3(0, 0.935, -0.1), Vector3(1.54, 0.43, 2.04))
	# Workbench with a pegboard of tools along the east wall.
	var wx := hw - T
	_furn(b, "wood", Vector3(wx - 0.7, GF, -2.6), Vector3(wx, GF + 0.9, 1.2), Color("#a87a4f"))
	b.box_mm(wood, Vector3(wx - 0.03, GF + 1.2, -2.4), Vector3(wx, GF + 2.2, 1.0), Color("#c9a27e"))
	var tools := [Color("#c8423b"), Color("#2f6f8f"), Color("#e0a13a"), Color("#3f7d4f"), Color("#5b6270")]
	for k in 7:
		var tz := -2.1 + k * 0.45
		b.box_mm(metal, Vector3(wx - 0.06, GF + 1.4 + (k % 2) * 0.25, tz - 0.04), Vector3(wx - 0.02, GF + 1.85 + (k % 2) * 0.25, tz + 0.04), tools[k % tools.size()])
	b.cylinder(metal, Transform3D(Basis(), Vector3(wx - 0.4, GF + 0.9, -1.8)), 0.12, 0.12, 0.18, 8, Color("#5e9ac8"))
	# Two bikes hanging on the west wall.
	var bx := -hw + T + 0.15
	for k in 2:
		var bz := 1.3 - k * 2.2
		for wz in [-0.5, 0.5]:
			b.cylinder(solid, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(bx - 0.02, 1.9, bz + wz)), 0.33, 0.33, 0.04, 14, Color("#2a2522"))
		b.tube(metal, PackedVector3Array([Vector3(bx, 1.9, bz - 0.5), Vector3(bx, 2.25, bz), Vector3(bx, 1.9, bz + 0.5), Vector3(bx, 1.9, bz - 0.5)]), 0.025, 4, [Color("#6fb4e8"), Color("#e8873a")][k])
		add_box("furniture", Vector3(bx, 1.95, bz), Vector3(0.12, 0.75, 1.7))
	# Shelves of paint tins, a lawnmower and a ball.
	_furn(b, "wood", Vector3(-hw + T, GF, -hd + T), Vector3(-hw + T + 0.5, GF + 1.6, -hd + T + 1.8), Color("#8a6a52"))
	for k in 6:
		b.cylinder(metal, Transform3D(Basis(), Vector3(-hw + T + 0.25, GF + 0.55 + (k / 3) * 0.6, -hd + T + 0.3 + (k % 3) * 0.55)), 0.13, 0.13, 0.22, 8, tools[k % tools.size()])
	_furn(b, "solid", Vector3(2.4, GF, -hd + T + 0.3), Vector3(3.2, GF + 0.5, -hd + T + 1.3), Color("#3f7d4f"))
	b.sphere(solid, Vector3(2.0, GF + 0.18, 2.6), Vector3(0.18, 0.18, 0.18), 4, 8, Color("#f2c14e"))
	_lights.append([Vector3(0, 2.9, 0.0), Color("#fff1d8"), 0.9, 6.0])


## Two-storey hall with a landing over the north part. In through the french doors under the
## landing, then warm air from the floor grate lifts the plane up the open stairwell and out
## through the open upstairs window in the south wall (the reverse of the stairwell house).
func _stair_up(b: MeshBuilder) -> void:
	var hall_col := Color("#f4ead8")
	var solid := _m("solid")
	var wood := _m("wood")
	var slab_z := 2.5
	_plinth(b)
	_trims(b, AF)
	_floor(b, GF, -hd + T, hd - T, Color("#b98f68"))
	for s in [-1.0, 1.0]:
		for z in [-4.5, 0.0, 4.5]:
			_win(Vector3(s, 0, 0), z, 2.0)
			_win(Vector3(s, 0, 0), z, 5.1)
	var north := [_hole(-1.4, 1.4, GF, 2.8, "french"), _hole(-4.4, -2.6, 1.2, 2.8, "glass"), _hole(2.6, 4.4, 1.2, 2.8, "glass"),
		_hole(-4.4, -2.6, 4.4, 6.1, "glass"), _hole(2.6, 4.4, 4.4, 6.1, "glass")]
	_cross_wall(b, hd, 1.0, -hw, hw, 0.0, AF, north, wall_color, hall_col)
	var south := [_hole(-1.2, 1.2, 3.9, 6.1), _hole(-4.4, -2.6, 1.2, 2.8, "glass"), _hole(2.6, 4.4, 1.2, 2.8, "glass"),
		_hole(-4.4, -2.6, 4.4, 6.1, "glass"), _hole(2.6, 4.4, 4.4, 6.1, "glass")]
	_cross_wall(b, -hd, -1.0, -hw, hw, 0.0, AF, south, wall_color, hall_col)
	_side_walls(b, 0.0, AF)
	_side_plaster(b, GF, UC, -hd + T, hd - T, hall_col)
	_ceiling(b, UC, AF, -hd + T, hd - T)
	_roof(b, AF, 4.0)
	# Landing slab over the north part, with a banister along its edge.
	b.box_mm(_m("plaster"), Vector3(-hw + T, GC, slab_z), Vector3(hw - T, UF - 0.04, hd - T), Color("#fbf7ee"))
	b.box_mm(wood, Vector3(-hw + T, UF - 0.04, slab_z), Vector3(hw - T, UF, hd - T), Color("#c9a27e"))
	add_box("wall", Vector3(0, (GC + UF) * 0.5, (slab_z + hd - T) * 0.5), Vector3(width - T * 2.0, UF - GC, hd - T - slab_z))
	var x := -hw + T + 1.6
	while x <= hw - T:
		b.box_mm(solid, Vector3(x - 0.025, UF, slab_z - 0.02), Vector3(x + 0.025, UF + 0.72, slab_z + 0.03), Mats.TRIM)
		x += 0.22
	b.box_mm(wood, Vector3(-hw + T + 1.6, UF + 0.7, slab_z - 0.05), Vector3(hw - T, UF + 0.78, slab_z + 0.06), Color("#7a5236"))
	add_box("banister", Vector3((-hw + T + 1.6 + hw - T) * 0.5, UF + 0.4, slab_z), Vector3(width - T * 2.0 - 1.6, 0.8, 0.2))
	# Stairs along the west wall, rising north up to the landing.
	var steps := 13
	var run := 0.6
	var rise := (UF - GF) / steps
	var z0 := slab_z - steps * run
	for k in steps:
		var za := z0 + k * run
		var top := GF + (k + 1) * rise
		b.box_mm(wood, Vector3(-hw + T, GF, za), Vector3(-hw + T + 1.5, top, za + run), Color("#a87a4f"))
		b.box_mm(solid, Vector3(-hw + T, top - 0.02, za), Vector3(-hw + T + 1.5, top + 0.01, za + run * 0.4), Color("#2f6f8f"))
		add_box("furniture", Vector3(-hw + T + 0.75, (GF + top) * 0.5, za + run * 0.5), Vector3(1.5, top - GF, run))
	b.tube(wood, PackedVector3Array([Vector3(-hw + T + 1.52, GF + 0.95, z0), Vector3(-hw + T + 1.52, UF + 0.95, slab_z)]), 0.035, 5, Color("#7a5236"))
	for k in steps:
		var zz := z0 + (k + 0.5) * run
		var ty := GF + (k + 1) * rise
		b.box_mm(solid, Vector3(-hw + T + 1.5, ty, zz - 0.02), Vector3(-hw + T + 1.55, ty + 0.95 - rise * 0.5, zz + 0.02), Mats.TRIM)
	# The warm-air floor grate in the middle of the hall, with radiators on the east wall.
	b.box_mm(_m("metal"), Vector3(-0.9, GF, -2.9), Vector3(0.9, GF + 0.015, -1.1), Color("#4a4640"))
	for k in 8:
		var gz := -2.8 + k * 0.22
		b.box_mm(_m("metal"), Vector3(-0.85, GF + 0.015, gz), Vector3(0.85, GF + 0.03, gz + 0.06), Color("#8a8f94"))
	# Under the landing: a piano and a coat stand; in the hall: a plant, a clock and pictures.
	_furn(b, "solid", Vector3(2.4, GF, 5.6), Vector3(hw - T, GF + 1.3, hd - T), Color("#2a2522"))
	b.box_mm(solid, Vector3(2.4, GF + 0.75, 5.4), Vector3(hw - T, GF + 0.8, 5.6), Color("#fbf8f0"))
	_furn(b, "wood", Vector3(-hw + T + 2.0, GF, 5.8), Vector3(-hw + T + 2.4, GF + 1.8, 6.2), Color("#7a5236"))
	_plant(b, Vector3(3.8, GF, -hd + T + 0.6), 1.3)
	_grandfather_clock(b, Vector3(4.6, UF, 4.4))
	_plant(b, Vector3(-3.2, UF, 5.8), 1.0)
	for k in 4:
		_picture(b, Vector3(-hw + T + 0.01, 2.6 + k * 0.6, -3.2 + k * 1.6), Vector3.RIGHT, Vector2(0.5, 0.6), [Color("#e9b7a1"), Color("#a9c9db"), Color("#f2d58f"), Color("#b9d6a8")][k])
	_pendant(b, Vector3(3.2, 5.4, -4.4), UC, Color("#e0a13a"))
	_lights.append([Vector3(0, 5.6, -2.5), Color("#ffe2b8"), 1.0, 8.0])
	_lights.append([Vector3(0, 2.9, 4.6), Color("#ffe2b8"), 0.7, 5.5])


## One-storey den: in through the open garden doors (east of center) and land in the dog's big
## round bed. Biscuit the dog sits beside it with a ball.
func _den(b: MeshBuilder) -> void:
	var in_col := Color("#f3e6d3")
	var solid := _m("solid")
	_plinth(b)
	_trims(b, COTTAGE_EAVE)
	_floor(b, GF, -hd + T, hd - T, Color("#b98f68"))
	for s in [-1.0, 1.0]:
		for z in [-3.0, 3.0]:
			_win(Vector3(s, 0, 0), z, 2.1)
	var north := [_hole(-0.4, 2.6, GF, 3.1, "french"), _hole(-4.4, -2.6, 1.4, 3.0, "glass")]
	_cross_wall(b, hd, 1.0, -hw, hw, 0.0, COTTAGE_EAVE, north, wall_color, in_col)
	var south := [_hole(-4.4, -2.8, 1.4, 3.0, "glass"), _hole(-1.0, 1.0, 1.4, 3.0, "glass"), _hole(2.8, 4.4, 1.4, 3.0, "glass")]
	_cross_wall(b, -hd, -1.0, -hw, hw, 0.0, COTTAGE_EAVE, south, wall_color, in_col)
	_side_walls(b, 0.0, COTTAGE_EAVE)
	_side_plaster(b, GF, COTTAGE_CEIL, -hd + T, hd - T, in_col)
	_ceiling(b, COTTAGE_CEIL, COTTAGE_EAVE, -hd + T, hd - T)
	_roof(b, COTTAGE_EAVE, 4.0)
	# The dog's bed (the landing spot): a big round cushion with a rim and a toy bone.
	var bed := Vector3(DOG_BED.x, GF, DOG_BED.z)
	b.cylinder(solid, Transform3D(Basis(), bed), 1.45, 1.45, 0.1, 28, Color("#7c4f9e"))
	b.cylinder(solid, Transform3D(Basis(), bed + Vector3(0, 0.1, 0)), 1.3, 1.3, 0.04, 28, Color("#f2d58f"))
	b.tube(solid, _ring(bed + Vector3(0, 0.16, 0), 1.38, 24), 0.08, 6, Color("#7c4f9e"))
	for s in [-1.0, 1.0]:
		b.sphere(solid, bed + Vector3(-0.4 + s * 0.16, 0.18, 0.5), Vector3(0.07, 0.05, 0.07), 3, 6, Color("#fbf8f0"))
	b.box_mm(solid, bed + Vector3(-0.42, 0.15, 0.47), bed + Vector3(-0.38, 0.19, 0.53), Color("#fbf8f0"))
	# Biscuit himself sits in the middle of the bed (props/dog, placed by the town).
	b.sphere(solid, Vector3(2.5, GF + 0.12, -2.4), Vector3(0.12, 0.12, 0.12), 4, 8, Color("#c8423b"))
	# Sofa, TV cabinet, bookshelf, a floor lamp and a window seat.
	_rug(b, Vector2(-2.6, -4.4), Vector2(2.2, 1.2), GF, Color("#e0a13a"), Color("#3f7d4f"))
	_sofa(b, Vector3(-hw + T, GF, -3.8), Vector3(-hw + T + 0.9, GF, 0.2), Vector3.RIGHT, Color("#3f7d4f"))
	_furn(b, "wood", Vector3(hw - T - 0.5, GF, -1.4), Vector3(hw - T, GF + 0.6, 1.4), Color("#7a5236"))
	b.box_mm(solid, Vector3(hw - T - 0.3, GF + 0.6, -0.9), Vector3(hw - T - 0.2, GF + 1.35, 0.9), Color("#24324f"))
	add_box("furniture", Vector3(hw - T - 0.25, GF + 0.98, 0), Vector3(0.1, 0.75, 1.8))
	_bookshelf(b, Vector3(-hw + T, GF, 1.2), Vector3(-hw + T + 0.4, GF + 2.0, 4.0), Vector3.RIGHT)
	_floor_lamp(b, Vector3(-4.6, GF, -4.6))
	_furn(b, "solid", Vector3(-1.0, GF, -hd + T), Vector3(1.0, GF + 0.5, -hd + T + 0.55), Color("#c8423b"))
	_plant(b, Vector3(4.6, GF, 4.2), 1.2)
	_picture(b, Vector3(hw - T - 0.01, 2.3, 2.6), Vector3.LEFT, Vector2(0.9, 0.7), Color("#a9c9db"))
	_picture(b, Vector3(-2.0, 2.3, hd - T - 0.01), Vector3.FORWARD, Vector2(0.7, 0.9), Color("#e9b7a1"))
	_pendant(b, Vector3(-2.6, 2.9, 2.6), COTTAGE_CEIL, Color("#f2c14e"))
	_lights.append([Vector3(0, 3.0, 2.0), Color("#ffe2b8"), 0.8, 6.5])
	_lights.append([Vector3(0, 3.0, -2.6), Color("#ffe2b8"), 0.8, 6.5])


static func _ring(c: Vector3, r: float, n: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in n + 1:
		var a := TAU * i / n
		pts.append(c + Vector3(cos(a) * r, 0, sin(a) * r))
	return pts


# --- Shell helpers ------------------------------------------------------------------------------

## Upstairs playroom (Juniper Row, flight 9): a toy train round the rug, a play tent, a rocking
## horse and three toys hanging from the ceiling (a balloon, a dragon and a rocket) to weave
## between. In through the north window, out through the south one; the ground floor is closed.
func _playroom(b: MeshBuilder) -> void:
	var in_col := Color("#fdf0d8")
	var solid := _m("solid")
	var wood := _m("wood")
	_body_shell(b, UF)
	_trims(b, AF)
	for x in [-2.8, 2.8]:
		_win(Vector3.BACK, x, 2.0)
		_win(Vector3.FORWARD, x, 2.0)
	_front_door(b, Vector3.BACK, 0.0)
	for s in [-1.0, 1.0]:
		for z in [-2.6, 2.6]:
			_win(Vector3(s, 0, 0), z, 2.0)
			_win(Vector3(s, 0, 0), z, 5.1)
	_floor(b, UF, -hd + T, hd - T, Color("#d9b48a"))
	var north := [_hole(-1.2, 1.2, 4.1, 6.3), _hole(-3.9, -2.1, 4.4, 6.1, "glass"), _hole(2.1, 3.9, 4.4, 6.1, "glass")]
	_cross_wall(b, hd, 1.0, -hw, hw, UF, AF, north, wall_color, in_col)
	var south := [_hole(-1.4, 1.0, 4.0, 6.2), _hole(-4.2, -2.4, 4.4, 6.1, "glass"), _hole(2.2, 4.0, 4.4, 6.1, "glass")]
	_cross_wall(b, -hd, -1.0, -hw, hw, UF, AF, south, wall_color, in_col)
	_side_walls(b, UF, AF)
	_side_plaster(b, UF, UC, -hd + T, hd - T, in_col)
	_ceiling(b, UC, AF, -hd + T, hd - T)
	_roof(b, AF, 4.0)

	# A big round rug with the toy train running round it.
	b.cylinder(solid, Transform3D(Basis(), Vector3(0, UF, 0)), 2.5, 2.5, 0.018, 28, Color("#6fb4e8"))
	b.cylinder(solid, Transform3D(Basis(), Vector3(0, UF, 0)), 2.25, 2.25, 0.022, 28, Color("#fbf8f0"))
	b.cylinder(solid, Transform3D(Basis(), Vector3(0, UF, 0)), 1.4, 1.4, 0.026, 24, Color("#f2c14e"))
	var rx := 3.4
	var rz := 3.6
	var rail_a := PackedVector3Array()
	var rail_b := PackedVector3Array()
	for k in 49:
		var a := TAU * k / 48.0
		var p := Vector3(sin(a) * rx, UF + 0.03, cos(a) * rz)
		var out := Vector3(sin(a) / rx, 0, cos(a) / rz).normalized()
		if k < 48:
			b.box(wood, Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), p), Vector3(0.05, 0.03, 0.34), Color("#7a5236"))
		rail_a.append(p + out * 0.11 + Vector3(0, 0.03, 0))
		rail_b.append(p - out * 0.11 + Vector3(0, 0.03, 0))
	b.tube(_m("metal"), rail_a, 0.012, 3, Color("#9aa3a8"))
	b.tube(_m("metal"), rail_b, 0.012, 3, Color("#9aa3a8"))
	# The train (an engine and two carriages) runs round the track: built in _after_build.
	_train_r = Vector2(rx, rz)
	# Play tent in the north-west corner, rocking horse to the east, toy shelves and a toy box.
	var tc := Vector3(-4.0, UF, 3.3)
	b.cylinder(_m("cloth"), Transform3D(Basis(), tc), 1.0, 0.04, 1.9, 6, Color("#e8546a"))
	b.cylinder(_m("cloth"), Transform3D(Basis(), tc + Vector3(0, 0.6, 0)), 0.69, 0.68, 0.18, 6, Color("#fbf8f0"))
	add_cylinder("furniture", tc, 0.95, 1.9)
	var hc := Vector3(3.8, UF, 2.6)
	for s in [-1.0, 1.0]:
		var arc := PackedVector3Array()
		for k in 9:
			var t := -0.6 + 1.2 * k / 8.0
			arc.append(hc + Vector3(s * 0.25, 0.18 - cos(t * 1.4) * 0.12, sin(t) * 0.75))
		b.tube(wood, arc, 0.035, 4, Color("#c8423b"))
		for lz in [-0.35, 0.35]:
			b.tube(wood, PackedVector3Array([hc + Vector3(s * 0.25, 0.08, lz), hc + Vector3(s * 0.12, 0.62, lz * 0.6)]), 0.03, 4, Color("#f4f0e6"))
	b.box_mm(solid, hc + Vector3(-0.17, 0.6, -0.45), hc + Vector3(0.17, 0.88, 0.4), Color("#f4f0e6"))
	b.box(solid, Transform3D(Basis(Vector3.RIGHT, -0.5), hc + Vector3(0, 1.05, 0.5)), Vector3(0.2, 0.45, 0.22), Color("#f4f0e6"))
	b.box_mm(solid, hc + Vector3(-0.04, 0.88, 0.1), hc + Vector3(0.04, 1.2, 0.55), Color("#7a5236"))
	b.box_mm(solid, hc + Vector3(-0.18, 0.88, -0.2), hc + Vector3(0.18, 0.92, 0.1), Color("#c8423b"))
	add_box("furniture", hc + Vector3(0, 0.6, 0), Vector3(0.6, 1.2, 1.5))
	_bookshelf(b, Vector3(hw - T - 0.4, UF, -4.4), Vector3(hw - T, UF + 1.6, -1.4), Vector3.LEFT)
	_furn(b, "wood", Vector3(-4.9, UF, -4.3), Vector3(-3.5, UF + 0.6, -3.3), Color("#2f6f8f"))
	b.box_mm(solid, Vector3(-4.95, UF + 0.6, -4.35), Vector3(-3.45, UF + 0.66, -3.25), Color("#f2c14e"))
	# Beanbags and building blocks scattered about.
	b.sphere(_m("cloth"), Vector3(-3.6, UF + 0.3, 0.6), Vector3(0.55, 0.32, 0.55), 4, 10, Color("#7c4f9e"))
	b.sphere(_m("cloth"), Vector3(-2.9, UF + 0.3, -1.6), Vector3(0.55, 0.32, 0.55), 4, 10, Color("#e0a13a"))
	var block_cols := [Color("#e8546a"), Color("#f2c14e"), Color("#6fb4e8"), Color("#7fd08c")]
	for k in 14:
		var p := Vector3(_rng.randf_range(-1.6, 1.6), UF + 0.09, _rng.randf_range(-1.6, 1.6))
		var stack := 1 if k % 4 != 0 else 3
		for st in stack:
			b.box(solid, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), p + Vector3(0, st * 0.17, 0)), Vector3(0.16, 0.16, 0.16), block_cols[(k + st) % 4])
	# The hanging toys: weave left, right, left between them.
	_toy_balloon(b, PLAY_TOYS[0])
	_toy_dragon(b, PLAY_TOYS[1])
	_toy_rocket(b, PLAY_TOYS[2])
	# Thick red strings (they show against the cream walls, so the gaps are easy to read), each
	# on a little ceiling hook.
	for p: Vector3 in PLAY_TOYS:
		b.tube(solid, PackedVector3Array([p + Vector3(0, 0.25, 0), Vector3(p.x, UC, p.z)]), 0.022, 5, Color("#c8323f"))
		b.cylinder(solid, Transform3D(Basis(), Vector3(p.x, UC - 0.04, p.z)), 0.07, 0.07, 0.04, 8, Color("#8a2430"))
		add_sphere("furniture", p, 0.36)
	_picture(b, Vector3(-hw + T + 0.01, 5.2, -1.0), Vector3.RIGHT, Vector2(1.0, 0.7), Color("#b9d6a8"))
	_picture(b, Vector3(hw - T - 0.01, 5.3, 2.6), Vector3.LEFT, Vector2(0.7, 0.9), Color("#f2d58f"))
	_pendant(b, Vector3(-3.2, 6.0, -2.6), UC, Color("#7fd08c"))
	_pendant(b, Vector3(3.2, 6.0, -0.6), UC, Color("#e8546a"))
	_lights.append([Vector3(0, 6.1, 2.2), Color("#ffe2b8"), 0.9, 6.5])
	_lights.append([Vector3(0, 6.1, -2.2), Color("#ffe2b8"), 0.9, 6.5])


## The playroom's toy train: an engine and two carriages (local +z forward), moved round the
## oval track in _process.
func _build_train() -> void:
	var solid := _m("solid")
	var cols := [Color("#c8423b"), Color("#2f6f8f"), Color("#3f7d4f")]
	for ci in 3:
		var tb := MeshBuilder.new()
		tb.box(solid, Transform3D(Basis(), Vector3(0, 0.14, 0)), Vector3(0.26, 0.22, 0.42), cols[ci])
		if ci == 0:
			tb.cylinder(solid, Transform3D(Basis(), Vector3(0, 0.25, 0.12)), 0.05, 0.06, 0.18, 8, Color("#33303a"))
			tb.box(solid, Transform3D(Basis(), Vector3(0, 0.33, -0.1)), Vector3(0.26, 0.18, 0.16), Color("#f2c14e"))
			tb.sphere(solid, Vector3(0, 0.16, 0.22), Vector3(0.05, 0.05, 0.02), 3, 8, Color("#fff4c2"))
		else:
			# A load of building blocks in each carriage.
			for k in 2:
				tb.box(solid, Transform3D(Basis(Vector3.UP, 0.3 + k), Vector3(0, 0.3, -0.09 + k * 0.18)), Vector3(0.13, 0.13, 0.13), [Color("#f2c14e"), Color("#e8546a")][(k + ci) % 2])
		for wz in [-0.13, 0.13]:
			for wx in [-0.14, 0.14]:
				tb.cylinder(solid, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(wx, 0.04, wz)), 0.05, 0.05, 0.03, 8, Color("#33303a"))
		var car := Node3D.new()
		car.name = "TrainCar%d" % ci
		car.add_child(tb.build_instance("Model", false))
		add_child(car)
		_train_cars.append(car)
	_place_train()


func _process(delta: float) -> void:
	_train_a = fmod(_train_a + delta * TRAIN_SPEED, TAU)
	_place_train()


func _place_train() -> void:
	var rx := _train_r.x
	var rz := _train_r.y
	for ci in _train_cars.size():
		var a := _train_a - ci * TRAIN_GAP
		var p := Vector3(sin(a) * rx, UF + 0.06, cos(a) * rz)
		var tan := Vector3(cos(a) * rx, 0, -sin(a) * rz).normalized()
		# A little clickety-clack bob.
		p.y += absf(sin(a * 40.0 + ci)) * 0.008
		_train_cars[ci].transform = Transform3D(Basis(Vector3.UP, atan2(tan.x, tan.z)), p)


func _toy_balloon(b: MeshBuilder, c: Vector3) -> void:
	var solid := _m("solid")
	var stripes := [Color("#e8546a"), Color("#f2c14e"), Color("#6fb4e8")]
	for k in 3:
		b.sphere(solid, c + Vector3(0, 0.1 - k * 0.12, 0), Vector3(0.34 - k * 0.07, 0.12, 0.34 - k * 0.07), 3, 10, stripes[k])
	b.sphere(solid, c + Vector3(0, 0.2, 0), Vector3(0.3, 0.16, 0.3), 3, 10, Color("#e8546a"))
	b.box_mm(_m("wood"), c + Vector3(-0.09, -0.38, -0.09), c + Vector3(0.09, -0.26, 0.09), Color("#a87a4f"))


func _toy_dragon(b: MeshBuilder, c: Vector3) -> void:
	var solid := _m("solid")
	for k in 5:
		var p := c + Vector3(0, sin(k * 1.3) * 0.06, 0.32 - k * 0.16)
		b.sphere(solid, p, Vector3(0.12 - k * 0.015, 0.11 - k * 0.012, 0.12), 3, 8, Color("#3f7d4f") if k % 2 == 1 else Color("#7fd08c"))
	b.sphere(solid, c + Vector3(0, 0.05, 0.45), Vector3(0.14, 0.12, 0.16), 3, 8, Color("#3f7d4f"))
	for s in [-1.0, 1.0]:
		var wing := PackedVector3Array([c + Vector3(0, 0.08, 0.2), c + Vector3(s * 0.42, 0.22, 0.05), c + Vector3(0, 0.08, -0.05)])
		b.poly(solid, wing, Color("#f2c14e"))
		var back := wing.duplicate()
		back.reverse()
		b.poly(solid, back, Color("#f2c14e"))


func _toy_rocket(b: MeshBuilder, c: Vector3) -> void:
	var solid := _m("solid")
	b.cylinder(solid, Transform3D(Basis(), c + Vector3(0, -0.25, 0)), 0.11, 0.11, 0.38, 10, Color("#fbf8f0"))
	b.cylinder(solid, Transform3D(Basis(), c + Vector3(0, 0.13, 0)), 0.11, 0.0, 0.2, 10, Color("#c8423b"))
	b.sphere(_m("window_lit"), c + Vector3(0, -0.02, 0.1), Vector3(0.04, 0.04, 0.02), 2, 6, Color("#6fb4e8"))
	for k in 3:
		var a := TAU * k / 3.0
		b.box(solid, Transform3D(Basis(Vector3.UP, a), c + Vector3(sin(a) * 0.13, -0.28, cos(a) * 0.13)), Vector3(0.03, 0.16, 0.12), Color("#c8423b"))


## One-storey music room (flight 9): in through the open garden doors, past the drum kit and the
## grand piano, between the harp and the double bass and out through the open window at the end.
func _music_room(b: MeshBuilder) -> void:
	var in_col := Color("#f3e6f0")
	var solid := _m("solid")
	var wood := _m("wood")
	_plinth(b)
	_trims(b, COTTAGE_EAVE)
	_floor(b, GF, -hd + T, hd - T, Color("#8a5f3a"))
	for s in [-1.0, 1.0]:
		for z in [-2.8, 2.8]:
			_win(Vector3(s, 0, 0), z, 2.1)
	var north := [_hole(-1.4, 1.4, GF, 2.8, "french"), _hole(-4.4, -2.6, 1.4, 3.0, "glass"), _hole(2.6, 4.4, 1.4, 3.0, "glass")]
	_cross_wall(b, hd, 1.0, -hw, hw, 0.0, COTTAGE_EAVE, north, wall_color, in_col)
	var south := [_hole(-0.8, 1.4, 1.2, 2.9), _hole(-4.4, -2.8, 1.4, 3.0, "glass"), _hole(3.0, 4.4, 1.4, 3.0, "glass")]
	_cross_wall(b, -hd, -1.0, -hw, hw, 0.0, COTTAGE_EAVE, south, wall_color, in_col)
	_side_walls(b, 0.0, COTTAGE_EAVE)
	_side_plaster(b, GF, COTTAGE_CEIL, -hd + T, hd - T, in_col)
	_ceiling(b, COTTAGE_CEIL, COTTAGE_EAVE, -hd + T, hd - T)
	_roof(b, COTTAGE_EAVE, 4.0)

	_rug(b, Vector2(-2.2, -3.6), Vector2(2.2, 3.4), GF, Color("#7c4f9e"), Color("#f2c14e"))
	# Grand piano (lid propped open) with its bench.
	var pc := Vector3(3.2, GF, 1.6)
	b.box_mm(solid, pc + Vector3(-1.2, 0.68, -0.8), pc + Vector3(1.2, 1.0, 0.9), Color("#26232b"))
	b.box_mm(solid, pc + Vector3(-1.2, 0.86, 0.9), pc + Vector3(1.2, 0.9, 1.15), Color("#fbf8f0"))
	for kx in 13:
		b.box_mm(solid, pc + Vector3(-1.12 + kx * 0.18, 0.9, 1.0), pc + Vector3(-1.04 + kx * 0.18, 0.93, 1.13), Color("#26232b"))
	for lp in [Vector3(-1.05, 0, -0.65), Vector3(1.05, 0, -0.65), Vector3(0, 0, 0.75)]:
		b.box_mm(solid, pc + lp + Vector3(-0.06, 0, -0.06), pc + lp + Vector3(0.06, 0.68, 0.06), Color("#26232b"))
	b.box(solid, Transform3D(Basis(Vector3.BACK, 0.75), pc + Vector3(-0.55, 1.42, 0.0)), Vector3(1.6, 0.04, 1.6), Color("#2f2b35"))
	add_box("furniture", pc + Vector3(0, 0.5, 0.15), Vector3(2.4, 1.0, 2.0))
	add_box_xf("furniture", Transform3D(Basis(Vector3.BACK, 0.75), pc + Vector3(-0.55, 1.42, 0.0)), Vector3(1.6, 0.1, 1.6))
	_furn(b, "solid", pc + Vector3(-0.5, 0, 1.4), pc + Vector3(0.5, 0.5, 1.8), Color("#26232b"))
	# Drum kit in the north-west corner.
	var dc := Vector3(-3.5, GF, 2.6)
	b.cylinder(solid, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), dc + Vector3(0, 0.33, -0.18)), 0.33, 0.33, 0.36, 14, Color("#c8423b"))
	b.cylinder(solid, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), dc + Vector3(0, 0.33, 0.01)), 0.3, 0.3, 0.02, 14, Color("#fbf8f0"))
	for tp in [Vector3(-0.45, 0.62, 0.15), Vector3(0.45, 0.62, 0.15), Vector3(0.6, 0.45, -0.45)]:
		b.cylinder(solid, Transform3D(Basis(), dc + tp), 0.18, 0.18, 0.2, 12, Color("#c8423b"))
		b.cylinder(solid, Transform3D(Basis(), dc + tp + Vector3(0, 0.2, 0)), 0.18, 0.18, 0.01, 12, Color("#fbf8f0"))
	for cp in [Vector3(-0.85, 0, -0.2), Vector3(0.95, 0, 0.35)]:
		b.cylinder(_m("metal"), Transform3D(Basis(), dc + cp), 0.015, 0.015, 1.3, 4, Color("#9aa3a8"))
		b.cylinder(_m("metal"), Transform3D(Basis(Vector3.RIGHT, 0.12), dc + cp + Vector3(0, 1.3, 0)), 0.32, 0.32, 0.01, 14, Color("#d4a63a"))
	_chair(b, dc + Vector3(0, 0, -0.9), Color("#33303a"))
	add_box("furniture", dc + Vector3(0, 0.7, 0), Vector3(2.2, 1.4, 1.6))
	# Harp (east of the line) and a double bass on its stand (west): fly between them.
	var hp := Vector3(1.2, GF, -1.6)
	b.box_mm(wood, hp + Vector3(-0.08, 0, -0.25), hp + Vector3(0.08, 0.12, 0.35), Color("#c99a4a"))
	b.tube(wood, PackedVector3Array([hp + Vector3(0, 0.1, 0.3), hp + Vector3(0, 1.75, 0.3)]), 0.04, 5, Color("#c99a4a"))
	b.tube(wood, PackedVector3Array([hp + Vector3(0, 0.12, -0.2), hp + Vector3(0, 1.0, -0.35), hp + Vector3(0, 1.55, -0.1), hp + Vector3(0, 1.75, 0.3)]), 0.05, 5, Color("#c99a4a"))
	for k in 7:
		var z := -0.15 + k * 0.065
		b.tube(_m("rope"), PackedVector3Array([hp + Vector3(0, 0.14, z), hp + Vector3(0, 1.2 + k * 0.07, z)]), 0.004, 3, Color("#f6e3b8"))
	add_box("furniture", hp + Vector3(0, 0.9, 0.05), Vector3(0.25, 1.8, 0.75))
	var bp := Vector3(-1.4, GF, 0.6)
	b.sphere(wood, bp + Vector3(0, 0.55, 0), Vector3(0.32, 0.45, 0.16), 4, 10, Color("#8a4a2a"))
	b.sphere(wood, bp + Vector3(0, 0.95, 0), Vector3(0.24, 0.3, 0.14), 4, 10, Color("#8a4a2a"))
	b.tube(wood, PackedVector3Array([bp + Vector3(0, 1.1, 0), bp + Vector3(0, 1.85, 0)]), 0.03, 4, Color("#26232b"))
	add_box("furniture", bp + Vector3(0, 0.9, 0), Vector3(0.7, 1.8, 0.4))
	# Music stands, sheet music on the floor, guitars on the wall, a gramophone, the chandelier.
	for ms in [Vector3(-0.2, GF, -3.4), Vector3(-2.6, GF, -1.0)]:
		b.cylinder(_m("metal"), Transform3D(Basis(), ms), 0.012, 0.012, 1.1, 4, Color("#33303a"))
		b.box(solid, Transform3D(Basis(Vector3.RIGHT, -0.4), ms + Vector3(0, 1.2, 0)), Vector3(0.45, 0.32, 0.02), Color("#fbf8f0"))
	for k in 6:
		var p := Vector3(_rng.randf_range(-1.8, 1.8), GF + 0.03, _rng.randf_range(-3.0, 3.0))
		b.box(solid, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), p), Vector3(0.21, 0.005, 0.3), Color("#fbf8f0"))
	var guitar_cols := [Color("#c8423b"), Color("#e0a13a"), Color("#2f6f8f")]
	for gi in 3:
		var g := Vector3(-hw + T + 0.08, 1.9, -3.4 + gi * 1.7)
		b.sphere(wood, g + Vector3(0, -0.25, 0), Vector3(0.05, 0.28, 0.22), 3, 8, guitar_cols[gi])
		b.box_mm(wood, g + Vector3(-0.03, 0.0, -0.04), g + Vector3(0.03, 0.55, 0.04), Color("#3a2c24"))
	_furn(b, "wood", Vector3(3.6, GF, -4.4), Vector3(4.6, GF + 0.7, -3.5), Color("#a87a4f"))
	b.cylinder(_m("metal"), Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3(4.1, GF + 0.95, -3.85)), 0.28, 0.03, 0.4, 12, Color("#d4a63a"))
	_chandelier(b, Vector3(0, 3.0, 0), COTTAGE_CEIL)
	_plant(b, Vector3(-4.5, GF, -4.2), 1.1)
	_picture(b, Vector3(hw - T - 0.01, 2.2, -1.2), Vector3.LEFT, Vector2(1.0, 0.7), Color("#e6c3da"))
	_lights.append([Vector3(0, 3.0, 2.0), Color("#ffe2b8"), 0.9, 6.0])
	_lights.append([Vector3(0, 3.0, -2.2), Color("#ffe2b8"), 0.8, 6.0])


func _m(kind: String) -> Material:
	return Mats.get_mat(kind)


static func _hole(x0: float, x1: float, y0: float, y1: float, kind := "window") -> Dictionary:
	return {"x0": x0, "x1": x1, "y0": y0, "y1": y1, "kind": kind}


## Solid rectangles [x0, x1, y0, y1] of a wall spanning x0..x1, y0..y1 around the holes.
## Holes may be stacked above each other but must not overlap.
static func _rects(x0: float, x1: float, y0: float, y1: float, holes: Array) -> Array:
	var xs := [x0, x1]
	for h: Dictionary in holes:
		xs.append(h.x0)
		xs.append(h.x1)
	xs.sort()
	var out := []
	for i in xs.size() - 1:
		var a: float = xs[i]
		var c: float = xs[i + 1]
		if c - a < 0.001:
			continue
		var col := holes.filter(func(h: Dictionary) -> bool: return h.x0 <= a + 0.001 and h.x1 >= c - 0.001)
		col.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.y0 < q.y0)
		var y := y0
		for h: Dictionary in col:
			if h.y0 > y:
				out.append([a, c, y, h.y0])
			y = maxf(y, h.y1)
		if y < y1:
			out.append([a, c, y, y1])
	return out


## A wall across the house (in the XY plane) with openings. z_out is its outer face and
## facing (+1 north, -1 south) points outward. Exterior walls have siding outside and plaster
## inside; partitions are plaster on both sides (out_col on the z_out side).
func _cross_wall(b: MeshBuilder, z_out: float, facing: float, x0: float, x1: float, y0: float, y1: float,
		holes: Array, out_col: Color, in_col: Color, exterior := true, thick := T) -> void:
	var z_mid := z_out - facing * thick * 0.5
	var z_in := z_out - facing * thick
	var out_mat := _m("paint") if exterior else _m("plaster")
	for r in _rects(x0, x1, y0, y1, holes):
		b.box_mm(out_mat, Vector3(r[0], r[2], minf(z_out, z_mid)), Vector3(r[1], r[3], maxf(z_out, z_mid)), out_col)
		b.box_mm(_m("plaster"), Vector3(r[0], r[2], minf(z_mid, z_in)), Vector3(r[1], r[3], maxf(z_mid, z_in)), in_col)
		add_box("wall", Vector3((r[0] + r[1]) * 0.5, (r[2] + r[3]) * 0.5, (z_out + z_in) * 0.5), Vector3(r[1] - r[0], r[3] - r[2], thick))
	for h: Dictionary in holes:
		_opening(b, h, z_out, facing, thick, exterior)
		if exterior and h.kind in ["window", "glass"]:
			_sun_opening(h, z_out, facing)


## Frame, sill and casements (or door leaves, or a closed pane) for one opening.
func _opening(b: MeshBuilder, h: Dictionary, z_out: float, facing: float, thick: float, exterior: bool) -> void:
	var solid := _m("solid")
	var trim := Mats.TRIM
	var x0: float = h.x0
	var x1: float = h.x1
	var y0: float = h.y0
	var y1: float = h.y1
	var kind: String = h.kind
	var z_in := z_out - facing * thick
	var za := minf(z_out, z_in) - 0.03
	var zb := maxf(z_out, z_in) + 0.03
	var fw := 0.09
	var cx := (x0 + x1) * 0.5
	var cy := (y0 + y1) * 0.5
	for fx in [x0 - fw, x1]:
		b.box_mm(solid, Vector3(fx, y0, za), Vector3(fx + fw, y1 + fw, zb), trim)
	b.box_mm(solid, Vector3(x0 - fw, y1, za), Vector3(x1 + fw, y1 + fw, zb), trim)
	if kind in ["window", "glass", "hatch"]:
		b.box_mm(solid, Vector3(x0 - 0.15, y0 - 0.1, za - 0.06), Vector3(x1 + 0.15, y0, zb + 0.06), trim)
	match kind:
		"window":
			# Open windows are just frames (no swung casements) so the way through reads clearly.
			if exterior and y0 > 1.2:
				inst("flowerbox", Transform3D(Basis(Vector3.UP, 0.0 if facing > 0 else PI), Vector3(cx, y0 - 0.35, z_out + facing * 0.16)))
		"french":
			pass
		"glass":
			var zm := z_out - facing * thick * 0.5
			b.box_mm(_m("window_lit"), Vector3(x0, y0, zm - 0.02), Vector3(x1, y1, zm + 0.02), Color("#8fb8d6"))
			b.box_mm(solid, Vector3(cx - 0.03, y0, zm - 0.05), Vector3(cx + 0.03, y1, zm + 0.05), trim)
			b.box_mm(solid, Vector3(x0, cy - 0.03, zm - 0.05), Vector3(x1, cy + 0.03, zm + 0.05), trim)
			add_box("glass", Vector3(cx, cy, zm), Vector3(x1 - x0, y1 - y0, thick))
			if exterior:
				var basis := Basis(Vector3.UP, 0.0 if facing > 0 else PI) * Basis.from_scale(Vector3(1, (y1 - y0) / 1.4, 1))
				for sx in [x0 - 0.3, x1 + 0.3]:
					inst("shutter", Transform3D(basis, Vector3(sx, cy, z_out + facing * 0.05)), shutter_color)
		"door":
			if not exterior:
				# Inner doorways are left as open frames.
				return
			# Front door swung open into the room, flat against the wall beside the hinge.
			var w := x1 - x0 - 0.04
			var dir := Vector3(cos(1.7), 0, -facing * sin(1.7))
			var c := Vector3(x0 + 0.02, y0 + (y1 - y0 - 0.04) * 0.5, z_in) + dir * (w * 0.5)
			var basis := Basis(Vector3.UP, atan2(-dir.z, dir.x))
			var dc := door_color if exterior else Color("#f4f0e6")
			b.box(solid, Transform3D(basis, c), Vector3(w, y1 - y0 - 0.04, 0.05), dc)
			for py in [0.55, -0.35]:
				b.box(solid, Transform3D(basis, c + Vector3(0, py, 0)), Vector3(w * 0.7, 0.6, 0.065), dc.darkened(0.08))
			b.sphere(_m("metal"), c + dir * (w * 0.4) + Vector3(0, -0.1, 0) + basis.z * 0.05, Vector3(0.035, 0.035, 0.035), 3, 6, Color("#e0b24a"))
			if exterior:
				b.box_mm(_m("stone"), Vector3(x0 - 0.2, 0, z_out), Vector3(x1 + 0.2, y0, z_out + facing * 0.6), Color("#d6cdbd"))
		"hatch":
			b.box_mm(_m("wood"), Vector3(x0, y0 - 0.02, za), Vector3(x1, y0, zb), Color("#a87a4f"))


## Siding walls along both long sides (x = +-hw), full depth. Interiors get _side_plaster.
func _side_walls(b: MeshBuilder, y0: float, y1: float) -> void:
	for s in [-1.0, 1.0]:
		var xo: float = s * hw
		var xi: float = s * (hw - T)
		b.box_mm(_m("paint"), Vector3(minf(xo, xi), y0, -hd), Vector3(maxf(xo, xi), y1, hd), wall_color)
		add_box("wall", Vector3((xo + xi) * 0.5, (y0 + y1) * 0.5, 0), Vector3(T, y1 - y0, depth))


func _side_plaster(b: MeshBuilder, y0: float, y1: float, z0: float, z1: float, col: Color) -> void:
	for s in [-1.0, 1.0]:
		var xi: float = s * (hw - T)
		b.box_mm(_m("plaster"), Vector3(minf(xi, xi - s * 0.02), y0, z0), Vector3(maxf(xi, xi - s * 0.02), y1, z1), col)


## A closed lower block (plinth plus siding up to `top`) with its collider.
func _body_shell(b: MeshBuilder, top: float) -> void:
	_plinth(b)
	b.box_mm(_m("paint"), Vector3(-hw, GF, -hd), Vector3(hw, top, hd), wall_color, 63 - 8 - 4)
	add_box("wall", Vector3(0, top * 0.5, 0), Vector3(width, top, depth))


func _plinth(b: MeshBuilder) -> void:
	b.box_mm(_m("stone"), Vector3(-hw - 0.06, 0, -hd - 0.06), Vector3(hw + 0.06, GF, hd + 0.06), Color("#d6cdbd"), 63 - 8)


## Corner boards, a floor band and the eave frieze.
func _trims(b: MeshBuilder, eave: float) -> void:
	var solid := _m("solid")
	var trim := Mats.TRIM
	for cx in [-hw, hw]:
		for cz in [-hd, hd]:
			b.box_at(solid, Vector3(cx, (GF + eave) * 0.5, cz), Vector3(0.2, eave - GF, 0.2), trim)
	for f in [-1.0, 1.0]:
		var z: float = f * hd
		b.box_mm(solid, Vector3(-hw - 0.05, eave - 0.25, minf(z, z + f * 0.08)), Vector3(hw + 0.05, eave, maxf(z, z + f * 0.08)), trim)
		if eave > AF - 0.1:
			b.box_mm(solid, Vector3(-hw - 0.04, UF - 0.12, minf(z, z + f * 0.06)), Vector3(hw + 0.04, UF + 0.04, maxf(z, z + f * 0.06)), trim)
	for s in [-1.0, 1.0]:
		var x: float = s * hw
		b.box_mm(solid, Vector3(minf(x, x + s * 0.08), eave - 0.25, -hd - 0.05), Vector3(maxf(x, x + s * 0.08), eave, hd + 0.05), trim)


func _floor(b: MeshBuilder, y: float, z0: float, z1: float, col: Color) -> void:
	b.box_mm(_m("wood"), Vector3(-hw + T, y - 0.04, z0), Vector3(hw - T, y, z1), col, 4)
	add_box("floor", Vector3(0, y * 0.5, (z0 + z1) * 0.5), Vector3(width - T * 2.0, y, z1 - z0))


func _ceiling(b: MeshBuilder, y0: float, y1: float, z0: float, z1: float) -> void:
	b.box_mm(_m("plaster"), Vector3(-hw + T, y0, z0), Vector3(hw - T, y1, z1), Color("#fbf7ee"))
	add_box("ceiling", Vector3(0, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(width - T * 2.0, y1 - y0, z1 - z0))


## Gable roof with the ridge along Z (over the flight line), closed gable ends and round
## attic windows.
func _roof(b: MeshBuilder, eave: float, rise: float) -> void:
	var xf := Transform3D(Basis(), Vector3(0, eave, 0))
	b.gable_roof(_m("shingle"), xf, width, depth, rise, 0.4, 0.18, roof_color)
	b.gable_wall(_m("paint"), xf, width, rise, hd, 1.0, wall_color)
	b.gable_wall(_m("paint"), xf, width, rise, -hd, -1.0, wall_color)
	for s in [-1.0, 1.0]:
		var basis := Basis(Vector3.RIGHT, s * PI * 0.5)
		b.cylinder(_m("window_lit"), Transform3D(basis, Vector3(0, eave + rise * 0.4, s * (hd + 0.01))), 0.32, 0.32, 0.05, 10, Color("#3d5a78"))
		b.cylinder(_m("solid"), Transform3D(basis, Vector3(0, eave + rise * 0.4, s * hd)), 0.4, 0.4, 0.04, 10, Mats.TRIM)
	# Collision: the space between the gables plus the two roof slabs exactly as drawn.
	add_convex("wall", PackedVector3Array([
		Vector3(-hw, eave, -hd), Vector3(hw, eave, -hd), Vector3(-hw, eave, hd), Vector3(hw, eave, hd),
		Vector3(0, eave + rise, -hd), Vector3(0, eave + rise, hd)]))
	var o := 0.4
	var thick := 0.18
	var half := hw + o
	var angle := atan2(rise, hw)
	for s in [-1.0, 1.0]:
		var mid := Vector3(s * half * 0.5, eave + rise - half * 0.5 * tan(angle), 0.0)
		var rb := Basis(Vector3.FORWARD, s * angle)
		add_box_xf("wall", Transform3D(rb, mid + rb * Vector3(0, thick * 0.5, 0)), Vector3(half / cos(angle), thick, depth + o * 2.0))


## Roof over the attic, lined with boards inside; the slopes are the attic's colliders.
func _attic_roof(b: MeshBuilder, rise: float) -> void:
	var xf := Transform3D(Basis(), Vector3(0, AF, 0))
	b.gable_roof(_m("shingle"), xf, width, depth, rise, 0.4, 0.18, roof_color)
	var angle := atan2(rise, hw)
	var slope_len := hw / cos(angle)
	for s in [-1.0, 1.0]:
		var mid := Vector3(s * hw * 0.5, AF + rise * 0.5, 0.0)
		var basis := Basis(Vector3.FORWARD, s * angle)
		b.box(_m("wood"), Transform3D(basis, mid + basis * Vector3(0, -0.03, 0)), Vector3(slope_len, 0.06, depth - 0.1), Color("#e3cfa8"))
		add_box_xf("wall", Transform3D(basis, mid + basis * Vector3(0, 0.1, 0)), Vector3(slope_len + 0.4, 0.32, depth + 0.6))


## Half-width of an attic gable at height y.
func _gable_x(y: float, rise: float) -> float:
	return hw * (1.0 - (y - AF) / rise)


## One flat piece of a gable end (2D points counter-clockwise as seen from +Z), with siding
## outside, plaster inside and a convex collider through the wall thickness.
func _gable_piece(b: MeshBuilder, pts: Array, z_out: float, facing: float, in_col: Color) -> void:
	var outer := PackedVector3Array()
	var inner := PackedVector3Array()
	var hull := PackedVector3Array()
	var z_in := z_out - facing * T
	for p: Vector2 in pts:
		outer.append(Vector3(p.x, p.y, z_out))
		inner.append(Vector3(p.x, p.y, z_in))
		hull.append(Vector3(p.x, p.y, z_out))
		hull.append(Vector3(p.x, p.y, z_in))
	if facing < 0.0:
		outer.reverse()
	else:
		inner.reverse()
	b.poly(_m("paint"), outer, wall_color)
	b.poly(_m("plaster"), inner, in_col)
	add_convex("wall", hull)


## Batched window (with shutters) on an outer wall. face is the outward normal.
func _win(face: Vector3, along: float, y: float, shutters := true) -> void:
	var basis := Basis(Vector3.UP, atan2(face.x, face.z))
	var p := Vector3(along, y, face.z * (hd + 0.02)) if absf(face.z) > 0.5 else Vector3(face.x * (hw + 0.02), y, along)
	inst("window", Transform3D(basis, p))
	if shutters:
		inst("shutter", Transform3D(basis, p - basis.x * 0.76 + face * 0.04), shutter_color)
		inst("shutter", Transform3D(basis, p + basis.x * 0.76 + face * 0.04), shutter_color)


## Notes an outer window for the sunbeams; the floor under it is the storey's (or `floor`).
func _sun_opening(h: Dictionary, z_out: float, facing: float, floor := -1.0) -> void:
	var cy: float = (h.y0 + h.y1) * 0.5
	if floor < 0.0:
		floor = UF if cy > UF + 0.5 else GF
	sun_openings.append({"center": Vector3((h.x0 + h.x1) * 0.5, cy, z_out), "size": Vector2(h.x1 - h.x0, h.y1 - h.y0),
		"normal": Vector3(0, 0, facing), "floor": floor, "reach": depth - 0.6})


## A closed front door with steps (decoration only) on an outer wall.
func _front_door(b: MeshBuilder, face: Vector3, along: float) -> void:
	var solid := _m("solid")
	var z := face.z * hd
	b.box_mm(solid, Vector3(along - 0.55, GF, minf(z, z + face.z * 0.07)), Vector3(along + 0.55, GF + 2.2, maxf(z, z + face.z * 0.07)), door_color)
	b.box_mm(solid, Vector3(along - 0.72, GF, minf(z, z + face.z * 0.12)), Vector3(along + 0.72, GF + 2.4, maxf(z, z + face.z * 0.12)), Mats.TRIM, 63 - 16 - 32)
	b.box_mm(solid, Vector3(along - 0.8, GF + 2.4, minf(z, z + face.z * 0.16)), Vector3(along + 0.8, GF + 2.56, maxf(z, z + face.z * 0.16)), Mats.TRIM)
	b.sphere(_m("metal"), Vector3(along + 0.35, GF + 1.05, z + face.z * 0.1), Vector3(0.04, 0.04, 0.04), 3, 6, Color("#e0b24a"))
	b.box_mm(_m("stone"), Vector3(along - 0.8, 0, minf(z, z + face.z * 0.7)), Vector3(along + 0.8, GF, maxf(z, z + face.z * 0.7)), Color("#d6cdbd"))


# --- Furniture ---------------------------------------------------------------------------------

## A box of furniture with an optional collider ("" for none).
func _furn(b: MeshBuilder, mat_kind: String, mn: Vector3, mx: Vector3, col: Color, kind := "furniture") -> void:
	b.box_mm(_m(mat_kind), mn, mx, col)
	if kind != "":
		add_box(kind, (mn + mx) * 0.5, mx - mn)


func _rug(b: MeshBuilder, a: Vector2, c: Vector2, y: float, col: Color, border: Color) -> void:
	b.box_mm(_m("solid"), Vector3(a.x, y, a.y), Vector3(c.x, y + 0.015, c.y), border, 63 - 8)
	b.box_mm(_m("solid"), Vector3(a.x + 0.12, y, a.y + 0.12), Vector3(c.x - 0.12, y + 0.02, c.y - 0.12), col, 4)


## Bed with its head at the max-Z end. mn/mx give the footprint (y = floor).
func _bed(b: MeshBuilder, mn: Vector3, mx: Vector3, blanket: Color, frame_h: float) -> void:
	var solid := _m("solid")
	var y := mn.y
	_furn(b, "wood", Vector3(mn.x, y, mn.z), Vector3(mx.x, y + frame_h, mx.z - 0.1), Color("#a87a4f"))
	b.box_mm(_m("wood"), Vector3(mn.x, y, mx.z - 0.1), Vector3(mx.x, y + frame_h + 0.5, mx.z), Color("#8a6a52"))
	b.box_mm(solid, Vector3(mn.x + 0.04, y + frame_h, mn.z + 0.04), Vector3(mx.x - 0.04, y + frame_h + 0.18, mx.z - 0.14), Color("#fbf8f0"))
	b.box_mm(solid, Vector3(mn.x + 0.01, y + frame_h + 0.12, mn.z + 0.01), Vector3(mx.x - 0.01, y + frame_h + 0.22, mx.z - 0.75), blanket)
	b.box_mm(solid, Vector3(mn.x + 0.2, y + frame_h + 0.18, mx.z - 0.6), Vector3(mx.x - 0.2, y + frame_h + 0.32, mx.z - 0.2), Color("#ffffff"))


func _bunk_bed(b: MeshBuilder, mn: Vector3, mx: Vector3) -> void:
	var wood := _m("wood")
	var solid := _m("solid")
	var y := mn.y
	for px in [mn.x + 0.04, mx.x - 0.04]:
		for pz in [mn.z + 0.04, mx.z - 0.04]:
			b.box_mm(wood, Vector3(px - 0.05, y, pz - 0.05), Vector3(px + 0.05, y + 2.0, pz + 0.05), Color("#a87a4f"))
	for level in [[0.3, Color("#e8873a")], [1.45, Color("#3f7d4f")]]:
		var ly: float = y + level[0]
		b.box_mm(wood, Vector3(mn.x, ly, mn.z), Vector3(mx.x, ly + 0.14, mx.z), Color("#c9a27e"))
		b.box_mm(solid, Vector3(mn.x + 0.05, ly + 0.14, mn.z + 0.05), Vector3(mx.x - 0.05, ly + 0.3, mx.z - 0.05), Color("#fbf8f0"))
		b.box_mm(solid, Vector3(mn.x + 0.03, ly + 0.26, mn.z + 0.03), Vector3(mx.x - 0.03, ly + 0.34, mx.z - 0.7), level[1])
		b.box_mm(solid, Vector3(mn.x + 0.25, ly + 0.3, mx.z - 0.55), Vector3(mx.x - 0.25, ly + 0.42, mx.z - 0.15), Color("#ffffff"))
	b.box_mm(wood, Vector3(mn.x, y + 1.75, mn.z), Vector3(mx.x, y + 1.85, mn.z + 0.06), Color("#a87a4f"))
	for k in 5:
		b.box_mm(wood, Vector3(mx.x - 0.03, y + 0.35 * (k + 1), mx.z - 0.55), Vector3(mx.x + 0.03, y + 0.35 * (k + 1) + 0.04, mx.z - 0.05), Color("#c9a27e"))
	add_box("furniture", (Vector3(mn.x, y, mn.z) + Vector3(mx.x, y + 2.0, mx.z)) * 0.5, Vector3(mx.x - mn.x, 2.0, mx.z - mn.z))


## Bookshelf against a wall; normal points into the room (+-X or +-Z).
func _bookshelf(b: MeshBuilder, mn: Vector3, mx: Vector3, normal: Vector3) -> void:
	_furn(b, "wood", mn, mx, Color("#a87a4f"))
	var along_x := absf(normal.z) > 0.5
	var length := (mx.x - mn.x) if along_x else (mx.z - mn.z)
	var front: float
	if along_x:
		front = mx.z if normal.z > 0.0 else mn.z
	else:
		front = mx.x if normal.x > 0.0 else mn.x
	var shelves := int((mx.y - mn.y) / 0.45)
	for s in shelves:
		var y := mn.y + 0.06 + s * 0.45
		var t := 0.05
		while t < length - 0.12:
			var w := _rng.randf_range(0.05, 0.11)
			var h := _rng.randf_range(0.24, 0.37)
			var col := Mats.pick(_rng, Mats.PALETTE_HOUSES + Mats.DOOR_COLORS)
			var depth_in := normal * 0.2
			var p: Vector3
			var q: Vector3
			if along_x:
				p = Vector3(mn.x + t, y, front)
				q = Vector3(mn.x + t + w, y + h, front)
			else:
				p = Vector3(front, y, mn.z + t)
				q = Vector3(front, y + h, mn.z + t + w)
			_boxp(b, _m("solid"), p - depth_in, q + normal * 0.02, col)
			t += w + 0.012


func _boxp(b: MeshBuilder, mat: Material, p: Vector3, q: Vector3, col: Color) -> void:
	b.box_mm(mat, Vector3(minf(p.x, q.x), minf(p.y, q.y), minf(p.z, q.z)), Vector3(maxf(p.x, q.x), maxf(p.y, q.y), maxf(p.z, q.z)), col)


func _chair(b: MeshBuilder, at: Vector3, col: Color) -> void:
	var solid := _m("solid")
	b.box_mm(solid, at + Vector3(-0.2, 0.42, -0.2), at + Vector3(0.2, 0.47, 0.2), col)
	for lx in [-0.17, 0.17]:
		for lz in [-0.17, 0.17]:
			b.box_mm(_m("wood"), at + Vector3(lx - 0.02, 0, lz - 0.02), at + Vector3(lx + 0.02, 0.42, lz + 0.02), Color("#8a6a52"))
	b.box_mm(solid, at + Vector3(-0.2, 0.47, 0.16), at + Vector3(0.2, 0.9, 0.2), col)


## Armchair facing `facing` (+-X or +-Z).
func _armchair(b: MeshBuilder, at: Vector3, facing: Vector3, col: Color) -> void:
	var basis := Basis(Vector3.UP, atan2(facing.x, facing.z))
	var solid := _m("solid")
	var xf := Transform3D(basis, at)
	b.box(solid, xf * Transform3D(Basis(), Vector3(0, 0.25, 0)), Vector3(0.9, 0.5, 0.85), col)
	b.box(solid, xf * Transform3D(Basis(), Vector3(0, 0.75, -0.34)), Vector3(0.9, 0.55, 0.2), col)
	for s in [-1.0, 1.0]:
		b.box(solid, xf * Transform3D(Basis(), Vector3(s * 0.4, 0.62, 0.0)), Vector3(0.14, 0.3, 0.85), col.darkened(0.1))
	b.box(solid, xf * Transform3D(Basis(), Vector3(0, 0.53, 0.05)), Vector3(0.62, 0.08, 0.66), col.lightened(0.15))
	add_box("furniture", at + Vector3(0, 0.52, 0), Vector3(0.95, 1.04, 0.95))


## Sofa between mn and mx (y = floor), facing +X or -X with its back against the wall behind.
func _sofa(b: MeshBuilder, mn: Vector3, mx: Vector3, facing: Vector3, col: Color) -> void:
	var solid := _m("solid")
	var y := mn.y
	b.box_mm(solid, Vector3(mn.x, y, mn.z), Vector3(mx.x, y + 0.45, mx.z), col)
	var bx := mn.x if facing.x > 0.0 else mx.x - 0.22
	b.box_mm(solid, Vector3(bx, y + 0.45, mn.z), Vector3(bx + 0.22, y + 1.0, mx.z), col)
	for z in [mn.z, mx.z - 0.18]:
		b.box_mm(solid, Vector3(mn.x, y + 0.45, z), Vector3(mx.x, y + 0.7, z + 0.18), col.darkened(0.1))
	var c0 := bx + 0.22 if facing.x > 0.0 else mn.x + 0.05
	var c1 := mx.x - 0.05 if facing.x > 0.0 else bx
	for k in 3:
		var z0 := lerpf(mn.z + 0.2, mx.z - 0.2, k / 3.0)
		var z1 := lerpf(mn.z + 0.2, mx.z - 0.2, (k + 1) / 3.0) - 0.03
		b.box_mm(solid, Vector3(c0, y + 0.45, z0), Vector3(c1, y + 0.55, z1), col.lightened(0.12))
	add_box("furniture", (Vector3(mn.x, y, mn.z) + Vector3(mx.x, y + 1.0, mx.z)) * 0.5, Vector3(mx.x - mn.x, 1.0, mx.z - mn.z))


func _plant(b: MeshBuilder, at: Vector3, s: float) -> void:
	b.cylinder(_m("brick"), Transform3D(Basis(), at), 0.16 * s, 0.21 * s, 0.32 * s, 10, Color("#c46a4a"))
	var g := Color("#5f8f45").lerp(Color("#8ab45e"), _rng.randf())
	b.sphere(_m("foliage"), at + Vector3(0, 0.62 * s, 0), Vector3(0.3, 0.36, 0.3) * s, 4, 8, g)
	b.sphere(_m("foliage"), at + Vector3(0.1, 0.9 * s, 0.05), Vector3(0.2, 0.24, 0.2) * s, 3, 7, g.lightened(0.1))
	add_cylinder("furniture", at, 0.25 * s, 1.05 * s)


## Ceiling lamp hanging on a cord. Hitting the shade is a crash ("lamp").
func _pendant(b: MeshBuilder, at: Vector3, ceiling: float, col: Color, collide := true) -> void:
	b.cylinder(_m("metal"), Transform3D(Basis(), at + Vector3(0, 0.15, 0)), 0.012, 0.012, ceiling - at.y - 0.15, 4, Color("#4a4640"))
	b.cylinder(_m("solid"), Transform3D(Basis(), at - Vector3(0, 0.12, 0)), 0.3, 0.07, 0.28, 12, col)
	b.sphere(_m("glow"), at - Vector3(0, 0.1, 0), Vector3(0.08, 0.08, 0.08), 3, 6, Color("#fff1c9"))
	if collide:
		# The shade only (a short cone), not a ball around it.
		add_cylinder("lamp", at - Vector3(0, 0.12, 0), 0.29, 0.28)


func _chandelier(b: MeshBuilder, at: Vector3, ceiling: float) -> void:
	var metal := _m("metal")
	var gold := Color("#d4a63a")
	b.cylinder(metal, Transform3D(Basis(), at), 0.015, 0.015, ceiling - at.y, 4, gold)
	b.sphere(metal, at, Vector3(0.1, 0.14, 0.1), 3, 8, gold)
	for k in 6:
		var a := TAU * k / 6.0
		var tip := at + Vector3(cos(a) * 0.45, 0.05, sin(a) * 0.45)
		b.tube(metal, PackedVector3Array([at + Vector3(0, -0.06, 0), at + Vector3(cos(a) * 0.3, -0.12, sin(a) * 0.3), tip]), 0.015, 4, gold)
		b.cylinder(_m("solid"), Transform3D(Basis(), tip), 0.025, 0.025, 0.12, 6, Color("#fbf8f0"))
		b.sphere(_m("glow"), tip + Vector3(0, 0.17, 0), Vector3(0.03, 0.05, 0.03), 3, 5, Color("#ffd27a"))
	# The ring of arms and candles, not a ball around the whole fitting.
	add_cylinder("lamp", at - Vector3(0, 0.14, 0), 0.47, 0.42)


func _desk_lamp(b: MeshBuilder, at: Vector3) -> void:
	b.cylinder(_m("metal"), Transform3D(Basis(), at), 0.07, 0.07, 0.02, 8, Color("#2f6f8f"))
	b.tube(_m("metal"), PackedVector3Array([at, at + Vector3(0.05, 0.28, 0), at + Vector3(-0.04, 0.4, 0)]), 0.012, 4, Color("#2f6f8f"))
	b.cylinder(_m("solid"), Transform3D(Basis(), at + Vector3(-0.06, 0.32, 0)), 0.1, 0.04, 0.1, 8, Color("#2f6f8f"))
	b.sphere(_m("glow"), at + Vector3(-0.06, 0.33, 0), Vector3(0.035, 0.035, 0.035), 3, 5, Color("#fff1c9"))


func _floor_lamp(b: MeshBuilder, at: Vector3) -> void:
	b.cylinder(_m("metal"), Transform3D(Basis(), at), 0.15, 0.15, 0.03, 10, Color("#4a4640"))
	b.cylinder(_m("metal"), Transform3D(Basis(), at), 0.02, 0.02, 1.5, 5, Color("#4a4640"))
	b.cylinder(_m("cloth"), Transform3D(Basis(), at + Vector3(0, 1.38, 0)), 0.24, 0.16, 0.3, 12, Color("#f6e3b8"))
	b.sphere(_m("glow"), at + Vector3(0, 1.45, 0), Vector3(0.06, 0.06, 0.06), 3, 5, Color("#fff1c9"))
	add_cylinder("furniture", at, 0.24, 1.7)


func _radiator(b: MeshBuilder, cx: float, z: float, floor_y: float, half: float) -> void:
	var solid := _m("solid")
	var n := int(half * 10.0)
	for k in n:
		var fx := cx - half + (k + 0.5) * (half * 2.0 / n)
		b.box_mm(solid, Vector3(fx - 0.04, floor_y + 0.12, z - 0.06), Vector3(fx + 0.04, floor_y + 0.42, z + 0.06), Color("#f4f0e6"))
	b.box_mm(solid, Vector3(cx - half, floor_y + 0.08, z - 0.07), Vector3(cx + half, floor_y + 0.13, z + 0.07), Color("#e6e0d2"))


func _globe(b: MeshBuilder, at: Vector3) -> void:
	b.cylinder(_m("metal"), Transform3D(Basis(), at), 0.1, 0.04, 0.1, 8, Color("#c9a24a"))
	b.sphere(_m("solid"), at + Vector3(0, 0.3, 0), Vector3(0.18, 0.18, 0.18), 6, 10, Color("#5e9ac8"))
	b.sphere(_m("foliage"), at + Vector3(0.06, 0.34, -0.04), Vector3(0.1, 0.08, 0.09), 3, 6, Color("#7fae55"))


func _grandfather_clock(b: MeshBuilder, at: Vector3) -> void:
	var wood := _m("wood")
	var solid := _m("solid")
	_furn(b, "wood", at + Vector3(-0.3, 0, -0.25), at + Vector3(0.3, 2.1, 0.25), Color("#7a5236"))
	b.cylinder(solid, Transform3D(Basis(Vector3.BACK, PI * 0.5), at + Vector3(-0.31, 1.75, 0)), 0.18, 0.18, 0.02, 14, Color("#fbf7ea"))
	b.box_mm(_m("metal"), at + Vector3(-0.32, 0.6, -0.04), at + Vector3(-0.3, 1.3, 0.04), Color("#d4a63a"))
	b.box_mm(wood, at + Vector3(-0.35, 2.1, -0.3), at + Vector3(0.35, 2.2, 0.3), Color("#6b4a32"))


## Picture frame flat on a wall; normal points into the room.
func _picture(b: MeshBuilder, center: Vector3, normal: Vector3, size: Vector2, col: Color) -> void:
	var basis := Basis(Vector3.UP, atan2(normal.x, normal.z))
	var xf := Transform3D(basis, center)
	b.box(_m("wood"), xf * Transform3D(Basis(), Vector3(0, 0, 0.015)), Vector3(size.x + 0.1, size.y + 0.1, 0.03), Color("#8a6a52"))
	b.box(_m("solid"), xf * Transform3D(Basis(), Vector3(0, 0, 0.032)), Vector3(size.x, size.y, 0.01), col)
	b.box(_m("solid"), xf * Transform3D(Basis(), Vector3(0, -size.y * 0.15, 0.04)), Vector3(size.x * 0.6, size.y * 0.25, 0.005), col.darkened(0.25))


## Small folded paper plane lying flat (tilt 0) or hanging.
func _paper_plane(b: MeshBuilder, at: Vector3, yaw: float, tilt: float) -> void:
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	var nose := at + basis * Vector3(0, 0, -0.18)
	var l := at + basis * Vector3(-0.12, 0.02, 0.12)
	var r := at + basis * Vector3(0.12, 0.02, 0.12)
	var keel := at + basis * Vector3(0, -0.03, 0.12)
	var mat := _m("paper_plane")
	b.poly(mat, PackedVector3Array([nose, l, keel]), Color.WHITE)
	b.poly(mat, PackedVector3Array([nose, keel, r]), Color.WHITE)


## Fireplace on the south wall: brick chimney breast, glowing fire and a mantel.
func _fireplace(b: MeshBuilder, wall_z: float) -> void:
	var solid := _m("solid")
	var front := wall_z + 0.5
	b.box_mm(_m("brick"), Vector3(-1.3, GF, wall_z), Vector3(1.3, COTTAGE_CEIL, front), Color.WHITE)
	add_box("wall", Vector3(0, (GF + COTTAGE_CEIL) * 0.5, (wall_z + front) * 0.5), Vector3(2.6, COTTAGE_CEIL - GF, front - wall_z))
	b.box_mm(solid, Vector3(-0.6, GF, front - 0.02), Vector3(0.6, GF + 0.8, front + 0.01), Color("#2a2522"))
	b.box_mm(_m("stone"), Vector3(-1.0, GF, front), Vector3(1.0, GF + 0.06, front + 0.45), Color("#cfc6b6"))
	for k in 3:
		b.cylinder(_m("wood"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.35 + k * 0.05, GF + 0.1 + k * 0.06, front + 0.06 - k * 0.05)), 0.06, 0.06, 0.6, 6, Color("#6b4a32"))
	for k in 5:
		var fx := -0.3 + k * 0.15
		var fh := 0.22 + 0.12 * float((k * 7) % 3)
		b.sphere(_m("glow"), Vector3(fx, GF + 0.2 + fh * 0.5, front + 0.05), Vector3(0.09, fh * 0.5, 0.06), 3, 6, Color("#ff9a3d") if k % 2 == 0 else Color("#ffd25a"))
	b.box_mm(_m("wood"), Vector3(-1.5, GF + 1.05, front - 0.05), Vector3(1.5, GF + 1.15, front + 0.22), Color("#7a5236"))
	b.box_mm(solid, Vector3(-0.15, GF + 1.15, front - 0.02), Vector3(0.15, GF + 1.45, front + 0.12), Color("#e0b24a"))
	b.cylinder(solid, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, GF + 1.32, front + 0.12)), 0.1, 0.1, 0.01, 12, Color("#fbf7ea"))
	for cx in [-1.1, -0.85, 0.9]:
		b.cylinder(solid, Transform3D(Basis(), Vector3(cx, GF + 1.15, front + 0.08)), 0.03, 0.03, 0.2, 6, Color("#fbf3dc"))
		b.sphere(_m("glow"), Vector3(cx, GF + 1.39, front + 0.08), Vector3(0.015, 0.03, 0.015), 2, 4, Color("#ffd27a"))
	_picture(b, Vector3(0, 2.6, front + 0.005), Vector3.BACK, Vector2(1.1, 0.7), Color("#a9c9db"))
