class_name CityBuilder
extends TownBuilder
## City Rooftops (map 3): a grid of streets with blocks of flat-roofed buildings, water towers,
## rooftop gardens and billboards, Main Avenue down the middle and a little park with a fountain.
## Built procedurally like the other maps and sharing their sky, lighting and helpers. Buildings
## under any flight route are kept low enough not to block it (see _route_cap).

const WALLS := ["#f6cf94", "#ffe3a6", "#eeb086", "#a6d3dd", "#f9bb9c", "#c6dba2", "#ffeecb", "#f0a99a"]
const BRICK_TINTS := ["#ffffff", "#f3dccf", "#e9c8b6", "#f7e7da"]
const AWNINGS := ["#c8423b", "#2f6f8f", "#5f9a45", "#e0a43a", "#8a5aa8", "#e8546a"]

## Flight 1 (Rooftop Hop): the roof it launches from and the rooftop garden it lands on.
const START_LOT := Rect2(-23, 30, 15, 16)
const START_STOREYS := 9
const GARDEN_LOT := Rect2(8, -142, 15, 16)
const GARDEN_STOREYS := 4
## Flight 2 (Alley Run): the roof it dives off into the long alley at x = -72, and the alley
## itself (flight routes inside it don't lower the buildings either side: they are its walls).
const ALLEY_START_LOT := Rect2(-90, 51, 15, 15)
const ALLEY_START_STOREYS := 6
const ALLEY := Rect2(-75, -120, 6, 200)
## Flight 2 lands at the café on the corner where x = -48 meets z = -72.
const CAFE := Vector3(-48, 0.0, -70)
## Warm steam from a manhole where x = -96 meets z = -24 (Flight 2 climbs on it).
const MANHOLE := Vector3(-96, 0.0, -24)
## Flight 3 (Window Express): Skyline Tower to dive off, four apartments in a row along
## x = TUNNEL_X to fly through (two on the 1st floor, then two on the 2nd, climbed to on the
## speed), and the low rooftop terrace it lands on. Each apartment end wall has an open window
## and a closed (glass) one; the first two are on the left, the next two on the right (switch
## across the street while climbing), with hanging lamps just beside the line and a narrow
## bookshelf doorway (see CityBlock tunnels).
const TUNNEL_X := -34.5
const TUNNEL_W := 7.0
## Window offsets from the room centre: left and right.
const WL := -1.6
const WR := 1.6
const FORCED := {
	Rect2(-42, 98, 15, 16): {"storeys": 20, "roof": ["antenna"], "parapet": false, "brick": false, "wall": Color("#dfe6ea")},
	# Left windows (the right ones are shut).
	Rect2(-42, -46, 15, 16): {"storeys": 4, "tunnel": {"storey": 1, "in": WL, "closed_in": [WR], "out": WL, "closed_out": [WR]}},
	# Left again, past a hanging lamp just beside the line.
	Rect2(-42, -66, 15, 16): {"storeys": 4, "tunnel": {"storey": 1, "in": WL, "closed_in": [WR], "out": WL, "closed_out": [WR], "lamp": [WL + 1.25, 0.5]}},
	# A storey up and over to the right: through the bookshelf doorway.
	Rect2(-42, -94, 15, 16): {"storeys": 5, "tunnel": {"storey": 2, "in": WR, "closed_in": [WL], "out": WR, "closed_out": [WL], "divider": [0.6, WR]}},
	# Right again, past another lamp.
	Rect2(-42, -114, 15, 16): {"storeys": 5, "tunnel": {"storey": 2, "in": WR, "closed_in": [WL], "out": WR, "closed_out": [WL], "lamp": [WR - 1.25, 0.45]}},
	Rect2(-42, -142, 15, 16): {"storeys": 2, "roof": ["garden"], "parapet": false},
}
## Flight 4 (Knock, Knock): the roof it dives off into the east alley (x = 72), then the homes it
## flies through on its way down to the neighbours' party on a low roof. "home" is the CityHome
## layout filling the building's "hollow" storeys.
const HOMES := {
	Rect2(75, 51, 15, 15): {"storeys": 6, "parapet": false, "roof": ["hut"], "fire_face": 2, "brick": true, "wall": Color("#f3dccf")},
	Rect2(75, 3, 15, 15): {"storeys": 7, "brick": true, "wall": Color("#ffffff"), "roof": ["tank", "ac"], "home": "loft", "hollow": {"storey": 4, "floors": 2}},
	Rect2(75, -45, 15, 15): {"storeys": 6, "brick": false, "wall": Color("#cfe0e3"), "roof": ["billboard"], "home": "disco", "hollow": {"storey": 3, "floors": 2}},
	Rect2(54, -45, 15, 15): {"storeys": 5, "gf": 5.6, "brick": false, "wall": Color("#f3d7c4"), "roof": ["chimneys", "skylight"], "home": "bakery", "hollow": {"storey": 2, "floors": 1}},
	Rect2(54, -93, 15, 15): {"storeys": 4, "brick": false, "wall": Color("#e3e7d9"), "roof": ["garden"], "home": "plants", "hollow": {"storey": 1, "floors": 2}},
	Rect2(54, -114, 15, 15): {"storeys": 1, "parapet": false, "brick": true, "wall": Color("#f7e7da"), "roof": []},
}
## No buildings here: a basketball court on the corner Flight 4 swings round.
const COURT := Rect2(102, -18, 16, 36)
const PARTY_ROOF := Vector3(61.5, 3.6, -106.5)
## Steam rises from this manhole too: the plane rides it past the corner of x = 96.
const MANHOLE_2 := Vector3(99.5, 0.0, -11)
## The park: one whole block beside Main Avenue.
const PARK_BLOCK := Rect2(8, -66, 34, 36)

const NEIGHBOUR := preload("res://scenes/ambient/neighbour.gd")

var _lots_built := 0
var _homes: Array = []


func _init() -> void:
	map_id = "city"
	# environment, ground, 4 groups of blocks, park, streets, skyline (see build()).
	build_steps = 9


func build() -> void:
	if is_built:
		return
	Terrain.map = "city"
	rng.seed = SEED + 11
	_collect_keepouts()
	batcher = Batcher.new()
	batcher.name = "Instances"
	add_child(batcher)
	_environment()
	await _step_yield()
	_c_ground()
	await _step_yield()
	var rows := CityTerrain.blocks()
	for k in rows.size():
		_c_block(rows[k])
		if k % 6 == 5:
			await _step_yield()
	_c_park()
	_c_cafe()
	_c_east_alley()
	_c_court()
	_c_party()
	_window_beams = WindowBeams.create(_homes, _to_sun())
	add_child(_window_beams)
	await _step_yield()
	_c_streets()
	await _step_yield()
	_c_skyline()
	_clouds_build()
	await _step_yield()
	_sun_effects()
	_c_life()
	batcher.finalize()
	_on_quality(Settings.quality)
	build_progress = 1.0
	is_built = true
	built.emit()


func _ground(_x: float, _z: float) -> float:
	return 0.0


# --- Ground: asphalt, sidewalks and road markings ---------------------------------------------

func _c_ground() -> void:
	var b := MeshBuilder.new()
	var asphalt := Mats.get_mat("road")
	var paving := Mats.get_mat("paving")
	b.quad(asphalt, Vector3(-420, 0, 320), Vector3(420, 0, 320), Vector3(420, 0, -480), Vector3(-420, 0, -480), Color("#a9a29c"), 0.25)
	for r in CityTerrain.blocks():
		var g := r.grow(CityTerrain.SIDEWALK)
		b.box_mm(paving, Vector3(g.position.x, 0, g.position.y), Vector3(g.end.x, 0.15, g.end.y), Color("#ddd5c6"), 63 - 8)
		# A pale stone kerb round the block and a dark gutter along it.
		for e in [[g.position.x, g.position.y, g.end.x, g.position.y + 0.28], [g.position.x, g.end.y - 0.28, g.end.x, g.end.y],
				[g.position.x, g.position.y, g.position.x + 0.28, g.end.y], [g.end.x - 0.28, g.position.y, g.end.x, g.end.y]]:
			b.box_mm(Mats.get_mat("stone"), Vector3(e[0], 0.1, e[1]), Vector3(e[2], 0.17, e[3]), Color("#f4ecdc"), 4)
	# Dashed centre line and zebra crossings on Main Avenue.
	var paint := Mats.get_mat("solid")
	var z := 132.0
	while z > -276.0:
		var near_street := false
		for sz in CityTerrain.STREETS_Z:
			if absf(z - sz) < 8.0:
				near_street = true
		if not near_street:
			b.box_mm(paint, Vector3(-0.12, 0.01, z - 1.5), Vector3(0.12, 0.02, z + 1.5), Color("#f3ecd8"), 4)
		z -= 6.0
	for sz in CityTerrain.STREETS_Z:
		for i in 7:
			var x := -6.0 + i * 2.0
			b.box_mm(paint, Vector3(x - 0.45, 0.01, sz + 6.4), Vector3(x + 0.45, 0.02, sz + 9.0), Color("#f3ecd8"), 4)
	_street_paint(b, paint)
	var mi := b.build_instance("CityGround", false)
	add_child(mi)


## Paint and patches on the other streets: dashed middles, crossings at the busy corners, stop
## lines, parking bays, manhole covers and mended squares.
func _street_paint(b: MeshBuilder, paint: Material) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var white := Color("#f3ecd8")
	var metal := Mats.get_mat("metal")
	for sx: float in CityTerrain.STREETS_X:
		if sx == 0.0 or absf(sx) > 120.0:
			continue
		var z := 132.0
		while z > -276.0:
			if CityTerrain.STREETS_Z.all(func(sz: float) -> bool: return absf(z - sz) > 9.0):
				b.box_mm(paint, Vector3(sx - 0.08, 0.01, z - 1.1), Vector3(sx + 0.08, 0.02, z + 1.1), white, 4)
			z -= 4.8
	for sz: float in CityTerrain.STREETS_Z:
		var x := -138.0
		while x < 138.0:
			if CityTerrain.STREETS_X.all(func(sx: float) -> bool: return absf(x - sx) > 11.0):
				b.box_mm(paint, Vector3(x - 1.1, 0.01, sz - 0.08), Vector3(x + 1.1, 0.02, sz + 0.08), white, 4)
			x += 4.8
	for sx: float in [-96.0, -48.0, 48.0, 96.0]:
		for sz: float in CityTerrain.STREETS_Z:
			for i in 6:
				var px := sx - 3.25 + i * 1.3
				b.box_mm(paint, Vector3(px - 0.33, 0.01, sz + 6.3), Vector3(px + 0.33, 0.02, sz + 8.5), white, 4)
			b.box_mm(paint, Vector3(sx + 0.2, 0.01, sz + 9.1), Vector3(sx + 3.7, 0.02, sz + 9.45), white, 4)
	# Parking bays down both sides of Main Avenue.
	for side in [-1.0, 1.0]:
		var bz := 128.0
		while bz > -262.0:
			if CityTerrain.STREETS_Z.all(func(sz: float) -> bool: return absf(bz - sz) > 10.0):
				b.box_mm(paint, Vector3(minf(side * 5.2, side * 7.7), 0.01, bz - 0.05), Vector3(maxf(side * 5.2, side * 7.7), 0.02, bz + 0.05), white, 4)
			bz -= 5.6
	# Manhole covers and mended patches.
	for i in 90:
		var on_x := r.randf() < 0.6
		var p := Vector3(CityTerrain.STREETS_X[r.randi_range(1, 5)] + r.randf_range(-3.5, 3.5), 0.0, r.randf_range(-250.0, 125.0))
		if not on_x:
			p = Vector3(r.randf_range(-130.0, 130.0), 0.0, CityTerrain.STREETS_Z[r.randi_range(1, 7)] + r.randf_range(-3.5, 3.5))
		if i % 3 == 0:
			b.cylinder(metal, Transform3D(Basis(), p + Vector3(0, 0.004, 0)), 0.42, 0.42, 0.012, 14, Color("#6b6f74"))
			b.cylinder(metal, Transform3D(Basis(), p + Vector3(0, 0.016, 0)), 0.3, 0.3, 0.006, 14, Color("#8a8e92"))
		else:
			var w := r.randf_range(0.8, 2.4)
			var d := r.randf_range(0.8, 2.6)
			b.box_mm(Mats.get_mat("road"), p + Vector3(-w * 0.5, 0.0, -d * 0.5), p + Vector3(w * 0.5, 0.008, d * 0.5), Color("#8d8783") if r.randf() < 0.6 else Color("#c2bab2"), 4)


# --- Blocks and their buildings ---------------------------------------------------------------

func _c_block(r: Rect2) -> void:
	if r == PARK_BLOCK:
		return
	var a := CityTerrain.alley_width(r)
	var lw := (r.size.x - a) * 0.5
	var ld := (r.size.y - a) * 0.5
	var rects := [
		Rect2(r.position.x, r.position.y, lw, ld), Rect2(r.position.x + lw + a, r.position.y, lw, ld),
		Rect2(r.position.x, r.position.y + ld + a, lw, ld), Rect2(r.position.x + lw + a, r.position.y + ld + a, lw, ld),
	]
	var centre := Vector3(r.get_center().x, 0, r.get_center().y)
	var lots := []
	for wr: Rect2 in rects:
		var lot := _lot_for(wr, r)
		if lot.is_empty():
			continue
		lot.rect = Rect2(wr.position - Vector2(centre.x, centre.z), wr.size)
		if lot.has("tunnel"):
			lot.tunnel.x = TUNNEL_X - centre.x
		lots.append(lot)
	if lots.is_empty():
		return
	var blk := CityBlock.new()
	blk.name = "Block_%d_%d" % [int(centre.x), int(centre.z)]
	blk.batcher = batcher
	blk.lots = lots
	blk.position = centre
	add_child(blk)
	for lot: Dictionary in lots:
		if lot.has("home"):
			var h := CityHome.new()
			h.name = "Home_" + str(lot.home)
			h.batcher = batcher
			h.layout = lot.home
			h.seed_value = lot.seed
			h.brick = lot.brick
			h.wall_color = lot.wall
			h.floor_y = CityBlock.storey_floor(lot, lot.hollow.storey)
			h.room_h = int(lot.hollow.floors) * CityBlock.STOREY
			var rc: Vector2 = (lot.rect as Rect2).get_center()
			h.position = centre + Vector3(rc.x, 0, rc.y)
			add_child(h)
			_homes.append(h)


## A lot's building (or {} to leave the lot empty because a flight passes too low over it).
func _lot_for(wr: Rect2, block: Rect2) -> Dictionary:
	_lots_built += 1
	var seed_v := 1000 + _lots_built * 17
	var lot := {"seed": seed_v, "parapet": true, "shop": rng.randf() < 0.7,
		"awning": Color(AWNINGS[rng.randi() % AWNINGS.size()])}
	lot.brick = rng.randf() < 0.45
	lot.wall = Color(BRICK_TINTS[rng.randi() % BRICK_TINTS.size()]) if lot.brick else Color(WALLS[rng.randi() % WALLS.size()])
	var faces := []
	if is_equal_approx(wr.position.y, block.position.y):
		faces.append(0)
	if is_equal_approx(wr.end.y, block.end.y):
		faces.append(1)
	if is_equal_approx(wr.position.x, block.position.x):
		faces.append(2)
	if is_equal_approx(wr.end.x, block.end.x):
		faces.append(3)
	lot.street_faces = faces
	# Buildings a flight passes close to get proper windows; nothing sticks far out
	# over an alley or right beside the way through.
	lot.rich = _near_route(wr, 9.0)
	var strips := [Rect2(wr.position, Vector2(wr.size.x, 0.1)), Rect2(wr.position.x, wr.end.y, wr.size.x, 0.1),
		Rect2(wr.position, Vector2(0.1, wr.size.y)), Rect2(wr.end.x, wr.position.y, 0.1, wr.size.y)]
	lot.quiet_faces = [0, 1, 2, 3].filter(func(f: int) -> bool: return not f in faces or _near_route(strips[f], 6.0))
	if HOMES.has(wr):
		lot.merge(HOMES[wr], true)
		lot.quiet_faces = [0, 1, 2, 3]
		return lot
	if COURT.encloses(wr):
		return {}
	if wr == START_LOT:
		lot.quiet_faces = [0, 1, 2, 3]
		lot.storeys = START_STOREYS
		lot.parapet = false
		lot.roof = ["tank", "ac"]
		return lot
	if FORCED.has(wr):
		var f: Dictionary = FORCED[wr]
		lot.quiet_faces = [0, 1, 2, 3]
		for k in f:
			lot[k] = f[k]
		lot.roof = f.get("roof", [])
		if f.has("tunnel"):
			lot.tunnel = (f.tunnel as Dictionary).duplicate(true)
			lot.tunnel.w = TUNNEL_W
			lot.shop = false
		return lot
	if wr == ALLEY_START_LOT:
		lot.storeys = ALLEY_START_STOREYS
		lot.parapet = false
		lot.roof = ["tank"]
		lot.fire_face = 3
		return lot
	if wr == GARDEN_LOT:
		lot.storeys = GARDEN_STOREYS
		lot.parapet = false
		lot.roof = ["garden"]
		return lot
	# Taller toward downtown (the far end), with the odd tower.
	var downtown := clampf((-wr.get_center().y - 40.0) / 160.0, 0.0, 1.0)
	var storeys := rng.randi_range(3, 7) + int(downtown * 3.0)
	if rng.randf() < 0.12:
		storeys += rng.randi_range(3, 5)
	# The west blocks are Flight 2's alleys: tall enough to feel like a canyon.
	if block.get_center().x < -60.0 and block.get_center().x > -100.0:
		storeys = maxi(storeys, 4)
	var roof := []
	if rng.randf() < 0.4:
		roof.append("tank")
	if rng.randf() < 0.55:
		roof.append("hut")
	if rng.randf() < 0.6:
		roof.append("ac")
	if rng.randf() < 0.25:
		roof.append("skylight")
	if rng.randf() < 0.2:
		roof.append("chimneys")
	if storeys >= 8 and rng.randf() < 0.3:
		roof.append("billboard")
	elif rng.randf() < 0.2:
		roof.append("antenna")
	# Keep flights clear: the roof (and anything on it) stays below the route.
	var cap := _route_cap(wr)
	if cap < INF:
		var max_storeys := int(floor((cap - CityBlock.GROUND_FLOOR) / CityBlock.STOREY)) + 1
		if max_storeys < 1:
			return {}
		storeys = mini(storeys, max_storeys)
	lot.storeys = storeys
	var top := CityBlock.GROUND_FLOOR + (storeys - 1) * CityBlock.STOREY
	var tall := {"tank": 6.3, "billboard": 5.4, "antenna": 5.5, "hut": 2.7, "chimneys": 1.6, "ac": 1.0, "skylight": 0.6}
	var kept := []
	for f in roof:
		if top + float(tall[f]) <= cap:
			kept.append(f)
	lot.roof = kept
	# Somebody lives up there: decking, washing, pots, dishes, pigeons (their own dice, so the
	# buildings themselves stay as they were).
	lot.roof_life = cap - top > 3.2
	# Fire escapes on some of the walls lining the long alley.
	if is_equal_approx(wr.end.x, ALLEY.position.x) and rng.randf() < 0.6:
		lot.fire_face = 3
	elif is_equal_approx(wr.position.x, ALLEY.end.x) and rng.randf() < 0.6:
		lot.fire_face = 2
	return lot


func _near_route(wr: Rect2, dist: float) -> bool:
	var g := wr.grow(dist)
	for seg in _route_keepouts:
		if g.has_point(Vector2(seg[0].x, seg[0].z)) or g.has_point(Vector2(seg[1].x, seg[1].z)):
			return true
	return false


## The highest a roof may reach over this lot: 3.5 m under any flight route passing over it
## (INF when none does). Routes flying beside a building (down an alley or a street) leave it
## alone: it is the wall of that alley.
func _route_cap(wr: Rect2) -> float:
	var cap := INF
	var g := wr.grow(1.0)
	for seg in _route_keepouts:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var n := maxi(2, int(Vector2(b.x - a.x, b.z - a.z).length()))
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			if ALLEY.has_point(Vector2(p.x, p.z)) and p.y < 20.0:
				continue
			if g.has_point(Vector2(p.x, p.z)):
				cap = minf(cap, p.y - 3.5)
	for pad in _pad_keepouts:
		if ALLEY.has_point(Vector2(pad.x, pad.z)):
			continue
		if g.has_point(Vector2(pad.x, pad.z)):
			cap = minf(cap, pad.y - 3.5)
	return cap


# --- The café terrace at the end of the alley (Flight 2 lands here) ---------------------------

func _c_cafe() -> void:
	var cols := [["#c8423b", "#fbf6ea"], ["#2f6f8f", "#f7eedd"], ["#5f9a45", "#fbf6ea"]]
	for k in 3:
		var t: Node3D = CAFE_SCENE.instantiate()
		t.batcher = batcher
		t.umbrella_a = Color(cols[k][0])
		t.umbrella_b = Color(cols[k][1])
		t.position = CAFE + Vector3([-1.6, 1.6, -1.6][k], 0, -6.5 - k * 2.6)
		add_child(t)
	# A chalkboard sign by the wall, and the manhole cover the steam rises from.
	var b := MeshBuilder.new()
	for m in [MANHOLE, MANHOLE_2]:
		b.cylinder(Mats.get_mat("metal"), Transform3D(Basis(), m + Vector3(0, 0.005, 0)), 0.9, 0.9, 0.03, 16, Color("#4a4f55"))
		b.cylinder(Mats.get_mat("metal"), Transform3D(Basis(), m + Vector3(0, 0.035, 0)), 0.6, 0.6, 0.01, 16, Color("#3b3f46"))
	var s := CAFE + Vector3(2.4, 0, 2.5)
	b.box_mm(Mats.get_mat("wood"), s + Vector3(-0.35, 0, -0.05), s + Vector3(0.35, 1.0, 0.05), Color("#7a5a40"))
	b.box_mm(Mats.get_mat("solid"), s + Vector3(-0.3, 0.35, -0.07), s + Vector3(0.3, 0.95, -0.05), Color("#2f3a36"))
	add_child(b.build_instance("CafeSign", false))


# --- The east alley, the streets beside it and the rooftop party (Flight 4) --------------------

## Everything that collects in a city alley: bins, crates, back doors with a lamp over them,
## posters, puddles and cables; and parked cars and café tables along the streets it opens onto.
func _c_east_alley() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 404
	var b := MeshBuilder.new()
	var metal := Mats.get_mat("metal")
	var solid := Mats.get_mat("solid")
	var wood := Mats.get_mat("wood")
	for z_mid in [58.5, 37.5, 10.5, -10.5, -37.5, -58.5, -85.5]:
		for side in [-1.0, 1.0]:
			var wall: float = 72.0 + side * 3.0
			var inw: float = -side
			# A back door with a step and a lamp over it.
			var dz: float = z_mid + r.randf_range(-4.5, 4.5)
			var col := Color(["#2f6f8f", "#7a4a3a", "#3f7d4f", "#8a5aa8"][r.randi() % 4])
			_wall_box(b, solid, wall, inw, 0.0, 0.07, 0.15, 2.3, dz, 1.0, col)
			_wall_box(b, solid, wall, inw, 0.0, 0.1, 2.3, 2.42, dz, 1.2, Color("#e9dfcc"))
			_wall_box(b, Mats.get_mat("stone"), wall, inw, 0.0, 0.6, 0.0, 0.16, dz, 1.3, Color("#cfc6b6"))
			_wall_box(b, metal, wall, inw, 0.0, 0.35, 2.75, 2.8, dz, 0.06, Color("#3b3f46"))
			b.sphere(Mats.get_mat("glow"), Vector3(wall + inw * 0.36, 2.66, dz), Vector3(0.11, 0.13, 0.11), 4, 8, Color("#ffdf9a"))
			# Bins, crates or bags by the wall.
			var bz: float = z_mid + (3.6 if dz < z_mid else -3.6)
			match r.randi() % 3:
				0:
					_wall_box(b, metal, wall, inw, 0.1, 1.1, 0.15, 1.15, bz, 1.9, Color("#4f7f6a"))
					_wall_box(b, metal, wall, inw, 0.05, 1.15, 1.15, 1.23, bz, 2.0, Color("#3d6655"))
					_static_box("wall", Vector3(wall + inw * 0.6, 0.6, bz), Vector3(1.1, 1.2, 2.0))
				1:
					for k in 4:
						var y0 := 0.15 + (0.5 if k == 3 else 0.0)
						_wall_box(b, wood, wall, inw, 0.15, 0.7, y0, y0 + 0.48, bz + (k % 3 - 1) * 0.62, 0.55, Color("#c9a27e") if k % 2 == 0 else Color("#b98a5e"))
				_:
					for k in 4:
						b.sphere(solid, Vector3(wall + inw * r.randf_range(0.4, 0.8), 0.45, bz + (k - 1.5) * 0.55), Vector3(0.34, 0.36, 0.34), 5, 8, Color("#3d4350") if k % 2 == 0 else Color("#55606f"))
			# A row of peeling posters.
			for k in 3:
				if r.randf() < 0.7:
					var pc := Color(["#f2c14e", "#e8546a", "#6fb4e8", "#7fd08c", "#f28a3c"][r.randi() % 5])
					var pz: float = z_mid + (k - 1) * 0.85 + (dz - z_mid) * -0.2
					if absf(pz - dz) > 1.1:
						_wall_box(b, solid, wall, inw, 0.0, 0.02, 1.1, 2.1, pz, 0.7, pc)
						_wall_box(b, solid, wall, inw, 0.0, 0.03, 1.5, 1.9, pz, 0.4, Color("#fbf6ea"))
		# Cables slung across, well above the way through.
		for k in 2:
			var cz: float = z_mid + r.randf_range(-6.0, 6.0)
			var cy := r.randf_range(21.0, 22.5) if z_mid > 20.0 else r.randf_range(15.2, 16.5)
			if absf(z_mid) < 30.0 or z_mid < -50.0:
				cy = r.randf_range(9.0, 11.0)
			var pts := PackedVector3Array()
			for i in 9:
				var t := i / 8.0
				pts.append(Vector3(lerpf(69.0, 75.0, t), cy - 1.6 * t * (1.0 - t), cz + t * 1.5))
			b.tube(Mats.get_mat("rope"), pts, 0.018, 3, Color("#3b3f46"))
	# Puddles shining on the paving.
	for p in [Vector3(71.2, 0.155, 40.0), Vector3(72.8, 0.155, 56.0), Vector3(71.6, 0.155, -34.0), Vector3(73.0, 0.155, -55.0)]:
		b.cylinder(Mats.get_mat("glass"), Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.7)), p), 0.75, 0.75, 0.006, 16, Color("#7f9fb8"))
	add_child(b.build_instance("EastAlley", false))
	# Parked cars and café tables.
	var cols := ["#c8423b", "#a9c9db", "#f2d58f", "#6d8fd6", "#b9d6a8", "#f5f0e5"]
	var i := 0
	for spot in [[93.4, 8.0], [93.4, -38.0], [93.4, -52.0], [98.9, 40.0], [93.4, 44.0], [51.2, -34.0], [51.2, -53.0], [51.2, -60.0], [44.8, -34.0], [51.2, 10.0], [44.8, 4.0], [51.2, -86.0], [44.8, -98.0]]:
		var c: Node3D = CAR_SCENE.instantiate()
		c.batcher = batcher
		c.body_color = Color(cols[i % cols.size()])
		c.position = Vector3(spot[0], 0.02, spot[1])
		c.rotation.y = 0.0 if spot[0] in [51.2, 98.9] else PI
		add_child(c)
		i += 1
	for spot in [[91.2, 13.0], [91.2, 1.5], [91.2, -32.0], [52.9, -41.0], [52.9, -46.5], [52.9, -90.0]]:
		var t: Node3D = CAFE_SCENE.instantiate()
		t.batcher = batcher
		t.umbrella_a = Color(AWNINGS[i % AWNINGS.size()])
		t.umbrella_b = Color("#fbf6ea")
		t.position = Vector3(spot[0], 0.15, spot[1])
		add_child(t)
		i += 1


## A box standing off a wall along the alley: d0..d1 out from it, y0..y1 up, `w` long at `z`.
func _wall_box(b: MeshBuilder, mat: Material, wall: float, inw: float, d0: float, d1: float, y0: float, y1: float, z: float, w: float, col: Color) -> void:
	var xa := wall + inw * d0
	var xb := wall + inw * d1
	b.box_mm(mat, Vector3(minf(xa, xb), y0, z - w * 0.5), Vector3(maxf(xa, xb), y1, z + w * 0.5), col)


## A street basketball court: painted asphalt, two hoops, benches and a chain-link fence along the
## back, under a mural of a paper plane.
func _c_court() -> void:
	var b := MeshBuilder.new()
	var solid := Mats.get_mat("solid")
	var metal := Mats.get_mat("metal")
	var r := COURT
	var y := 0.15
	var c := Vector3(r.get_center().x, y, r.get_center().y)
	b.box_mm(Mats.get_mat("asphalt"), Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y + 0.02, r.end.y), Color("#7fb0a0"), 4)
	b.box_mm(solid, Vector3(c.x - 5.6, y, c.z - 11.0), Vector3(c.x + 5.6, y + 0.03, c.z + 11.0), Color("#3f7f93"), 4)
	for e in [-1.0, 1.0]:
		b.box_mm(solid, Vector3(c.x - 1.8, y, minf(c.z + e * 11.0, c.z + e * 6.6)), Vector3(c.x + 1.8, y + 0.036, maxf(c.z + e * 11.0, c.z + e * 6.6)), Color("#e8774a"), 4)
	# Lines: round the court, across the middle, the keys and the centre circle.
	var white := Color("#fbf6ea")
	var lines := [[-5.6, -11.0, 5.6, -10.9], [-5.6, 10.9, 5.6, 11.0], [-5.6, -11.0, -5.5, 11.0], [5.5, -11.0, 5.6, 11.0], [-5.6, -0.05, 5.6, 0.05],
		[-1.85, -11.0, -1.75, -6.6], [1.75, -11.0, 1.85, -6.6], [-1.85, -6.65, 1.85, -6.55], [-1.85, 6.6, -1.75, 11.0], [1.75, 6.6, 1.85, 11.0], [-1.85, 6.55, 1.85, 6.65]]
	for l in lines:
		b.box_mm(solid, Vector3(c.x + l[0], y, c.z + l[1]), Vector3(c.x + l[2], y + 0.045, c.z + l[3]), white, 4)
	for circle in [[0.0, 1.8, 0.0, TAU], [-6.6, 1.8, 0.0, PI], [6.6, 1.8, PI, TAU]]:
		for k in 20:
			var a0: float = lerpf(circle[2], circle[3], k / 20.0)
			var a1: float = lerpf(circle[2], circle[3], (k + 1) / 20.0)
			var z0: float = c.z + circle[0]
			var ri: float = circle[1] - 0.05
			var ro: float = circle[1] + 0.05
			b.quad(solid, Vector3(c.x + cos(a0) * ri, y + 0.046, z0 + sin(a0) * ri), Vector3(c.x + cos(a1) * ri, y + 0.046, z0 + sin(a1) * ri),
				Vector3(c.x + cos(a1) * ro, y + 0.046, z0 + sin(a1) * ro), Vector3(c.x + cos(a0) * ro, y + 0.046, z0 + sin(a0) * ro), white)
	# The hoops.
	for e in [-1.0, 1.0]:
		var p := Vector3(c.x, y, c.z + e * 11.6)
		b.cylinder(metal, Transform3D(Basis(), p), 0.09, 0.09, 3.6, 8, Color("#4f5560"))
		b.box_mm(metal, Vector3(p.x - 0.05, 3.2, minf(p.z, p.z - e * 1.0)), Vector3(p.x + 0.05, 3.3, maxf(p.z, p.z - e * 1.0)), Color("#4f5560"))
		b.box_at(solid, Vector3(p.x, 3.55, p.z - e * 1.02), Vector3(1.8, 1.1, 0.05), white)
		for s in [-1.0, 1.0]:
			b.box_at(solid, Vector3(p.x + s * 0.28, 3.4, p.z - e * 1.06), Vector3(0.05, 0.45, 0.02), Color("#c8423b"))
		b.box_at(solid, Vector3(p.x, 3.62, p.z - e * 1.06), Vector3(0.61, 0.05, 0.02), Color("#c8423b"))
		var rim := PackedVector3Array()
		for k in 15:
			var a := TAU * k / 14.0
			rim.append(Vector3(p.x + cos(a) * 0.23, 3.2, p.z - e * 1.32 + sin(a) * 0.23))
		b.tube(metal, rim, 0.015, 5, Color("#e8774a"))
		for k in 8:
			var a := TAU * k / 8.0
			b.tube(Mats.get_mat("rope"), PackedVector3Array([Vector3(p.x + cos(a) * 0.23, 3.2, p.z - e * 1.32 + sin(a) * 0.23), Vector3(p.x + cos(a + 0.4) * 0.13, 2.8, p.z - e * 1.32 + sin(a + 0.4) * 0.13)]), 0.008, 3, white)
		_static_cyl("post", p, 0.12, 4.0)
		_static_box("post", Vector3(p.x, 3.55, p.z - e * 1.02), Vector3(1.8, 1.1, 0.12))
	for p in [Vector3(2.3, 0.14, 3.2), Vector3(-6.6, 0.14, -4.0)]:
		b.sphere(solid, c + p, Vector3.ONE * 0.14, 6, 10, Color("#e8774a"))
	for k in 3:
		batcher.add("bench", Transform3D(Basis(Vector3.UP, -PI * 0.5), c + Vector3(7.2, 0, -6.0 + k * 6.0)))
	# Chain-link along the back: posts, rails and a light mesh.
	var fx := r.end.x - 0.15
	for k in 13:
		b.cylinder(metal, Transform3D(Basis(), Vector3(fx, y, r.position.y + 0.2 + k * 2.96)), 0.04, 0.04, 3.0, 6, Color("#8b9297"))
	for yy in [0.2, 1.6, 3.1]:
		b.box_mm(metal, Vector3(fx - 0.02, yy, r.position.y), Vector3(fx + 0.02, yy + 0.04, r.end.y), Color("#8b9297"))
	for k in 60:
		var z := r.position.y + k * 0.6
		for d in [-1.0, 1.0]:
			b.tube(metal, PackedVector3Array([Vector3(fx, 0.2, z), Vector3(fx, 3.1, clampf(z + d * 2.9, r.position.y, r.end.y))]), 0.006, 3, Color("#b5bbbf"))
	_static_box("wall", Vector3(fx, 1.65, c.z), Vector3(0.1, 3.1, r.size.y))
	# The mural on the wall behind.
	var mx := 122.0 - 0.04
	b.box_mm(solid, Vector3(mx - 0.02, 3.8, c.z + 3.6), Vector3(mx, 9.6, c.z + 16.4), Color("#8fc7e8"))
	b.cylinder(solid, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(mx - 0.01, 8.0, c.z + 6.0)), 1.0, 1.0, 0.03, 24, Color("#f2c14e"))
	var mm := func(u: float, v: float) -> Vector3: return Vector3(mx - 0.07, v, c.z + u)
	b.poly(solid, PackedVector3Array([mm.call(11.2, 6.2), mm.call(14.6, 8.6), mm.call(5.0, 6.9)]), Color("#e8546a"))
	b.poly(solid, PackedVector3Array([mm.call(10.2, 4.4), mm.call(11.2, 6.2), mm.call(5.0, 6.9)]), Color("#b83a50"))
	for k in 3:
		b.box_mm(solid, Vector3(mx - 0.05, 5.0 + k * 1.1, c.z + 13.2 + k * 0.6), Vector3(mx - 0.03, 5.12 + k * 1.1, c.z + 15.6), Color("#fbf6ea"))
	add_child(b.build_instance("Court", true))


## The neighbours' rooftop party: a decked roof with a long table and a big cake, festoon lights,
## planters and the four neighbours whose homes the plane flew through, cheering it in.
func _c_party() -> void:
	var b := MeshBuilder.new()
	var wood := Mats.get_mat("wood")
	var solid := Mats.get_mat("solid")
	var metal := Mats.get_mat("metal")
	var o := PARTY_ROOF
	# Decking, boards running north-south.
	for k in 24:
		var x0 := o.x - 7.2 + k * 0.6
		b.box_mm(wood, Vector3(x0 + 0.015, o.y + 0.03, o.z - 7.2), Vector3(x0 + 0.585, o.y + 0.07, o.z + 7.2), Color("#c9a27e") if k % 2 == 0 else Color("#bf9670"), 63 - 8)
	# A railing on three sides (the plane comes in over the open south edge).
	for seg in [[-7.35, -7.35, -7.35, 7.35], [7.35, -7.35, 7.35, 7.35], [-7.35, -7.35, 7.35, -7.35]]:
		var p0 := o + Vector3(seg[0], 0, seg[1])
		var p1 := o + Vector3(seg[2], 0, seg[3])
		for y in [0.5, 0.95]:
			b.tube(metal, PackedVector3Array([p0 + Vector3(0, y, 0), p1 + Vector3(0, y, 0)]), 0.025, 5, Color("#3b3f46"))
		for k in 11:
			var p := p0.lerp(p1, k / 10.0)
			b.cylinder(metal, Transform3D(Basis(), p), 0.025, 0.025, 0.95, 5, Color("#3b3f46"))
		_static_box("wall", (p0 + p1) * 0.5 + Vector3(0, 0.5, 0), Vector3(maxf(0.1, absf(p1.x - p0.x)), 1.0, maxf(0.1, absf(p1.z - p0.z))))
	# The long table, its cloth, the cake and the plates.
	var t := o + Vector3(-3.6, 0.07, -1.5)
	b.box_mm(wood, t + Vector3(-0.6, 0.72, -2.6), t + Vector3(0.6, 0.78, 2.6), Color("#a87a4f"))
	b.box_mm(Mats.get_mat("blanket"), t + Vector3(-0.64, 0.5, -2.2), t + Vector3(0.64, 0.79, 2.2), Color("#ffffff"), 63 - 8)
	for lz in [-2.4, 2.4]:
		for lx in [-0.5, 0.5]:
			b.box_mm(wood, t + Vector3(lx - 0.05, 0, lz - 0.05), t + Vector3(lx + 0.05, 0.72, lz + 0.05), Color("#8a6a52"))
	var tiers := [[0.5, 0.0, "#ffb3cf"], [0.36, 0.3, "#fff8ea"], [0.22, 0.58, "#ffb3cf"]]
	for tier in tiers:
		var ty: float = 0.8 + tier[1]
		b.cylinder(solid, Transform3D(Basis(), t + Vector3(0, ty, 0)), tier[0], tier[0], 0.3, 22, Color(tier[2]))
		for k in 12:
			var a := TAU * k / 12.0
			b.sphere(solid, t + Vector3(cos(a) * tier[0] * 0.93, ty + 0.31, sin(a) * tier[0] * 0.93), Vector3.ONE * 0.045, 3, 6, Color("#e8546a") if k % 2 == 0 else Color("#fffdf6"))
	for k in 5:
		var a := TAU * k / 5.0
		var cp := t + Vector3(cos(a) * 0.13, 1.68, sin(a) * 0.13)
		b.cylinder(solid, Transform3D(Basis(), cp), 0.018, 0.018, 0.18, 6, Color("#6fb4e8"))
		b.sphere(Mats.get_mat("glow"), cp + Vector3(0, 0.22, 0), Vector3(0.025, 0.045, 0.025), 3, 6, Color("#ffd27a"))
	for k in 6:
		var pz := -1.9 + (k % 3) * 1.9
		if absf(pz) < 0.5:
			continue
		var p := t + Vector3(-0.38 if k < 3 else 0.38, 0.8, pz)
		b.cylinder(solid, Transform3D(Basis(), p), 0.15, 0.16, 0.015, 14, Color("#fbf8f0"))
		b.cylinder(Mats.get_mat("glass"), Transform3D(Basis(), p + Vector3(0, 0, 0.28)), 0.04, 0.05, 0.14, 8, Color("#f2b64a"))
	_static_box("furniture", t + Vector3(0, 0.4, 0), Vector3(1.3, 0.8, 5.2))
	_static_cyl("furniture", t + Vector3(0, 0.8, 0), 0.5, 0.9)
	# Stools, two deckchairs and planters of flowers.
	for k in 4:
		var p := t + Vector3(-1.1 if k < 2 else 1.1, 0, -1.4 if k % 2 == 0 else 1.6)
		b.cylinder(wood, Transform3D(Basis(), p), 0.16, 0.2, 0.46, 10, Color(AWNINGS[k]))
	for k in 7:
		var p := o + Vector3(-6.7, 0.07, -6.0 + k * 1.9)
		b.box_mm(wood, p + Vector3(-0.35, 0, -0.7), p + Vector3(0.35, 0.5, 0.7), Color("#8a6a52"))
		b.sphere(Mats.get_mat("foliage"), p + Vector3(0, 0.62, 0), Vector3(0.38, 0.32, 0.7), 4, 9, Color(GREENS[k % 5]))
		for f in 5:
			b.sphere(Mats.get_mat("foliage"), p + Vector3(rng.randf_range(-0.25, 0.25), 0.92, -0.5 + f * 0.25), Vector3.ONE * 0.07, 3, 6, Mats.pick(rng, Mats.FLOWER_COLORS))
	for side in [0.0, 1.0]:
		var xf := Transform3D(Basis(Vector3.UP, 0.5), o + Vector3(-4.6 + side * 1.2, 0.07, 4.6 - side * 0.6))
		b.box(wood, xf * Transform3D(Basis(), Vector3(0, 0.35, 0.15)), Vector3(0.6, 0.05, 0.9), Color("#d9b07a"))
		b.box(Mats.get_mat("cloth"), xf * Transform3D(Basis(Vector3.RIGHT, 0.95), Vector3(0, 0.62, -0.45)), Vector3(0.56, 0.04, 1.0), Color("#e8546a") if side < 0.5 else Color("#6fb4e8"))
	# Festoon lights on tall poles round the west and north sides, off the way in.
	var poles := [o + Vector3(-7.0, 0, 6.8), o + Vector3(-7.0, 0, -7.0), o + Vector3(0.0, 0, -7.0), o + Vector3(7.0, 0, -7.0)]
	for p: Vector3 in poles:
		b.cylinder(metal, Transform3D(Basis(), p), 0.05, 0.05, 3.4, 6, Color("#3b3f46"))
		_static_cyl("post", p, 0.06, 3.4)
	for k in 3:
		var pa: Vector3 = poles[k] + Vector3(0, 3.35, 0)
		var pb: Vector3 = poles[k + 1] + Vector3(0, 3.35, 0)
		var pts := PackedVector3Array()
		for j in 17:
			var u := j / 16.0
			var q := pa.lerp(pb, u) - Vector3(0, 2.4 * u * (1.0 - u), 0)
			pts.append(q)
			if j > 0 and j < 16:
				b.sphere(Mats.get_mat("glow"), q - Vector3(0, 0.1, 0), Vector3(0.07, 0.09, 0.07), 3, 7, Color(["#ffdf9a", "#ff9ab8", "#a8e0ff", "#b8f0c0"][j % 4]))
		b.tube(Mats.get_mat("rope"), pts, 0.012, 3, Color("#3b3f46"))
	# A painted banner along the north railing.
	b.box_mm(Mats.get_mat("cloth"), o + Vector3(0.2, 1.15, -7.12), o + Vector3(6.6, 2.15, -7.08), Color("#fbf6ea"))
	for k in 2:
		b.box_mm(Mats.get_mat("cloth"), o + Vector3(0.2, 1.15 + k * 0.94, -7.07), o + Vector3(6.6, 1.21 + k * 0.94, -7.06), Color("#e8546a"))
	add_child(b.build_instance("RooftopParty", true))
	var l := Label3D.new()
	l.text = "COME IN!"
	l.font = UIKit.display_font()
	l.font_size = 130
	l.pixel_size = 0.006
	l.modulate = Color("#c8423b")
	l.outline_size = 0
	l.double_sided = false
	l.position = o + Vector3(3.4, 1.62, -7.04)
	add_child(l)
	var who := [["artist", Vector3(-0.9, 0.07, -5.4), "#f2e6cf", 0.1], ["", Vector3(0.5, 0.07, -6.0), "#c46ad9", 0.3], ["baker", Vector3(-1.6, 0.07, -3.6), "#6fb4e8", 0.52], ["gardener", Vector3(-1.4, 0.07, 2.2), "#e0a43a", 0.74]]
	for w in who:
		var n := Node3D.new()
		n.set_script(NEIGHBOUR)
		n.outfit = w[0]
		n.shirt_color = Color(w[2])
		n.phase = w[3]
		n.position = o + w[1]
		var to_pad := Vector3(64.8, 0, -104.5) - n.position
		n.rotation.y = atan2(-to_pad.x, -to_pad.z)
		add_child(n)


# --- The park ---------------------------------------------------------------------------------

func _c_park() -> void:
	var r := PARK_BLOCK
	var b := MeshBuilder.new()
	b.box_mm(Mats.get_mat("grass"), Vector3(r.position.x, 0.15, r.position.y), Vector3(r.end.x, 0.2, r.end.y), Color("#b5d08a"), 4)
	var c := Vector3(r.get_center().x, 0.2, r.get_center().y)
	# Paths crossing at the fountain.
	var paving := Mats.get_mat("paving")
	b.box_mm(paving, Vector3(r.position.x, 0.2, c.z - 1.5), Vector3(r.end.x, 0.23, c.z + 1.5), Color("#e6dccb"), 4)
	b.box_mm(paving, Vector3(c.x - 1.5, 0.2, r.position.y), Vector3(c.x + 1.5, 0.23, r.end.y), Color("#e6dccb"), 4)
	add_child(b.build_instance("Park", false))
	var f: Node3D = FOUNTAIN_SCENE.instantiate()
	f.batcher = batcher
	f.position = c
	add_child(f)
	_static_cyl("wall", c, 3.4, 1.0)
	for i in 18:
		var p := Vector3(rng.randf_range(r.position.x + 3.0, r.end.x - 3.0), 0.2, rng.randf_range(r.position.y + 3.0, r.end.y - 3.0))
		if absf(p.x - c.x) < 4.0 or absf(p.z - c.z) < 4.0:
			continue
		_try_tree(p, rng.randf_range(0.85, 1.2), rng.randf() < 0.35)
	for k in 4:
		var bp := c + Vector3([-7.0, 7.0, 0.0, 0.0][k], 0.0, [0.0, 0.0, -7.0, 7.0][k])
		batcher.add("bench", Transform3D(Basis(Vector3.UP, [PI * 0.5, -PI * 0.5, 0.0, PI][k]), bp + Vector3(0, 0.0, 2.6 if k < 2 else 0.0) + Vector3(2.6 if k >= 2 else 0.0, 0, 0)))


# --- Streets: trees, lamps and parked cars ----------------------------------------------------

func _c_streets() -> void:
	var cols := ["#a9c9db", "#e9b7a1", "#f2d58f", "#b9d6a8", "#cbbbe8", "#c8423b", "#f5f0e5", "#6d8fd6"]
	var k := 0
	for sx in [-1.0, 1.0]:
		var z := 128.0
		while z > -262.0:
			var crossing := false
			for sz in CityTerrain.STREETS_Z:
				if absf(z - sz) < 9.0:
					crossing = true
			if not crossing:
				var lamp := Vector3(sx * 8.7, 0.15, z)
				batcher.add("lamp", Transform3D(Basis(), lamp))
				_lamp_collider(lamp)
				_try_tree(Vector3(sx * 9.4, 0.15, z - 8.0), rng.randf_range(0.8, 1.0), rng.randf() < 0.25)
				if rng.randf() < 0.45:
					var c: Node3D = CAR_SCENE.instantiate()
					c.batcher = batcher
					c.body_color = Color(cols[k % cols.size()])
					c.position = Vector3(sx * 6.4, 0.02, z - 4.0)
					c.rotation.y = 0.0 if sx > 0 else PI
					add_child(c)
					k += 1
			z -= 16.0


# --- The skyline beyond the edge of the map -----------------------------------------------------

func _c_skyline() -> void:
	var b := MeshBuilder.new()
	var solid := Mats.get_mat("solid")
	var placed := 0
	var tries := 0
	while placed < 90 and tries < 2000:
		tries += 1
		var x := rng.randf_range(-330.0, 330.0)
		var z := rng.randf_range(-470.0, 300.0)
		if absf(x) < 200.0 and z > -330.0 and z < 185.0:
			continue
		var w := rng.randf_range(14.0, 30.0)
		var d := rng.randf_range(14.0, 30.0)
		var h := rng.randf_range(18.0, 70.0) * (1.25 if z < -300.0 else 1.0)
		var col := Color("#cdbfb2").lerp(Color("#b9c3cf"), rng.randf())
		b.box_mm(solid, Vector3(x - w * 0.5, 0, z - d * 0.5), Vector3(x + w * 0.5, h, z + d * 0.5), col, 63 - 8)
		# Faint bands of windows, one per storey (two quads per face, no instancing).
		var band := col.darkened(0.16)
		var y := 4.0
		while y < h - 2.0:
			var y1 := y + 1.2
			var x0 := x - w * 0.5 - 0.05
			var x1 := x + w * 0.5 + 0.05
			var z0 := z - d * 0.5 - 0.05
			var z1 := z + d * 0.5 + 0.05
			b.quad(solid, Vector3(x1 - 1, y, z0), Vector3(x0 + 1, y, z0), Vector3(x0 + 1, y1, z0), Vector3(x1 - 1, y1, z0), band)
			b.quad(solid, Vector3(x0 + 1, y, z1), Vector3(x1 - 1, y, z1), Vector3(x1 - 1, y1, z1), Vector3(x0 + 1, y1, z1), band)
			b.quad(solid, Vector3(x0, y, z0 + 1), Vector3(x0, y, z1 - 1), Vector3(x0, y1, z1 - 1), Vector3(x0, y1, z0 + 1), band)
			b.quad(solid, Vector3(x1, y, z1 - 1), Vector3(x1, y, z0 + 1), Vector3(x1, y1, z0 + 1), Vector3(x1, y1, z1 - 1), band)
			y += 3.2
		if rng.randf() < 0.3:
			b.cylinder(solid, Transform3D(Basis(), Vector3(x, h, z)), 1.6, 1.6, 3.0, 8, col.darkened(0.1))
		placed += 1
	add_child(b.build_instance("Skyline", false))


## Walkers on the pavements and traffic in the streets.
func _c_people() -> void:
	var shirts := ["#c8423b", "#2f6f8f", "#e0a43a", "#5f9a45", "#8a5aa8", "#e8546a", "#f2e6cf", "#3b7dd8"]
	var walks := [
		[Vector3(9.0, 0.15, 60), Vector3(9.0, 0.15, 34)], [Vector3(-9.0, 0.15, 14), Vector3(-9.0, 0.15, -14)],
		[Vector3(9.0, 0.15, -34), Vector3(9.0, 0.15, -64)], [Vector3(-9.0, 0.15, -34), Vector3(-9.0, 0.15, -62)],
		[Vector3(9.0, 0.15, -84), Vector3(9.0, 0.15, -112)], [Vector3(-9.0, 0.15, -86), Vector3(-9.0, 0.15, -110)],
		[Vector3(9.0, 0.15, -132), Vector3(9.0, 0.15, -160)], [Vector3(-9.0, 0.15, 64), Vector3(-9.0, 0.15, 36)],
		[Vector3(12, 0.23, -48), Vector3(38, 0.23, -48)], [Vector3(25, 0.23, -34), Vector3(25, 0.23, -44)],
		[Vector3(-41.2, 0.15, 60), Vector3(-41.2, 0.15, 34)], [Vector3(-41.2, 0.15, 12), Vector3(-41.2, 0.15, -14)],
		[Vector3(-54.8, 0.15, -36), Vector3(-54.8, 0.15, -60)], [Vector3(-41.2, 0.15, -84), Vector3(-41.2, 0.15, -112)],
		[Vector3(54.8, 0.15, 12), Vector3(54.8, 0.15, -14)], [Vector3(41.2, 0.15, -36), Vector3(41.2, 0.15, -62)],
		[Vector3(89.2, 0.15, 58), Vector3(89.2, 0.15, 36)], [Vector3(102.8, 0.15, 14), Vector3(102.8, 0.15, -16)],
		[Vector3(-89.2, 0.15, 14), Vector3(-89.2, 0.15, -14)], [Vector3(-102.8, 0.15, -34), Vector3(-102.8, 0.15, -60)],
	]
	for i in walks.size():
		var p: Node3D = PEDESTRIAN_SCENE.instantiate()
		p.set("point_a", walks[i][0])
		p.set("point_b", walks[i][1])
		p.set("shirt_color", Color(shirts[i % shirts.size()]))
		p.set("phase", fposmod(i * 0.377, 1.0))
		add_child(p)
		for n in p.find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).visibility_range_end = 90.0
	var traffic := Node3D.new()
	traffic.name = "Traffic"
	traffic.set_script(preload("res://scenes/ambient/traffic.gd"))
	traffic.lanes = [
		{"x": 2.6, "dir": -1.0, "speed": 7.5, "count": 9, "bus": true}, {"x": -2.6, "dir": 1.0, "speed": 7.0, "count": 9, "bus": true},
		{"x": 49.3, "dir": -1.0, "speed": 5.5, "count": 5}, {"x": 46.7, "dir": 1.0, "speed": 6.0, "count": 5},
		{"x": 96.6, "dir": -1.0, "speed": 5.6, "count": 5},
		{"x": -94.4, "dir": -1.0, "speed": 5.0, "count": 4}, {"x": -97.6, "dir": 1.0, "speed": 5.6, "count": 4}]
	add_child(traffic)


func _c_life() -> void:
	_c_people()
	for p in [Vector3(-20, 34, -20), Vector3(30, 30, -110), Vector3(-50, 28, -180), Vector3(40, 32, 40)]:
		var birds := BIRDS_SCENE.instantiate()
		birds.position = p
		add_child(birds)
	add_child(AIR_SCENE.instantiate())


## Showreel clips flown behind the menu while the city is loaded: [points, start, end].
func showreel() -> Array:
	return [
		[PackedVector3Array([Vector3(0, 7, 90), Vector3(0, 6, 40), Vector3(0.5, 5.5, -10), Vector3(1, 6.5, -60), Vector3(3, 9, -110)]), 0.0, 1.0],
		[PackedVector3Array([Vector3(-60, 34, 70), Vector3(-36, 31, 30), Vector3(-10, 28, -10), Vector3(14, 26, -60), Vector3(30, 24, -100)]), 0.0, 1.0],
		[PackedVector3Array([Vector3(-25, 5.5, 74), Vector3(-25, 5, 50), Vector3(-25, 5, 28), Vector3(-24, 6, 0), Vector3(-20, 8, -30)]), 0.0, 1.0],
	]
