class_name CityBlock
extends Prop
## One city block of City Rooftops: up to four buildings (lots) built as a single mesh, so a
## whole block is only a handful of draws. Origin = ground at the block centre.
##
## Each lot: {"rect": Rect2 (local x, z, size x, size z), "storeys": int, "wall": Color,
## "brick": bool, "shop": bool, "awning": Color, "roof": Array of features ("tank", "hut", "ac",
## "garden", "skylight", "billboard", "antenna", "chimneys"), "parapet": bool, "seed": int}.
## Optional "gf": height of the ground floor (GROUND_FLOOR unless given).
## Optional "hollow": {"storey": int, "floors": int}: storeys left out for a CityHome to fill
## (its walls, windows and rooms). Optional "rich": framed windows with sills, flower boxes, air
## conditioners, balconies and drainpipes, for the buildings a flight passes close to
## ("quiet_faces" keeps the bits that stick out off those faces).
## Optional "tunnel": {"storey": int, "x": local x of its centre, "w": width}: an apartment you can
## fly straight through along z, in one open window and out the other (Flight 3).
## Windows are flat panes in the mesh (not instances), so tall buildings stay cheap.

const GROUND_FLOOR := 3.6
const STOREY := 3.0
const PARAPET := 0.7
const WIN_SPACING := 3.1
const SILL_FACES := 4 + 16

var lots: Array = []


static func lot_top(lot: Dictionary) -> float:
	return float(lot.get("gf", GROUND_FLOOR)) + (int(lot.storeys) - 1) * STOREY


## Floor height of storey `s` (1 = the first floor up).
static func storey_floor(lot: Dictionary, s: int) -> float:
	return float(lot.get("gf", GROUND_FLOOR)) + (s - 1) * STOREY


func _build(b: MeshBuilder) -> void:
	for lot in lots:
		_lot(b, lot)


func _lot(b: MeshBuilder, lot: Dictionary) -> void:
	var r: Rect2 = lot.rect
	var x0 := r.position.x
	var z0 := r.position.y
	var x1 := r.end.x
	var z1 := r.end.y
	var top := lot_top(lot)
	var wall: Color = lot.wall
	var wall_mat := Mats.get_mat("brick") if lot.brick else Mats.get_mat("plaster")
	var stone := Mats.get_mat("stone")
	var trim := Color("#e9dfcc")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(lot.get("seed", 1))
	# Walls (no bottom face), a stone band over the ground floor and a cornice at the top.
	var tun: Dictionary = lot.get("tunnel", {})
	var hol: Dictionary = lot.get("hollow", {})
	var gf := float(lot.get("gf", GROUND_FLOOR))
	if not hol.is_empty():
		b.box_mm(wall_mat, Vector3(x0, 0, z0), Vector3(x1, storey_floor(lot, hol.storey), z1), wall, 63 - 8)
		b.box_mm(wall_mat, Vector3(x0, storey_floor(lot, hol.storey + hol.floors), z0), Vector3(x1, top, z1), wall, 63 - 4)
	elif tun.is_empty():
		b.box_mm(wall_mat, Vector3(x0, 0, z0), Vector3(x1, top, z1), wall, 63 - 8 - 4)
	else:
		for part in tunnel_parts(lot):
			b.box_mm(wall_mat, part.position, part.end, wall, 63 - 8 if part.position.y > 0.0 else 63 - 8 - 4)
		_tunnel_room(b, lot)
	# (Sides only: its top would cover the floor of a 1st-floor fly-through apartment.)
	if hol.is_empty() or int(hol.storey) > 1:
		b.box_mm(stone, Vector3(x0 - 0.08, gf - 0.12, z0 - 0.08), Vector3(x1 + 0.08, gf + 0.1, z1 + 0.08), trim, 63 - 8 - 4)
	b.box_mm(stone, Vector3(x0 - 0.22, top - 0.32, z0 - 0.22), Vector3(x1 + 0.22, top, z1 + 0.22), trim, 63)
	# Roof.
	b.box_mm(Mats.get_mat("gravel"), Vector3(x0 + 0.2, top, z0 + 0.2), Vector3(x1 - 0.2, top + 0.03, z1 - 0.2), Color("#b7b0a3"), 4)
	if lot.get("parapet", true):
		for e in _parapets(r, top):
			b.box_mm(wall_mat, e[0], e[1], wall)
			b.box_mm(stone, Vector3(e[0].x - 0.03, e[1].y, e[0].z - 0.03), Vector3(e[1].x + 0.03, e[1].y + 0.06, e[1].z + 0.03), trim)
	# Windows on every face of every upper storey.
	var glass := Mats.get_mat("window_lit")
	var frame := Mats.get_mat("solid")
	var lit_cols := [Color("#8fb3cf"), Color("#a3c2d9"), Color("#f2d79a"), Color("#86a9c4")]
	var rich: bool = lot.get("rich", false)
	for s in range(1, int(lot.storeys)):
		var y := gf + (s - 1) * STOREY + 0.75
		if not hol.is_empty() and s >= int(hol.storey) and s < int(hol.storey) + int(hol.floors):
			continue
		if rich:
			_rich_windows(b, lot, s, rng)
			continue
		for face in 4:
			var along := r.size.x if face < 2 else r.size.y
			var n := maxi(1, int((along - 1.6) / WIN_SPACING))
			for i in n:
				var t := (i + 0.5) / n
				var c: Color = lit_cols[rng.randi() % lit_cols.size()]
				# No pane over the open window of a fly-through apartment.
				if not tun.is_empty() and face < 2 and s == int(tun.storey) and absf(lerpf(x0, x1, t) - float(tun.x)) < float(tun.w) * 0.5 + 0.9:
					continue
				match face:
					0: _pane(b, glass, frame, Vector3(lerpf(x0, x1, t), y, z0 - 0.03), Vector3(0, 0, -1), c)
					1: _pane(b, glass, frame, Vector3(lerpf(x0, x1, t), y, z1 + 0.03), Vector3(0, 0, 1), c)
					2: _pane(b, glass, frame, Vector3(x0 - 0.03, y, lerpf(z0, z1, t)), Vector3(-1, 0, 0), c)
					3: _pane(b, glass, frame, Vector3(x1 + 0.03, y, lerpf(z0, z1, t)), Vector3(1, 0, 0), c)
	# Ground floor: shop windows and a striped awning on the street faces, or plain doors.
	if lot.get("shop", false):
		var aw: Color = lot.get("awning", Color("#c8423b"))
		for face in lot.get("street_faces", [0]):
			_shopfront(b, r, int(face), aw)
	else:
		for face in lot.get("street_faces", []):
			_front_door(b, r, int(face), wall, int(lot.get("seed", 1)))
	for f in lot.get("roof", []):
		_roof_feature(b, r, top, str(f), rng)
	if lot.get("roof_life", false):
		_roof_life(b, r, top, lot.get("roof", []), int(lot.get("seed", 1)))
	if int(lot.get("fire_face", -1)) >= 0:
		_fire_escape(b, r, int(lot.fire_face), int(lot.storeys))
	if rich:
		_drainpipes(b, r, top)


## One storey of proper windows: frames with glazing bars, sills, and here and there a flower
## box, an air conditioner or a little balcony.
func _rich_windows(b: MeshBuilder, lot: Dictionary, s: int, rng: RandomNumberGenerator) -> void:
	var r: Rect2 = lot.rect
	var y0 := storey_floor(lot, s)
	var quiet: Array = lot.get("quiet_faces", [])
	for face in 4:
		var out: Vector3 = [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT][face]
		var along := r.size.x if face < 2 else r.size.y
		var n := maxi(1, int((along - 1.6) / WIN_SPACING))
		for i in n:
			var t := (i + 0.5) / n
			var c: Vector3
			match face:
				0: c = Vector3(lerpf(r.position.x, r.end.x, t), y0 + 1.5, r.position.y)
				1: c = Vector3(lerpf(r.position.x, r.end.x, t), y0 + 1.5, r.end.y)
				2: c = Vector3(r.position.x, y0 + 1.5, lerpf(r.position.y, r.end.y, t))
				_: c = Vector3(r.end.x, y0 + 1.5, lerpf(r.position.y, r.end.y, t))
			# Nothing over the windows of a fly-through apartment.
			var tun: Dictionary = lot.get("tunnel", {})
			if not tun.is_empty() and face < 2 and s == int(tun.storey) and absf(c.x - float(tun.x)) < float(tun.w) * 0.5 + 0.9:
				continue
			var basis := Basis(Vector3.UP, atan2(out.x, out.z))
			inst("window", Transform3D(basis, c + out * 0.02))
			var xf := Transform3D(basis, c)
			b.box(Mats.get_mat("stone"), xf * Transform3D(Basis(), Vector3(0, 1.0, 0.06)), Vector3(1.6, 0.16, 0.12), Color("#e9dfcc"))
			var roll := rng.randf()
			# (The fire escape hangs over the middle windows of its face.)
			if int(lot.get("fire_face", -1)) == face and absf(t - 0.5) < 0.3:
				continue
			if face in quiet:
				if roll < 0.3:
					inst("flowerbox", Transform3D(basis, c + out * 0.16 - Vector3(0, 0.95, 0)))
			elif roll < 0.2:
				_balcony(b, xf, lot.get("awning", Color("#c8423b")), rng)
			elif roll < 0.45:
				inst("flowerbox", Transform3D(basis, c + out * 0.16 - Vector3(0, 0.95, 0)))
			elif roll < 0.62:
				_window_ac(b, xf)


func _window_ac(b: MeshBuilder, xf: Transform3D) -> void:
	var metal := Mats.get_mat("metal")
	b.box(metal, xf * Transform3D(Basis(), Vector3(0, -0.5, 0.22)), Vector3(0.7, 0.42, 0.44), Color("#dfe3e4"))
	for k in 4:
		b.box(metal, xf * Transform3D(Basis(), Vector3(0, -0.64 + k * 0.09, 0.445)), Vector3(0.58, 0.03, 0.01), Color("#8b9297"))
	b.box(metal, xf * Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(0, -0.86, 0.14)), Vector3(0.05, 0.04, 0.5), Color("#4f5560"))


## A little balcony with an iron railing and something on it: a chair, pots or a string of washing.
func _balcony(b: MeshBuilder, xf: Transform3D, col: Color, rng: RandomNumberGenerator) -> void:
	var metal := Mats.get_mat("metal")
	var iron := Color("#3b3f46")
	var fy := -1.28
	b.box(Mats.get_mat("stone"), xf * Transform3D(Basis(), Vector3(0, fy, 0.45)), Vector3(2.1, 0.12, 0.9), Color("#ddd2bf"))
	for yy in [0.35, 0.95]:
		b.box(metal, xf * Transform3D(Basis(), Vector3(0, fy + yy, 0.87)), Vector3(2.1, 0.04, 0.04), iron)
		for sx in [-1.03, 1.03]:
			b.box(metal, xf * Transform3D(Basis(), Vector3(sx, fy + yy, 0.45)), Vector3(0.04, 0.04, 0.86), iron)
	for k in 9:
		b.box(metal, xf * Transform3D(Basis(), Vector3(-1.03 + k * 0.2575, fy + 0.5, 0.87)), Vector3(0.025, 0.9, 0.025), iron)
	add_box_xf("wall", xf * Transform3D(Basis(), Vector3(0, fy + 0.45, 0.45)), Vector3(2.1, 1.05, 0.9))
	if rng.randf() < 0.5:
		for k in 3:
			var p := xf * Vector3(-0.7 + k * 0.7, fy + 0.06, 0.68)
			b.cylinder(Mats.get_mat("solid"), Transform3D(Basis(), p), 0.1, 0.14, 0.22, 8, Color("#c8703f"))
			b.sphere(Mats.get_mat("foliage"), p + Vector3(0, 0.4, 0), Vector3(0.2, 0.24, 0.2), 3, 7, Color(TownBuilder.GREENS[k % 5]))
	else:
		# A towel over the railing.
		b.box(Mats.get_mat("cloth"), xf * Transform3D(Basis(), Vector3(-0.35, fy + 0.62, 0.91)), Vector3(0.7, 0.7, 0.02), col)
		b.box(Mats.get_mat("cloth"), xf * Transform3D(Basis(), Vector3(-0.35, fy + 0.62, 0.925)), Vector3(0.7, 0.12, 0.01), Color("#fbf6ea"))


## A drainpipe down two corners.
func _drainpipes(b: MeshBuilder, r: Rect2, top: float) -> void:
	var metal := Mats.get_mat("metal")
	for c in [Vector3(r.position.x + 0.5, 0, r.position.y - 0.08), Vector3(r.end.x - 0.5, 0, r.end.y + 0.08)]:
		b.cylinder(metal, Transform3D(Basis(), c), 0.06, 0.06, top - 0.3, 6, Color("#6f8f86"))
		for k in int(top / 3.0):
			b.cylinder(metal, Transform3D(Basis(), c + Vector3(0, 1.5 + k * 3.0, 0)), 0.085, 0.085, 0.08, 6, Color("#5b766e"))


## Fly-through apartments: the room spans the tunnel width; each end wall (north = entry,
## south = exit) has window openings WIN_W x WIN_H. "in"/"out" are the open ones and
## "closed_in"/"closed_out" glazed ones (offsets from the room centre). Optional "lamp":
## [x offset, depth fraction] hanging low in the room, and "divider": [depth fraction, door
## offset], a bookshelf wall across the room with one doorway.
const WIN_W := 3.0
const WIN_H := 2.3
const SILL := 0.35
const END_WALL := 0.3
const DOOR_W := 2.4
const DOOR_H := 2.4


static func _flat_y(t: Dictionary) -> float:
	return GROUND_FLOOR + (int(t.storey) - 1) * STOREY


## The solid pieces of a lot with a fly-through apartment: below and above it, either side,
## and the two end walls round their windows.
static func tunnel_parts(lot: Dictionary) -> Array[AABB]:
	var r: Rect2 = lot.rect
	var top := lot_top(lot)
	var t: Dictionary = lot.tunnel
	var y0 := _flat_y(t)
	var y1 := y0 + STOREY
	var tx := float(t.x)
	var tx0 := tx - float(t.w) * 0.5
	var tx1 := tx + float(t.w) * 0.5
	var out: Array[AABB] = []
	out.append(AABB(Vector3(r.position.x, 0, r.position.y), Vector3(r.size.x, y0, r.size.y)))
	out.append(AABB(Vector3(r.position.x, y1, r.position.y), Vector3(r.size.x, top - y1, r.size.y)))
	out.append(AABB(Vector3(r.position.x, y0, r.position.y), Vector3(tx0 - r.position.x, STOREY, r.size.y)))
	out.append(AABB(Vector3(tx1, y0, r.position.y), Vector3(r.end.x - tx1, STOREY, r.size.y)))
	for end in [[r.end.y - END_WALL, t.get("in", 0.0), t.get("closed_in", [])], [r.position.y, t.get("out", 0.0), t.get("closed_out", [])]]:
		var z: float = end[0]
		var holes := [float(end[1])]
		for c in end[2]:
			holes.append(float(c))
		holes.sort()
		var x := tx0
		for h in holes:
			var hx0: float = tx + h - WIN_W * 0.5
			var hx1: float = tx + h + WIN_W * 0.5
			if hx0 > x:
				out.append(AABB(Vector3(x, y0, z), Vector3(hx0 - x, STOREY, END_WALL)))
			out.append(AABB(Vector3(hx0, y0, z), Vector3(WIN_W, SILL, END_WALL)))
			out.append(AABB(Vector3(hx0, y0 + SILL + WIN_H, z), Vector3(WIN_W, STOREY - SILL - WIN_H, END_WALL)))
			x = hx1
		if x < tx1:
			out.append(AABB(Vector3(x, y0, z), Vector3(tx1 - x, STOREY, END_WALL)))
	return out


## The bookshelf wall pieces either side of and above its doorway (empty without one).
static func divider_parts(lot: Dictionary) -> Array[AABB]:
	var t: Dictionary = lot.tunnel
	var out: Array[AABB] = []
	if not t.has("divider"):
		return out
	var r: Rect2 = lot.rect
	var y0 := _flat_y(t)
	var tx := float(t.x)
	var tx0 := tx - float(t.w) * 0.5
	var tx1 := tx + float(t.w) * 0.5
	var z := lerpf(r.end.y - END_WALL, r.position.y + END_WALL, float(t.divider[0])) - 0.2
	var d := tx + float(t.divider[1])
	out.append(AABB(Vector3(tx0, y0, z), Vector3(d - DOOR_W * 0.5 - tx0, STOREY, 0.4)))
	out.append(AABB(Vector3(d + DOOR_W * 0.5, y0, z), Vector3(tx1 - d - DOOR_W * 0.5, STOREY, 0.4)))
	out.append(AABB(Vector3(d - DOOR_W * 0.5, y0 + DOOR_H, z), Vector3(DOOR_W, STOREY - DOOR_H, 0.4)))
	return out


## Centre of the hanging lamp shade, or null.
static func lamp_pos(lot: Dictionary) -> Variant:
	var t: Dictionary = lot.tunnel
	if not t.has("lamp"):
		return null
	var r: Rect2 = lot.rect
	return Vector3(float(t.x) + float(t.lamp[0]), _flat_y(t) + STOREY - 1.15, lerpf(r.end.y - END_WALL, r.position.y + END_WALL, float(t.lamp[1])))


## Inside the fly-through apartment: wooden floor, papered walls, rug, pictures, a ceiling
## light, the bookshelf and the hanging lamp when it has them, and frames round every window
## (glass in the closed ones).
func _tunnel_room(b: MeshBuilder, lot: Dictionary) -> void:
	var r: Rect2 = lot.rect
	var t: Dictionary = lot.tunnel
	var y0 := _flat_y(t)
	var y1 := y0 + STOREY
	var tx := float(t.x)
	var tx0 := tx - float(t.w) * 0.5
	var tx1 := tx + float(t.w) * 0.5
	var z0 := r.position.y + END_WALL
	var z1 := r.end.y - END_WALL
	var seed_i := int(lot.get("seed", 0))
	var paper: Color = [Color("#f3e3c8"), Color("#dfe9e0"), Color("#f1d9d2"), Color("#e2e4ef")][seed_i % 4]
	var plaster := Mats.get_mat("plaster")
	var solid := Mats.get_mat("solid")
	b.box_mm(Mats.get_mat("wood"), Vector3(tx0, y0, z0), Vector3(tx1, y0 + 0.04, z1), Color("#b98a5e"), 4)
	b.quad(plaster, Vector3(tx0, y1 - 0.04, z0), Vector3(tx1, y1 - 0.04, z0), Vector3(tx1, y1 - 0.04, z1), Vector3(tx0, y1 - 0.04, z1), Color("#f6f1e6"))
	b.quad(plaster, Vector3(tx0 + 0.01, y0, z1), Vector3(tx0 + 0.01, y0, z0), Vector3(tx0 + 0.01, y1, z0), Vector3(tx0 + 0.01, y1, z1), paper)
	b.quad(plaster, Vector3(tx1 - 0.01, y0, z0), Vector3(tx1 - 0.01, y0, z1), Vector3(tx1 - 0.01, y1, z1), Vector3(tx1 - 0.01, y1, z0), paper)
	var zc := (z0 + z1) * 0.5
	b.box_mm(Mats.get_mat("cloth"), Vector3(tx - 1.6, y0 + 0.04, zc - 2.4), Vector3(tx + 1.6, y0 + 0.06, zc + 2.4), Color(["#c8423b", "#2f6f8f", "#8a5aa8"][seed_i % 3]), 4)
	for side in [-1.0, 1.0]:
		var wx := tx0 + 0.03 if side < 0.0 else tx1 - 0.03
		for k in 2:
			var pz := lerpf(z0 + 3.0, z1 - 3.0, k)
			b.box_mm(solid, Vector3(wx - 0.02, y0 + 1.3, pz - 0.45), Vector3(wx + 0.02, y0 + 2.1, pz + 0.45), Color(["#6ec6ff", "#f6a96b", "#8fe3b0", "#ff7eb6"][(k + int(side) + 1) % 4]))
	# Window frames (and glass in the closed ones) on both end walls, inside and out.
	var white := Color("#f6f1e6")
	for end in [[r.end.y, t.get("in", 0.0), t.get("closed_in", [])], [r.position.y, t.get("out", 0.0), t.get("closed_out", [])]]:
		var zf: float = end[0]
		var inward := -1.0 if zf > zc else 1.0
		var all := [[float(end[1]), false]]
		for c in end[2]:
			all.append([float(c), true])
		for w in all:
			var hx := tx + float(w[0])
			var wy0 := y0 + SILL
			var wy1 := wy0 + WIN_H
			for zz in [zf - inward * 0.05, zf + inward * (END_WALL + 0.05)]:
				b.box_mm(solid, Vector3(hx - WIN_W * 0.5 - 0.16, wy0 - 0.05, zz - 0.05), Vector3(hx - WIN_W * 0.5, wy1 + 0.05, zz + 0.05), white)
				b.box_mm(solid, Vector3(hx + WIN_W * 0.5, wy0 - 0.05, zz - 0.05), Vector3(hx + WIN_W * 0.5 + 0.16, wy1 + 0.05, zz + 0.05), white)
				b.box_mm(solid, Vector3(hx - WIN_W * 0.5 - 0.16, wy1, zz - 0.05), Vector3(hx + WIN_W * 0.5 + 0.16, wy1 + 0.16, zz + 0.05), white)
				b.box_mm(solid, Vector3(hx - WIN_W * 0.5 - 0.22, wy0 - 0.1, zz - 0.1), Vector3(hx + WIN_W * 0.5 + 0.22, wy0, zz + 0.1), Color("#e4dccd"))
			if w[1]:
				# Closed: glass with a cross bar.
				var zg := zf + inward * END_WALL * 0.5
				b.box_mm(Mats.get_mat("glass"), Vector3(hx - WIN_W * 0.5, wy0, zg - 0.02), Vector3(hx + WIN_W * 0.5, wy1, zg + 0.02), Color("#a9c9db"))
				b.box_mm(solid, Vector3(hx - 0.04, wy0, zg - 0.04), Vector3(hx + 0.04, wy1, zg + 0.04), white)
				b.box_mm(solid, Vector3(hx - WIN_W * 0.5, (wy0 + wy1) * 0.5 - 0.04, zg - 0.04), Vector3(hx + WIN_W * 0.5, (wy0 + wy1) * 0.5 + 0.04, zg + 0.04), white)
	# The bookshelf wall with its doorway: wood, with rows of coloured books on both sides.
	var books := [Color("#c8423b"), Color("#2f6f8f"), Color("#e0a43a"), Color("#5f9a45"), Color("#8a5aa8")]
	for part in divider_parts(lot):
		b.box_mm(Mats.get_mat("wood"), part.position, part.end, Color("#8a6a52"))
		if part.size.y > 1.0:
			for row in 4:
				var yy := part.position.y + 0.35 + row * 0.62
				var xx := part.position.x + 0.1
				var k := row
				while xx < part.end.x - 0.25:
					var bw := 0.12 + float((k * 7) % 5) * 0.03
					for zz in [part.position.z - 0.02, part.end.z]:
						b.box_mm(solid, Vector3(xx, yy, zz), Vector3(xx + bw, yy + 0.42, zz + 0.02), books[k % books.size()])
					xx += bw + 0.03
					k += 1
	# The hanging lamp: a cord and a big round shade (solid: fly round it).
	var lp: Variant = lamp_pos(lot)
	if lp != null:
		b.cylinder(Mats.get_mat("metal"), Transform3D(Basis(), lp + Vector3(0, 0.3, 0)), 0.015, 0.015, y1 - lp.y - 0.3, 4, Color("#3b3f46"))
		b.cylinder(Mats.get_mat("cloth"), Transform3D(Basis(), lp - Vector3(0, 0.25, 0)), 0.42, 0.18, 0.55, 12, Color("#f2d58f"))
		b.sphere(Mats.get_mat("glow"), lp - Vector3(0, 0.22, 0), Vector3(0.14, 0.12, 0.14), 3, 6, Color("#ffd27a"))
	else:
		b.sphere(Mats.get_mat("glow"), Vector3(tx, y1 - 0.12, zc), Vector3(0.22, 0.08, 0.22), 3, 8, Color("#ffd27a"))


## Fire escape on the face +X (3) or -X (2): a platform at every upper storey with a zig-zag
## stair between them, sticking out FIRE_DEPTH from the wall.
const FIRE_DEPTH := 0.8


static func fire_platforms(r: Rect2, face: int, storeys: int) -> Array:
	var out := []
	var x_wall := r.end.x if face == 3 else r.position.x
	var dir := 1.0 if face == 3 else -1.0
	var zc := r.get_center().y
	for s in range(1, storeys):
		var y := GROUND_FLOOR + (s - 1) * STOREY
		out.append(AABB(Vector3(minf(x_wall, x_wall + dir * FIRE_DEPTH), y - 0.06, zc - 2.6), Vector3(FIRE_DEPTH, 0.08, 5.2)))
	return out


func _fire_escape(b: MeshBuilder, r: Rect2, face: int, storeys: int) -> void:
	var metal := Mats.get_mat("metal")
	var iron := Color("#3b3f46")
	var dir := 1.0 if face == 3 else -1.0
	var x_wall := r.end.x if face == 3 else r.position.x
	var plats := fire_platforms(r, face, storeys)
	for k in plats.size():
		var p: AABB = plats[k]
		b.box_mm(metal, p.position, p.end, iron)
		# Railing on the outer edge.
		var xo := x_wall + dir * (FIRE_DEPTH - 0.04)
		b.box_mm(metal, Vector3(xo - 0.03, p.end.y + 0.9, p.position.z), Vector3(xo + 0.03, p.end.y + 0.95, p.end.z), iron)
		for zz in [p.position.z, p.get_center().z, p.end.z]:
			b.box_mm(metal, Vector3(xo - 0.03, p.end.y, zz - 0.03), Vector3(xo + 0.03, p.end.y + 0.95, zz + 0.03), iron)
		# A stair up to the next platform, zig-zagging.
		if k + 1 < plats.size():
			var z_a := p.position.z + 0.6 if k % 2 == 0 else p.end.z - 0.6
			var z_b := p.end.z - 0.6 if k % 2 == 0 else p.position.z + 0.6
			var y_a := p.end.y
			var y_b: float = (plats[k + 1] as AABB).position.y
			var xm := x_wall + dir * FIRE_DEPTH * 0.5
			var mid := Vector3(xm, (y_a + y_b) * 0.5, (z_a + z_b) * 0.5)
			var run := Vector3(0, y_b - y_a, z_b - z_a)
			var basis := Basis(Vector3.RIGHT, -atan2(run.y, run.z) if run.z > 0.0 else atan2(run.y, -run.z))
			b.box(metal, Transform3D(basis, mid), Vector3(FIRE_DEPTH * 0.7, 0.06, run.length()), iron)


func _parapets(r: Rect2, top: float) -> Array:
	var t := 0.3
	var x0 := r.position.x
	var z0 := r.position.y
	var x1 := r.end.x
	var z1 := r.end.y
	return [
		[Vector3(x0, top, z0), Vector3(x1, top + PARAPET, z0 + t)],
		[Vector3(x0, top, z1 - t), Vector3(x1, top + PARAPET, z1)],
		[Vector3(x0, top, z0), Vector3(x0 + t, top + PARAPET, z1)],
		[Vector3(x1 - t, top, z0), Vector3(x1, top + PARAPET, z1)],
	]


## A window pane with a pale frame, facing `out`.
func _pane(b: MeshBuilder, glass: Material, frame: Material, c: Vector3, out: Vector3, col: Color) -> void:
	# To the viewer's right when looking at the face from outside (keeps the panes front-facing).
	var side := Vector3(out.z, 0, -out.x)
	var hw := 0.6
	var hh := 0.8
	var f := 0.12
	if Settings.quality >= 1:
		# Curtains, glazing bars and a warm room (see "window_pane"), and a stone sill under it.
		var xf := Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), c)
		var flip := col.b > 0.8
		b.picture(Mats.get_mat("window_pane"), xf, -hw - f, -hh - f, hw + f, hh + f, 1.0 if flip else 0.0, 0.0 if flip else 1.0)
		b.box(Mats.get_mat("stone"), xf * Transform3D(Basis(), Vector3(0, -hh - f - 0.05, 0.07)), Vector3(hw * 2.0 + 0.5, 0.1, 0.18), Color("#e9dfcc"), SILL_FACES)
		return
	b.quad(frame, c - side * (hw + f) - Vector3(0, hh + f, 0), c + side * (hw + f) - Vector3(0, hh + f, 0), c + side * (hw + f) + Vector3(0, hh + f, 0), c - side * (hw + f) + Vector3(0, hh + f, 0), Color("#f1ebe0"))
	var g := c + out * 0.015
	b.quad(glass, g - side * hw - Vector3(0, hh, 0), g + side * hw - Vector3(0, hh, 0), g + side * hw + Vector3(0, hh, 0), g - side * hw + Vector3(0, hh, 0), col)


func _shopfront(b: MeshBuilder, r: Rect2, face: int, aw: Color) -> void:
	var glass := Mats.get_mat("window_lit")
	var awning := Mats.get_mat("awning")
	var x0 := r.position.x
	var z0 := r.position.y
	var x1 := r.end.x
	var z1 := r.end.y
	var out: Vector3
	var a: Vector3
	var bb: Vector3
	match face:
		0:
			out = Vector3(0, 0, -1)
			a = Vector3(x0 + 0.8, 0, z0 - 0.04)
			bb = Vector3(x1 - 0.8, 0, z0 - 0.04)
		1:
			out = Vector3(0, 0, 1)
			a = Vector3(x1 - 0.8, 0, z1 + 0.04)
			bb = Vector3(x0 + 0.8, 0, z1 + 0.04)
		2:
			out = Vector3(-1, 0, 0)
			a = Vector3(x0 - 0.04, 0, z1 - 0.8)
			bb = Vector3(x0 - 0.04, 0, z0 + 0.8)
		_:
			out = Vector3(1, 0, 0)
			a = Vector3(x1 + 0.04, 0, z0 + 0.8)
			bb = Vector3(x1 + 0.04, 0, z1 - 0.8)
	b.quad(glass, bb + Vector3(0, 0.5, 0), a + Vector3(0, 0.5, 0), a + Vector3(0, 2.7, 0), bb + Vector3(0, 2.7, 0), Color("#f3d9a2"))
	# Panels, posts and a door in the middle, painted to go with the awning.
	# The window display (see Shop), a different part of the shelves in every shop.
	var solid := Mats.get_mat("solid")
	var wide := a.distance_to(bb)
	var u0 := fposmod((position.x + a.x) * 0.31 + (position.z + a.z) * 0.137, 1.0)
	var face_xf := Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), (a + bb) * 0.5 + out * 0.02)
	b.picture(Mats.get_mat("shopfront"), face_xf, -wide * 0.5, 0.55, wide * 0.5, 2.66, u0, u0 + wide / (2.1 * 1.6))
	var paint := aw.darkened(0.3)
	var posts := 6
	for i in posts + 1:
		var p := a.lerp(bb, float(i) / posts)
		_span(b, solid, p - (bb - a).normalized() * 0.07, p + (bb - a).normalized() * 0.07, out, 0.1, 0.15, 2.8, paint)
	_span(b, solid, a, bb, out, 0.06, 0.15, 0.62, paint)
	_span(b, solid, a, bb, out, 0.08, 2.62, 2.8, paint)
	var d0 := a.lerp(bb, 0.5 - 0.6 / a.distance_to(bb))
	var d1 := a.lerp(bb, 0.5 + 0.6 / a.distance_to(bb))
	_span(b, solid, d0, d1, out, 0.12, 0.15, 2.62, aw)
	_span(b, glass, d0.lerp(d1, 0.18), d0.lerp(d1, 0.82), out, 0.14, 1.1, 2.4, Color("#f3d9a2"))
	# Striped awning sloping out over the sidewalk.
	var n := 8
	for i in n:
		var p0 := a.lerp(bb, float(i) / n)
		var p1 := a.lerp(bb, float(i + 1) / n)
		var col := aw if i % 2 == 0 else Color("#fbf6ea")
		var top0 := p0 + Vector3(0, 3.3, 0)
		var top1 := p1 + Vector3(0, 3.3, 0)
		var low0 := p0 + out * 1.4 + Vector3(0, 2.7, 0)
		var low1 := p1 + out * 1.4 + Vector3(0, 2.7, 0)
		var drop := Vector3(0, -0.22, 0)
		# Seen from above as well as from the street, with a short valance along the front.
		b.quad(awning, top1, top0, low0, low1, col)
		b.quad(awning, low1, low0, top0, top1, col)
		b.quad(awning, low1, low0, low0 + drop, low1 + drop, col)
		b.quad(awning, low1 + drop, low0 + drop, low0, low1, col)


## A thin box along a shopfront from p to q, standing `d` out from the wall, from y0 to y1.
func _span(b: MeshBuilder, mat: Material, p: Vector3, q: Vector3, out: Vector3, d: float, y0: float, y1: float, col: Color) -> void:
	var r := AABB(p, Vector3.ZERO).expand(q).expand(p + out * d)
	b.box_mm(mat, Vector3(r.position.x, y0, r.position.z), Vector3(r.end.x, y1, r.end.z), col)


## A building without a shop: a painted front door with a lamp and steps, and tall windows.
func _front_door(b: MeshBuilder, r: Rect2, face: int, wall: Color, seed_v: int) -> void:
	var out: Vector3 = [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT][face]
	var c := Vector3(r.get_center().x, 0, r.get_center().y) + out * ((r.size.y if face < 2 else r.size.x) * 0.5)
	var xf := Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), c)
	var solid := Mats.get_mat("solid")
	var trim := Color("#efe6d4")
	var col := Color(["#2f6f8f", "#c8423b", "#3f7d4f", "#8a5aa8", "#3d4a5c", "#e0a43a"][(seed_v + face) % 6])
	b.box(solid, xf * Transform3D(Basis(), Vector3(0, 1.45, 0.05)), Vector3(1.7, 2.75, 0.12), trim)
	b.box(solid, xf * Transform3D(Basis(), Vector3(0, 1.28, 0.1)), Vector3(1.2, 2.3, 0.1), col)
	for sx in [-0.3, 0.3]:
		for y in [0.75, 1.75]:
			b.box(solid, xf * Transform3D(Basis(), Vector3(sx, y, 0.155)), Vector3(0.4, 0.72, 0.02), col.lightened(0.14))
	b.sphere(Mats.get_mat("metal"), xf * Vector3(0.46, 1.25, 0.18), Vector3.ONE * 0.05, 4, 8, Color("#e8c25a"))
	b.box(Mats.get_mat("stone"), xf * Transform3D(Basis(), Vector3(0, 0.19, 0.45)), Vector3(2.0, 0.12, 0.9), Color("#d9cfbf"))
	b.box(solid, xf * Transform3D(Basis(), Vector3(0, 2.92, 0.35)), Vector3(2.1, 0.12, 0.7), wall.darkened(0.25))
	b.sphere(Mats.get_mat("glow"), xf * Vector3(0, 2.76, 0.3), Vector3(0.1, 0.09, 0.1), 4, 8, Color("#ffdf9a"))
	var half := (r.size.x if face < 2 else r.size.y) * 0.5
	var x := 2.7
	while x < half - 1.0:
		for s in [-1.0, 1.0]:
			_pane(b, Mats.get_mat("window_lit"), solid, xf * Vector3(s * x, 1.75, 0.03), out, Color("#a3c2d9"))
		x += 2.6
	# A clipped bush in a pot either side of the door.
	for s in [-1.3, 1.3]:
		b.cylinder(solid, xf * Transform3D(Basis(), Vector3(s, 0.15, 0.45)), 0.2, 0.27, 0.42, 10, Color("#c8703f"))
		b.sphere(Mats.get_mat("foliage"), xf * Vector3(s, 0.86, 0.45), Vector3(0.32, 0.38, 0.32), 4, 9, Color(TownBuilder.GREENS[(seed_v + int(s)) % 5]))


## What people keep on a flat roof: a corner of decking with chairs and a parasol, washing on a
## line, tomato boxes, a pigeon loft or a satellite dish. All under 2.4 m, so it never sticks up
## into a flight.
func _roof_life(b: MeshBuilder, r: Rect2, top: float, has: Array, seed_v: int) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = seed_v * 31 + 5
	var c := Vector3(r.get_center().x, top + 0.03, r.get_center().y)
	var hx := r.size.x * 0.5 - 0.9
	var hz := r.size.y * 0.5 - 0.9
	var wood := Mats.get_mat("wood")
	var solid := Mats.get_mat("solid")
	var metal := Mats.get_mat("metal")
	var cloth := Mats.get_mat("cloth")
	# Free corners: the tank sits at (-x, +z), the hut at (+x, +z), air conditioning along -z.
	var spots := []
	if not has.has("tank"):
		spots.append(Vector3(-hx * 0.5, 0, hz * 0.5))
	if not has.has("hut"):
		spots.append(Vector3(hx * 0.5, 0, hz * 0.5))
	if not has.has("ac") and not has.has("skylight") and not has.has("chimneys"):
		spots.append(Vector3(-hx * 0.45, 0, -hz * 0.5))
		spots.append(Vector3(hx * 0.45, 0, -hz * 0.5))
	if has.has("garden") or has.has("billboard"):
		return
	var kinds := ["deck", "washing", "boxes", "loft", "dish"]
	for i in spots.size():
		if g.randf() < 0.08:
			continue
		var p: Vector3 = c + spots[i]
		match kinds[(g.randi() + i) % kinds.size()]:
			"deck":
				b.box_mm(wood, p + Vector3(-1.9, 0, -1.6), p + Vector3(1.9, 0.08, 1.6), Color("#c9a27e"))
				var pc := Color(["#c8423b", "#2f6f8f", "#e0a43a", "#5f9a45"][g.randi() % 4])
				b.cylinder(metal, Transform3D(Basis(), p + Vector3(0, 0.08, 0)), 0.04, 0.04, 2.1, 6, Color("#e9e2d2"))
				add_cylinder("furniture", p, 0.6, 1.7)
				add_cylinder("furniture", p + Vector3(0, 1.8, 0), 1.2, 0.45)
				for k in 8:
					var a0 := TAU * k / 8.0
					var a1 := TAU * (k + 1) / 8.0
					var tip := p + Vector3(0, 2.3, 0)
					var q0 := p + Vector3(cos(a0) * 1.35, 1.8, sin(a0) * 1.35)
					var q1 := p + Vector3(cos(a1) * 1.35, 1.8, sin(a1) * 1.35)
					var pcol := pc if k % 2 == 0 else Color("#fbf6ea")
					b.tri(cloth, tip, q1, q0, pcol)
					b.tri(cloth, tip, q0, q1, pcol)
				b.cylinder(wood, Transform3D(Basis(), p + Vector3(0, 0.08, 0)), 0.45, 0.45, 0.62, 12, Color("#a87a4f"))
				for s in [-1.0, 1.0]:
					var xf := Transform3D(Basis(Vector3.UP, s * 1.4), p + Vector3(s * 1.2, 0.08, 0.3))
					b.box(wood, xf * Transform3D(Basis(), Vector3(0, 0.3, 0)), Vector3(0.6, 0.06, 0.8), Color("#d9b07a"))
					b.box(cloth, xf * Transform3D(Basis(Vector3.RIGHT, -0.45), Vector3(0, 0.62, 0.46)), Vector3(0.58, 0.75, 0.05), pc)
			"washing":
				for s in [-1.0, 1.0]:
					b.cylinder(wood, Transform3D(Basis(), p + Vector3(s * 2.1, 0, 0)), 0.045, 0.045, 1.95, 6, Color("#8a6a52"))
				add_box("washing", p + Vector3(0, 1.3, 0), Vector3(4.2, 1.2, 0.8))
				for row in 2:
					var z := -0.35 + row * 0.7
					b.box_mm(wood, p + Vector3(-2.1, 1.88, z - 0.01), p + Vector3(2.1, 1.9, z + 0.01), Color("#efe6d4"))
					var x := -1.85
					while x < 1.6:
						var w := g.randf_range(0.35, 0.95)
						var h := g.randf_range(0.5, 1.15)
						b.box_mm(cloth, p + Vector3(x, 1.88 - h, z - 0.012), p + Vector3(x + w, 1.88, z + 0.012), Color(["#fbf6ea", "#e8546a", "#6fb4e8", "#f2c14e", "#fbf6ea", "#8fd0a0", "#c9a3e0"][g.randi() % 7]))
						x += w + 0.1
			"boxes":
				for k in 3:
					var q := p + Vector3(0, 0, -1.3 + k * 1.3)
					b.box_mm(wood, q + Vector3(-1.5, 0, -0.4), q + Vector3(1.5, 0.42, 0.4), Color("#9a7350"))
					for j in 6:
						var f := q + Vector3(-1.25 + j * 0.5, 0.62, g.randf_range(-0.1, 0.1))
						b.sphere(Mats.get_mat("foliage"), f, Vector3(0.27, g.randf_range(0.25, 0.42), 0.3), 4, 7, Color(TownBuilder.GREENS[g.randi() % 5]))
						b.sphere(solid, f + Vector3(0.1, 0.2, 0.2), Vector3.ONE * 0.07, 3, 6, Color("#e8483f") if k != 1 else Color("#f2c14e"))
			"loft":
				add_box("wall", p + Vector3(0, 0.95, 0), Vector3(2.4, 1.9, 1.6))
				b.box_mm(wood, p + Vector3(-1.1, 0.35, -0.7), p + Vector3(1.1, 1.75, 0.7), Color("#7fa7b8"))
				b.box_mm(Mats.get_mat("shingle"), p + Vector3(-1.25, 1.75, -0.85), p + Vector3(1.25, 1.87, 0.85), Color("#b5594a"))
				for sx in [-0.9, 0.9]:
					for sz in [-0.5, 0.5]:
						b.box_mm(wood, p + Vector3(sx - 0.05, 0, sz - 0.05), p + Vector3(sx + 0.05, 0.35, sz + 0.05), Color("#8a6a52"))
				for k in 6:
					var h := p + Vector3(-0.75 + (k % 3) * 0.75, 0.75 + int(k / 3.0) * 0.55, 0.705)
					b.box_mm(solid, h - Vector3(0.15, 0.17, 0.0), h + Vector3(0.15, 0.17, 0.01), Color("#33302e"))
				for k in 5:
					var bp := p + Vector3(g.randf_range(-1.6, 1.6), 0.12, g.randf_range(0.9, 1.7))
					b.sphere(solid, bp, Vector3(0.09, 0.1, 0.15), 4, 7, Color("#b9bfc9"))
					b.sphere(solid, bp + Vector3(0, 0.13, 0.1), Vector3.ONE * 0.055, 4, 6, Color("#7d8798"))
			"dish":
				b.cylinder(metal, Transform3D(Basis(), p), 0.06, 0.06, 1.0, 6, Color("#6b7078"))
				var dxf := Transform3D(Basis(Vector3.UP, g.randf_range(-0.6, 0.6)) * Basis(Vector3.RIGHT, 1.0), p + Vector3(0, 1.15, 0))
				b.cylinder(metal, dxf, 0.15, 0.75, 0.24, 16, Color("#e6e8ea"))
				b.cylinder(metal, dxf, 0.02, 0.02, 0.7, 4, Color("#6b7078"))
				b.sphere(solid, dxf * Vector3(0, 0.7, 0), Vector3.ONE * 0.07, 4, 6, Color("#c8423b"))
				for k in 2:
					var q := p + Vector3(-1.5 + k * 0.9, 0, 0.9)
					b.box_mm(solid, q, q + Vector3(0.6, 0.5, 0.6), Color(["#c98a5a", "#8fb3cf"][k]))


## The posters on the side a plane flies toward: a paper plane over the hills, a big ice cream,
## a cup of cocoa, or a guitar-string sunset.
func _billboard_art(b: MeshBuilder, p: Vector3, pick: int) -> void:
	var solid := Mats.get_mat("solid")
	var at := func(x: float, y: float, d := 0.02) -> Vector3: return p + Vector3(x, 3.9 + y, d)
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	var disc := func(x: float, y: float, r: float, col: Color, d: float) -> void:
		b.cylinder(solid, Transform3D(face, at.call(x, y, d)), r, r, 0.01, 22, col)
	var bar := func(x0: float, y0: float, x1: float, y1: float, col: Color, d: float) -> void:
		b.box_mm(solid, at.call(x0, y0, 0.0), at.call(x1, y1, d), col, 63 - 32)
	match pick % 4:
		0:
			bar.call(-3.7, -1.2, 3.7, 1.2, Color("#7cc7ee"), 0.02)
			disc.call(2.4, 0.45, 0.5, Color("#ffd75e"), 0.03)
			bar.call(-3.7, -1.2, 3.7, -0.65, Color("#6fb65a"), 0.03)
			b.poly(solid, PackedVector3Array([at.call(-2.2, -0.35, 0.05), at.call(1.4, 0.6, 0.05), at.call(-1.2, 0.05, 0.05)]), Color("#fffaf0"))
			b.poly(solid, PackedVector3Array([at.call(-1.2, 0.05, 0.05), at.call(1.4, 0.6, 0.05), at.call(-2.4, 0.75, 0.05)]), Color("#e4dccb"))
		1:
			bar.call(-3.7, -1.2, 3.7, 1.2, Color("#ff9dbb"), 0.02)
			b.poly(solid, PackedVector3Array([at.call(-1.75, -1.05, 0.04), at.call(-1.25, 0.1, 0.04), at.call(-2.25, 0.1, 0.04)]), Color("#e0a45c"))
			disc.call(-1.75, 0.3, 0.52, Color("#fff4dd"), 0.05)
			disc.call(-1.75, 0.72, 0.36, Color("#c8423b"), 0.06)
			for i in 3:
				bar.call(-0.6, 0.45 - i * 0.55, 2.9 - i * 0.7, 0.72 - i * 0.55, Color("#fffaf0"), 0.04)
		2:
			bar.call(-3.7, -1.2, 3.7, 1.2, Color("#2f8f8a"), 0.02)
			bar.call(0.8, -0.85, 2.5, 0.35, Color("#fff4dd"), 0.05)
			disc.call(2.6, -0.25, 0.42, Color("#fff4dd"), 0.03)
			disc.call(2.6, -0.25, 0.24, Color("#2f8f8a"), 0.04)
			for i in 3:
				disc.call(1.2 + i * 0.45, 0.42, 0.24, Color("#ffffff"), 0.06)
			for i in 3:
				bar.call(-3.0, 0.5 - i * 0.55, 0.1 - i * 0.5, 0.78 - i * 0.55, Color("#ffd75e") if i == 0 else Color("#e8f3ea"), 0.04)
		_:
			for i in 6:
				bar.call(-3.7, -1.2 + i * 0.4, 3.7, -0.8 + i * 0.4, Color("#c8423b").lerp(Color("#ffd27a"), i / 5.0), 0.02)
			disc.call(0.0, -0.1, 0.8, Color("#fff1c4"), 0.03)
			for i in 5:
				bar.call(-3.7, -1.05 + i * 0.16, 3.7, -1.0 + i * 0.16, Color("#7a2f4a"), 0.05)


func _roof_feature(b: MeshBuilder, r: Rect2, top: float, f: String, rng: RandomNumberGenerator) -> void:
	var metal := Mats.get_mat("metal")
	var wood := Mats.get_mat("wood")
	var c := Vector3(r.get_center().x, top, r.get_center().y)
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	match f:
		"tank":
			# The classic wooden water tower on steel legs, with a cone hat.
			var t := c + Vector3(-hx * 0.45, 0, hz * 0.4)
			for lx in [-1.0, 1.0]:
				for lz in [-1.0, 1.0]:
					b.cylinder(metal, Transform3D(Basis(), t + Vector3(lx, 0, lz)), 0.1, 0.1, 2.6, 6, Color("#4f5560"))
			b.box_mm(metal, t + Vector3(-1.3, 2.5, -1.3), t + Vector3(1.3, 2.65, 1.3), Color("#4f5560"))
			b.cylinder(wood, Transform3D(Basis(), t + Vector3(0, 2.65, 0)), 1.5, 1.5, 2.6, 14, Color("#a87a4f"))
			for ring in 3:
				b.cylinder(metal, Transform3D(Basis(), t + Vector3(0, 2.9 + ring * 0.85, 0)), 1.53, 1.53, 0.08, 14, Color("#3b3f46"), false)
			b.cylinder(Mats.get_mat("shingle"), Transform3D(Basis(), t + Vector3(0, 5.25, 0)), 1.7, 0.12, 1.0, 14, Color("#5b5550"))
		"hut":
			var h := c + Vector3(hx * 0.4, 0, hz * 0.35)
			b.box_mm(Mats.get_mat("brick"), h + Vector3(-1.4, 0, -1.2), h + Vector3(1.4, 2.5, 1.2), Color("#c9785a"))
			b.box_mm(Mats.get_mat("solid"), h + Vector3(-1.5, 2.5, -1.3), h + Vector3(1.5, 2.65, 1.3), Color("#e6dccb"))
			b.box_mm(Mats.get_mat("solid"), h + Vector3(-0.45, 0, -1.22), h + Vector3(0.45, 2.0, -1.2), Color("#2f5560"))
		"ac":
			for i in rng.randi_range(1, 3):
				var p := c + Vector3(rng.randf_range(-hx + 1.5, hx - 1.5), 0, rng.randf_range(-hz + 1.5, -1.0))
				b.box_mm(metal, p + Vector3(-0.7, 0, -0.5), p + Vector3(0.7, 0.9, 0.5), Color("#c9ced2"))
				b.cylinder(metal, Transform3D(Basis(), p + Vector3(0, 0.9, 0)), 0.4, 0.4, 0.06, 10, Color("#5b6270"))
		"skylight":
			var s := c + Vector3(rng.randf_range(-1.5, 1.5), 0, -hz * 0.3)
			b.box_mm(Mats.get_mat("solid"), s + Vector3(-1.2, 0, -0.9), s + Vector3(1.2, 0.5, 0.9), Color("#e6dccb"))
			b.box_mm(Mats.get_mat("glass"), s + Vector3(-1.05, 0.5, -0.75), s + Vector3(1.05, 0.62, 0.75), Color("#a9c9db"))
		"garden":
			# Planters along the two side edges (the ends stay open for planes coming in to land)
			# and a little lawn.
			b.box_mm(Mats.get_mat("grass"), c + Vector3(-hx + 1.0, 0.03, -hz + 1.0), c + Vector3(hx - 1.0, 0.06, hz - 1.0), Color("#a9c97e"), 4)
			for i in 6:
				var t := float(i) / 5.0
				for side in [-1.0, 1.0]:
					var p := c + Vector3(side * (hx - 0.9), 0, lerpf(-hz + 1.5, hz - 1.5, t))
					b.box_mm(wood, p + Vector3(-0.35, 0, -0.6), p + Vector3(0.35, 0.45, 0.6), Color("#8a6a52"))
					b.sphere(Mats.get_mat("foliage"), p + Vector3(0, 0.6, 0), Vector3(0.35, 0.38, 0.55), 3, 7, Color(TownBuilder.GREENS[(i + int(side) + 1) % 5]))
		"billboard":
			var p := c + Vector3(0, 0, hz - 1.0)
			for lx in [-3.0, 3.0]:
				b.box_mm(metal, p + Vector3(lx - 0.1, 0, -0.1), p + Vector3(lx + 0.1, 3.2, 0.1), Color("#4f5560"))
			b.box_mm(Mats.get_mat("solid"), p + Vector3(-4.0, 2.4, -0.15), p + Vector3(4.0, 5.4, 0.0), Color("#f6efe0"))
			b.box_mm(Mats.get_mat("solid"), p + Vector3(-3.7, 2.7, -0.17), p + Vector3(3.7, 5.1, -0.15), Color(["#6ec6ff", "#f6a96b", "#8fe3b0", "#ff7eb6"][rng.randi() % 4]))
			_billboard_art(b, p, int(absf(c.x * 7.0 + c.z * 3.0 + top)))
		"antenna":
			var p := c + Vector3(hx * 0.6, 0, -hz * 0.5)
			b.cylinder(metal, Transform3D(Basis(), p), 0.08, 0.03, 5.5, 5, Color("#9aa3a8"))
			b.box_mm(metal, p + Vector3(-0.8, 4.2, -0.03), p + Vector3(0.8, 4.26, 0.03), Color("#9aa3a8"))
		"chimneys":
			for i in 2:
				var p := c + Vector3(rng.randf_range(-hx + 1.0, hx - 1.0), 0, rng.randf_range(-hz + 1.0, hz - 1.0))
				b.box_mm(Mats.get_mat("brick"), p + Vector3(-0.4, 0, -0.4), p + Vector3(0.4, 1.6, 0.4), Color("#b4654a"))


## Phones, far away: plain blocks with a darker band per storey.
func _build_far(b: MeshBuilder) -> void:
	var solid := Mats.get_mat("solid")
	for lot in lots:
		var r: Rect2 = lot.rect
		var top := lot_top(lot)
		var wall: Color = lot.wall
		if lot.brick:
			wall = wall.lerp(Color("#b5674c"), 0.6)
		b.box_mm(solid, Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, top, r.end.y), wall, 63 - 8)


func _build_colliders() -> void:
	for lot in lots:
		var r: Rect2 = lot.rect
		var top := lot_top(lot)
		var c := Vector3(r.get_center().x, 0, r.get_center().y)
		if lot.has("hollow"):
			var y0 := storey_floor(lot, lot.hollow.storey)
			var y1 := storey_floor(lot, lot.hollow.storey + lot.hollow.floors)
			add_box("wall", c + Vector3(0, y0 * 0.5, 0), Vector3(r.size.x, y0, r.size.y))
			add_box("wall", c + Vector3(0, (y1 + top) * 0.5, 0), Vector3(r.size.x, top - y1, r.size.y))
		elif (lot.get("tunnel", {}) as Dictionary).is_empty():
			add_box("wall", c + Vector3(0, top * 0.5, 0), Vector3(r.size.x, top, r.size.y))
		else:
			for part in tunnel_parts(lot):
				add_box("wall", part.get_center(), part.size)
			for part in divider_parts(lot):
				add_box("furniture", part.get_center(), part.size)
			var t: Dictionary = lot.tunnel
			for end in [[r.end.y, t.get("closed_in", [])], [r.position.y, t.get("closed_out", [])]]:
				for cx in end[1]:
					var zg: float = end[0] - END_WALL * 0.5 if end[0] > r.get_center().y else end[0] + END_WALL * 0.5
					add_box("glass", Vector3(float(t.x) + float(cx), _flat_y(t) + SILL + WIN_H * 0.5, zg), Vector3(WIN_W, WIN_H, 0.1))
			var lp: Variant = lamp_pos(lot)
			if lp != null:
				add_cylinder("lamp", lp - Vector3(0, 0.55, 0), 0.42, 0.6)
		if lot.get("parapet", true):
			for e in _parapets(r, top):
				add_box("wall", (e[0] + e[1]) * 0.5 + Vector3(0, 0.03, 0), e[1] - e[0] + Vector3(0, 0.06, 0))
		var hx := r.size.x * 0.5
		var hz := r.size.y * 0.5
		if int(lot.get("fire_face", -1)) >= 0:
			for p: AABB in fire_platforms(r, int(lot.fire_face), int(lot.storeys)):
				# The platform and its railing.
				add_box("wall", p.get_center() + Vector3(0, 0.45, 0), p.size + Vector3(0, 0.9, 0))
		for f in lot.get("roof", []):
			match str(f):
				"tank": add_cylinder("post", c + Vector3(-hx * 0.45, top, hz * 0.4), 1.6, 6.25)
				"hut": add_box("wall", c + Vector3(hx * 0.4, top + 1.33, hz * 0.35), Vector3(3.0, 2.65, 2.6))
				"billboard": add_box("wall", c + Vector3(0, top + 2.7, hz - 1.0), Vector3(8.2, 5.4, 0.4))


func _draw_distance() -> float:
	return 700.0
