class_name SnowBuilder
extends TownBuilder
## Builds Snowpeak Mountain (SnowTerrain has the ground): a hut at the summit, the slalom slope and
## the big ledge, fir woods, the avalanche tunnel, the ski lodge, the ice gorge with its cave, the
## frozen waterfall, a skating lake and a twinkling village with a very tall tree. Everything is
## placed by `s` (metres down the run) and `u` (metres right of its middle).

const PEDESTRIAN := preload("res://scenes/ambient/pedestrian.tscn")
const ICE_ARCHES := [[1042.0, 8.6, 1.5], [1086.0, 6.0, 1.7], [1130.0, 8.8, 1.4]]
const LODGE_YAW := PI * 0.5
## The lodge's sun deck (Flight 1 lands here) and its upper balcony (Flight 2 starts here).
const DECK := Vector3(892.0, 15.0, 0.7)
const BALCONY := Vector3(906.0, 23.5, 7.4)
const CLIFF_HUT := Vector2(1396.0, 15.5)
const TREE_S := 1884.0
const WALLS := ["#f3e6cf", "#eed9b6", "#e9c9a8", "#d8dfe2", "#f0d9c8"]
const TIMBER := ["#8a5a3c", "#7a4d34", "#9a6a45", "#6f4a38"]
const SHUTTERS := ["#b8433a", "#3f7d5a", "#35618c", "#c98a2d"]
const LIGHTS := [Color("#ffcf5a"), Color("#ff6b5a"), Color("#6fd08c"), Color("#6fb6ff"), Color("#ff9ed0")]

var _chunks := {}           # chunk -> MeshBuilder of plain scenery
var _smoke := PackedVector3Array()
var _bulbs: Array = []      # [position, colour, size]
var _cable := PackedVector3Array()
var _cable_len := PackedFloat32Array()
var _cabins: Array[Node3D] = []
var _ride := 0.0
var _snow_mat: ShaderMaterial
var _ice_mat: ShaderMaterial
var _ground_mat: ShaderMaterial   # the snow, with pistes and ski tracks


func _init() -> void:
	map_id = "snow"
	build_steps = 16


func build() -> void:
	if is_built:
		return
	Terrain.map = "snow"
	rng.seed = SEED + 29
	_collect_keepouts()
	batcher = Batcher.new()
	batcher.name = "Instances"
	add_child(batcher)
	_environment()
	_mood()
	_make_mats()
	await _step_yield()
	await _s_ground()
	_s_peaks()
	await _step_yield()
	_s_summit()
	_s_slalom()
	_s_ledge()
	await _step_yield()
	_s_forest()
	await _step_yield()
	_s_tunnel()
	_s_lodge()
	await _step_yield()
	_s_gorge()
	await _step_yield()
	_s_cave()
	_s_icefall()
	await _step_yield()
	_s_lake()
	_s_village()
	await _step_yield()
	_s_square()
	_s_cable_car()
	_s_life()
	for k in _chunks:
		add_child((_chunks[k] as MeshBuilder).build_instance("Scenery_%d" % k))
	_chunks.clear()
	_build_bulbs()
	_clouds_build()
	for c in _clouds:
		# A layer of cloud around the upper slopes: the summit looks out over it.
		var s := rng.randf_range(-250.0, 1900.0)
		c.position = Vector3(rng.randf_range(-400.0, 400.0), SnowTerrain.floor_y(s) + rng.randf_range(45.0, 150.0), -s)
	await _step_yield()
	_sun_effects()
	_beams.custom_aabb = AABB(Vector3(-200, 0, -900), Vector3(400, 700, 1000))
	add_child(Snowfall.new())
	batcher.finalize()
	_on_quality(Settings.quality)
	build_progress = 1.0
	is_built = true
	built.emit()


func _process(delta: float) -> void:
	super(delta)
	_ride += delta * 4.0
	for i in _cabins.size():
		_place_cabin(_cabins[i], _ride + i * _cable_len[-1] * 2.0 / _cabins.size())


# --- Light and air ---------------------------------------------------------------------------

func set_time_of_day(mode: String) -> void:
	super(mode)
	if world_env:
		_mood()


## Crisp mountain air: a deeper sky and a cool haze (golden hour's low sun stays).
func _mood() -> void:
	var dusk := time_of_day == "dusk"
	var env := world_env.environment
	_sky_mat.sky_top_color = Color("#1c2a5c") if dusk else Color("#3f7fd0")
	_sky_mat.sky_horizon_color = Color("#d98a86") if dusk else Color("#f6d9c4")
	_sky_mat.ground_horizon_color = _sky_mat.sky_horizon_color
	_sky_mat.ground_bottom_color = Color("#3a3f66") if dusk else Color("#b9c6dd")
	env.fog_light_color = Color("#5f629a") if dusk else Color("#d5dcec")
	env.fog_depth_begin = 90.0
	env.fog_depth_end = 520.0 if dusk else 760.0
	env.ambient_light_energy = 0.75 if dusk else 0.85
	sun.light_energy = 0.75 if dusk else 1.75
	# Plain soft shadows: the distance-softened kind costs 12 ms a frame between the ice walls.
	sun.light_angular_distance = 0.0
	env.tonemap_exposure = 1.05 if dusk else 0.86


func _make_mats() -> void:
	var fast := FastNoiseLite.new()
	fast.seed = 12
	fast.frequency = 0.02
	fast.fractal_octaves = 4
	var img := fast.get_seamless_image(256, 256)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_snow_mat = ShaderMaterial.new()
	_snow_mat.shader = load("res://shaders/snow.gdshader")
	_snow_mat.set_shader_parameter("noise_tex", tex)
	_ground_mat = _snow_mat.duplicate() as ShaderMaterial
	_ground_mat.set_shader_parameter("tracks", 1.0)
	_ice_mat = ShaderMaterial.new()
	_ice_mat.shader = load("res://shaders/ice.gdshader")
	_ice_mat.set_shader_parameter("noise_tex", tex)


# --- Small helpers ----------------------------------------------------------------------------

func _at(s: float, u: float, up := 0.0) -> Vector3:
	var c := SnowTerrain.centre(s)
	return Vector3(c + u, SnowTerrain.ground_height(c + u, -s) + up, -s)


## Axes of the run at s: -Z down the run, +X to its right.
func _along(s: float) -> Basis:
	return Basis(Vector3.UP, SnowTerrain.yaw(s))


func _mb(s: float) -> MeshBuilder:
	var k := int(floor(s / 120.0))
	if not _chunks.has(k):
		_chunks[k] = MeshBuilder.new()
	return _chunks[k]


## A finished shape that the plane bumps into exactly where it is drawn.
func _solid(b: MeshBuilder, kind: String, node_name: String, shadows := true) -> MeshInstance3D:
	var mi := b.build_instance(node_name, shadows)
	add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("kind", kind)
	var cs := CollisionShape3D.new()
	var shape := mi.mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)
	return mi


func _bulb(p: Vector3, i: int, size := 0.11) -> void:
	_bulbs.append([p, LIGHTS[i % LIGHTS.size()], size])


## Coloured lights along a line from a to b, sagging a little.
func _light_string(a: Vector3, b: Vector3, sag := 0.5, gap := 0.9) -> void:
	var n := maxi(2, int(a.distance_to(b) / gap))
	for i in n + 1:
		var t := float(i) / n
		_bulb(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0), i)


func _build_bulbs() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	sph.radial_segments = 6
	sph.rings = 3
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/twinkle.gdshader")
	sph.material = m
	mm.mesh = sph
	mm.instance_count = _bulbs.size()
	for i in _bulbs.size():
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * float(_bulbs[i][2])), _bulbs[i][0]))
		mm.set_instance_color(i, _bulbs[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.name = "Lights"
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)


## A snow-laden fir. Returns false when a flight passes too close.
func _fir(s: float, u: float, size: float, solid := true) -> bool:
	var p := _at(s, u, -0.15)
	var r := 2.0 * size
	var top := 7.6 * size
	if _blocks_route(p, p.y + top, r * 0.75):
		return false
	if absf(s - DECK.x) < 20.0 and u > 2.0 and u < 46.0:
		return false
	var tone := rng.randf_range(0.86, 1.06)
	var handles := [batcher.add("snow_fir", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.92, 1.15), size)), p), Color(tone, tone, tone))]
	if not solid:
		return true
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("kind", "tree")
	body.position = p
	for part in [[0.75, 1.55, 2.6], [0.42, 1.0, 5.2]]:
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = part[1] * size * 0.8
		cyl.height = 2.6 * size
		cs.shape = cyl
		cs.position = Vector3(0, part[2] * size, 0)
		body.add_child(cs)
	add_child(body)
	trees.append({"pos": p, "top": p.y + top, "radius": r, "handles": handles, "body": body})
	return true


func _drift(s: float, u: float, size: Vector3) -> void:
	# Lies along the slope: a low mound that leans with the ground.
	var c := _at(s, u, -size.y * 0.4)
	var fall := SnowTerrain.floor_y(s - 1.0) - SnowTerrain.floor_y(s + 1.0)
	var rings := []
	for i in 7:
		var f := i / 6.0
		var r := maxf(acos(sqrt(f)) / (PI * 0.5), 0.02)   # bell-shaped: a flared foot, a rounded top
		var ring := MeshBuilder.ring(c + Vector3(0, f * size.y, 0), size.x * r, size.z * r, 14)
		for k in ring.size():
			ring[k].y += (ring[k].z - c.z) * fall * 0.5
		rings.append(ring)
	_mb(s).loft(_snow_mat, rings, Color(0, 0, 0.5))


func _rock(s: float, u: float, size: float) -> void:
	var b := _mb(s)
	var c := _at(s, u, size * 0.2)
	var rings := []
	var turn := rng.randf() * TAU
	for k in 5:
		var f := k / 4.0
		var ring := MeshBuilder.ring(c + Vector3(0, (f - 0.4) * size * 1.3, 0), size * sin(PI * (0.2 + 0.68 * f)) * 1.1, size * sin(PI * (0.2 + 0.68 * f)) * 0.85, 9, 2.6, Basis(Vector3.UP, turn))
		for i in ring.size():
			ring[i] += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * size * 0.1
		rings.append(ring)
	b.loft(_snow_mat, rings, Color(1, 0, 0.45))


# --- The mountain ----------------------------------------------------------------------------

func _s_ground() -> void:
	var step := 4.0
	var rows := int((SnowTerrain.S1 - 12.0 - (SnowTerrain.S0 + 8.0)) / step)
	var knots := [0.0, 0.33, 0.66, 1.0]
	var rise := [0.12, 0.25, 0.4, 0.55, 0.7, 0.85, 1.0]
	var out := [7.0, 16.0, 28.0, 45.0, 68.0, 100.0, 140.0, 190.0, 260.0, 340.0]
	var cols := (knots.size() - 1 + rise.size() + out.size()) * 2 + 1
	var mid := cols / 2
	var pos := []
	for r in rows + 1:
		var s := SnowTerrain.S0 + 8.0 + r * step
		var c := SnowTerrain.centre(s)
		var w := SnowTerrain.half_width(s)
		var run := SnowTerrain.wall_run(s)
		var row := PackedVector3Array()
		row.resize(cols)
		for j in mid + 1:
			var d := 0.0
			if j < knots.size():
				d = w * knots[j]
			elif j < knots.size() + rise.size():
				d = w + run * rise[j - knots.size()]
			else:
				d = w + run + out[j - knots.size() - rise.size()]
			for side in [-1, 1]:
				var x: float = c + side * d
				row[mid + side * j] = Vector3(x, SnowTerrain.ground_height(x, -s), -s)
		pos.append(row)
		if r % 140 == 139:
			await _step_yield()
	var per := 30
	var r0 := 0
	while r0 < rows:
		var r1 := mini(r0 + per, rows)
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var uvs := PackedVector2Array()
		var idx := PackedInt32Array()
		for r in range(r0, r1 + 1):
			var s := SnowTerrain.S0 + 8.0 + r * step
			for j in cols:
				var p: Vector3 = pos[r][j]
				verts.append(p)
				var dx: Vector3 = pos[r][mini(j + 1, cols - 1)] - pos[r][maxi(j - 1, 0)]
				var dz: Vector3 = pos[maxi(r - 1, 0)][j] - pos[mini(r + 1, rows)][j]
				normals.append(dz.cross(dx).normalized())
				# Metres right of the middle, metres down the run: for the pistes and ski tracks.
				uvs.append(Vector2(p.x - SnowTerrain.centre(s), s))
				colors.append(_ground_tint(s, absf(p.x - SnowTerrain.centre(s)), p))
		for r in r1 - r0:
			for j in cols - 1:
				var a := r * cols + j
				var c2 := a + cols
				idx.append_array([a, c2 + 1, a + 1, a, c2, c2 + 1])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, _ground_mat)
		var mi := MeshInstance3D.new()
		mi.name = "Ground_%d" % r0
		mi.mesh = mesh
		add_child(mi)
		r0 = r1


## How the ground is painted at s, `d` metres from the middle: (rock, ice, tone).
func _ground_tint(s: float, d: float, p: Vector3) -> Color:
	var w := SnowTerrain.half_width(s)
	var ice := 0.0
	var gorge := smoothstep(1000.0, 1030.0, s) * (1.0 - smoothstep(1425.0, 1450.0, s))
	# Walls of the gorge: blue ice low down, rock and snow above.
	ice = gorge * smoothstep(w - 1.0, w + 1.5, d) * (1.0 - smoothstep(SnowTerrain.floor_y(s) + 16.0, SnowTerrain.floor_y(s) + 27.0, p.y)) * 0.9
	ice = maxf(ice, smoothstep(1398.0, 1408.0, s) * (1.0 - smoothstep(1436.0, 1446.0, s)) * (1.0 - smoothstep(8.0, 15.0, d)))
	var lake := Vector2((s - (SnowTerrain.LAKE.x + SnowTerrain.LAKE.y) * 0.5) / 54.0, d / 44.0).length()
	ice = maxf(ice, 1.0 - smoothstep(0.92, 1.02, lake))
	# A groomed piste down the middle of the upper slope, and a soft shadow at the foot of the walls.
	var tone := 0.5 - 0.07 * (1.0 - smoothstep(0.0, 6.0, absf(d - w - 1.0)))
	return Color(1.0 - smoothstep(1590.0, 1640.0, s) * 0.7, clampf(ice, 0.0, 1.0), tone)


## The great peaks around the horizon.
func _s_peaks() -> void:
	var b := MeshBuilder.new()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	m.disable_fog = true
	var r := RandomNumberGenerator.new()
	r.seed = 88
	for i in 46:
		var s := -500.0 + i * 66.0 + r.randf_range(-30.0, 30.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var far := r.randf_range(0.0, 1.0)
		var base := Vector3(side * lerpf(520.0, 1000.0, far), SnowTerrain.floor_y(clampf(s, 0.0, 1900.0)) * 0.55 - 160.0, -s)
		_peak(b, m, r, base, lerpf(430.0, 800.0, far) * r.randf_range(0.8, 1.2), r.randf_range(230.0, 380.0), far)
	for i in 9:
		# Down the valley beyond the village, and behind the summit.
		_peak(b, m, r, Vector3(-560.0 + i * 140.0, -140.0, -2700.0 - r.randf_range(0.0, 300.0)), r.randf_range(380.0, 700.0), 330.0, 0.8)
	var mi := b.build_instance("Peaks", false)
	add_child(mi)


func _peak(b: MeshBuilder, m: Material, r: RandomNumberGenerator, base: Vector3, h: float, rad: float, far: float) -> void:
	# A craggy cone: ridges run down from the top, with snow above a ragged line and in the gullies.
	var haze := Color("#c9d5ec")
	var snow := Color("#f2f6fd").lerp(haze, 0.1 + far * 0.35)
	var rock := Color("#8088a6").lerp(haze, 0.3 + far * 0.35)
	rad = maxf(rad, h * 0.8)
	var n := 26
	var rows := 9
	var off := r.randf() * 100.0
	var noise := FastNoiseLite.new()
	noise.seed = r.randi() % 1000
	noise.frequency = 0.22
	var grid := []
	for k in rows + 1:
		var f := float(k) / rows
		var row := PackedVector3Array()
		for i in n:
			var a := TAU * (i + 1.5 * noise.get_noise_2d(i * 2.3 + off, k * 5.0)) / n
			var crag := noise.get_noise_3d(sin(a) * 9.0 + off, f * 13.0, cos(a) * 9.0)
			var ridge := 1.0 + 0.4 * noise.get_noise_2d(sin(a) * 9.0 + off, cos(a) * 9.0)
			var rr := rad * pow(1.0 - f, 1.25) * ridge * (1.0 + crag * 0.6)
			row.append(base + Vector3(sin(a) * rr, h * (f + crag * 0.09 * (1.0 - f)), cos(a) * rr))
		grid.append(row)
	for k in rows:
		for i in n:
			var j := (i + 1) % n
			var p0: Vector3 = grid[k][i]
			var p1: Vector3 = grid[k][j]
			var p2: Vector3 = grid[k + 1][j]
			var p3: Vector3 = grid[k + 1][i]
			for t in [[p0, p1, p2], [p0, p2, p3]]:
				var nrm: Vector3 = ((t[1] - t[0]) as Vector3).cross(t[2] - t[0]).normalized()
				var line := 0.34 + 0.35 * noise.get_noise_2d(i * 1.7 + off, k * 2.0)
				var white := clampf(((k + 0.5) / rows - line) * 5.0, 0.0, 1.0) * clampf(0.55 + nrm.y * 0.9, 0.0, 1.0)
				b.tri(m, t[0], t[1], t[2], rock.lerp(snow, white))


# --- Summit, slalom and the ledge ---------------------------------------------------------------

func _s_summit() -> void:
	# A little refuge behind the start.
	_chalet(-13.0, -9.5, 0.6 - PI * 0.5, 6.0, 7.0, 1, false)
	var b := _mb(0.0)
	var red := Color("#c8423b")
	# The start gate.
	for u: float in [-5.5, 5.5]:
		b.cylinder(Mats.get_mat("wood"), Transform3D(Basis(), _at(9.0, u, -0.3)), 0.16, 0.13, 6.6, 8, Color("#8a5a3c"), true, true)
		_static_cyl("post", _at(9.0, u, -0.3), 0.16, 6.6)
	var g := _at(9.0, 0.0, 6.0)
	b.box_at(Mats.get_mat("solid"), g, Vector3(11.4, 1.3, 0.12), red)
	b.box_at(Mats.get_mat("solid"), g + Vector3(0, 0.75, 0), Vector3(11.8, 0.22, 0.4), Color("#f4f8ff"))
	_static_box("banner", g, Vector3(11.4, 1.3, 0.2))
	var l := Label3D.new()
	l.text = "SNOWPEAK"
	l.font = UIKit.display_font()
	l.font_size = 150
	l.pixel_size = 0.0068
	l.outline_size = 0
	l.modulate = Color("#fff8ea")
	for face in [0.0, PI]:
		var t := l.duplicate() as Label3D
		t.position = g + Vector3(0, -0.02, 0.08 if face == 0.0 else -0.08)
		t.rotation.y = face
		add_child(t)
	l.free()
	# Cairn with a flag on the very top, skis standing in the snow.
	for i in 5:
		_rock(-26.0 + i * 0.7, 6.0 + sin(i * 2.0) * 1.4, 1.6 - i * 0.2)
	for i in 4:
		var p := _at(-6.0, 7.0 + i * 0.5, -0.2)
		b.box(Mats.get_mat("solid"), Transform3D(Basis(Vector3.FORWARD, 0.06 * (i - 1.5)), p + Vector3(0, 0.9, 0)), Vector3(0.1, 1.9, 0.03), Color(["#c8423b", "#2f6f8f", "#f2c14e", "#3f7d5a"][i]))
	for k in 24:
		_rock(rng.randf_range(-60.0, 110.0), [-1.0, 1.0][k % 2] * rng.randf_range(20.0, 46.0), rng.randf_range(0.8, 3.0))


func _s_slalom() -> void:
	var b_flag := Mats.get_mat("cloth_wind")
	var k := 0
	for s: float in [70.0, 118.0, 160.0, 208.0, 256.0, 304.0, 352.0]:
		var ln := SnowTerrain.line(s)
		var col := Color("#d8433a") if k % 2 == 0 else Color("#2f7fc0")
		var b := _mb(s)
		var bas := _along(s)
		for side: float in [-1.0, 1.0]:
			# A tall gate either side of the racing line: two poles and a banner between them.
			var u: float = ln.x + side * 6.2
			for q: float in [0.0, 1.5]:
				var p := _at(s, u + side * q, -0.2)
				b.cylinder(Mats.get_mat("solid"), Transform3D(Basis(), p), 0.05, 0.05, 3.4, 6, col, true, true)
				_static_cyl("post", p, 0.06, 3.4)
			var c := _at(s, u + side * 0.75)
			var x := bas.x * 0.75
			b.quad(b_flag, c - x + Vector3(0, 1.9, 0), c + x + Vector3(0, 1.9, 0), c + x + Vector3(0, 3.0, 0), c - x + Vector3(0, 3.0, 0), Color(col, 0.35))
			b.quad(b_flag, c + x + Vector3(0, 1.9, 0), c - x + Vector3(0, 1.9, 0), c - x + Vector3(0, 3.0, 0), c + x + Vector3(0, 3.0, 0), Color(col, 0.35))
		k += 1
	# Firs thickening down the slope, never in the racing line.
	for i in 170:
		var s := lerpf(100.0, 412.0, pow(rng.randf(), 0.75))
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var w := SnowTerrain.half_width(s)
		_fir(s, side * (w + rng.randf_range(-3.0, 34.0)), rng.randf_range(0.75, 1.5), true)
	for i in 26:
		var s := rng.randf_range(120.0, 400.0)
		_rock(s, (-1.0 if i % 2 == 0 else 1.0) * (SnowTerrain.half_width(s) + rng.randf_range(2.0, 20.0)), rng.randf_range(0.8, 2.6))
	for i in 30:
		var s := rng.randf_range(40.0, 400.0)
		_drift(s, (-1.0 if i % 2 == 0 else 1.0) * (SnowTerrain.half_width(s) * rng.randf_range(0.75, 1.0)), Vector3(rng.randf_range(2.0, 5.0), rng.randf_range(0.6, 1.4), rng.randf_range(2.0, 4.0)))


## The ski jump: a timber ramp off the edge of the great ledge, and warning signs.
func _s_ledge() -> void:
	var b := MeshBuilder.new()
	var wood := Mats.get_mat("wood")
	var pts := []
	for i in 11:
		var s := 372.0 + i * 3.6
		var f := i / 10.0
		pts.append([s, 0.1 + 2.5 * f * f])
	for i in 10:
		var a: Array = pts[i]
		var c: Array = pts[i + 1]
		var pa := _at(a[0], 0.0, a[1])
		var pc := _at(c[0], 0.0, c[1])
		var d := pc - pa
		var bas := Basis.looking_at(d.normalized(), Vector3.UP)
		b.box(wood, Transform3D(bas, (pa + pc) * 0.5 - Vector3(0, 0.12, 0)), Vector3(6.4, 0.2, d.length() + 0.05), Color("#9a6a45"))
		b.box(_snow_mat, Transform3D(bas, (pa + pc) * 0.5 + bas.y * 0.03), Vector3(5.4, 0.14, d.length() + 0.05), Color(0, 0, 0.52))
		if i % 2 == 1:
			for u: float in [-2.8, 2.8]:
				var foot := _at(c[0], u, -0.4)
				b.cylinder(wood, Transform3D(Basis(), foot), 0.14, 0.14, maxf(0.3, pc.y - foot.y), 6, Color("#7a4d34"), false, true)
			b.box(Mats.get_mat("solid"), Transform3D(bas, pc + bas.x * 3.3 + bas.y * 0.35), Vector3(0.12, 0.7, 0.12), Color("#c8423b"))
			b.box(Mats.get_mat("solid"), Transform3D(bas, pc - bas.x * 3.3 + bas.y * 0.35), Vector3(0.12, 0.7, 0.12), Color("#c8423b"))
	_solid(b, "wall", "SkiJump")
	for u: float in [-15.0, 15.0]:
		var p := _at(396.0, u)
		var m := _mb(396.0)
		m.cylinder(wood, Transform3D(Basis(), p), 0.09, 0.09, 2.6, 6, Color("#7a4d34"))
		m.box_at(Mats.get_mat("solid"), p + Vector3(0, 2.3, 0.1), Vector3(1.5, 1.1, 0.08), Color("#f2c14e"), 0.0)
		m.box_at(Mats.get_mat("solid"), p + Vector3(0, 2.42, 0.16), Vector3(0.16, 0.5, 0.05), Color("#3a2a20"))
		m.box_at(Mats.get_mat("solid"), p + Vector3(0, 2.02, 0.16), Vector3(0.16, 0.16, 0.05), Color("#3a2a20"))
	# Icicles and boulders along the cliff.
	for i in 22:
		var u := rng.randf_range(-30.0, 30.0)
		if absf(u) < 5.0:
			continue
		_rock(rng.randf_range(412.0, 436.0), u, rng.randf_range(1.0, 3.2))


# --- The woods, the tunnel and the lodge ----------------------------------------------------------

func _s_forest() -> void:
	# Trees stand in the run itself here: the racing line threads through them.
	for i in 640:
		var s := rng.randf_range(446.0, 688.0)
		var w := SnowTerrain.half_width(s)
		var u := rng.randf_range(-w - 32.0, w + 32.0)
		if absf(u - SnowTerrain.line(s).x) < 6.8:
			continue
		if absf(u) < w and rng.randf() < 0.45:
			continue
		_fir(s, u, rng.randf_range(0.8, 1.55), absf(u) < w + 12.0)
	# Great fallen trunks to fly under.
	for t in [[520.0, 0.12], [608.0, -0.1]]:
		var s: float = t[0]
		var ln := SnowTerrain.line(s)
		var b := MeshBuilder.new()
		var a := _at(s, ln.x - 11.0, 6.6)
		var c := _at(s + 2.0, ln.x + 11.0, 8.2)
		var rings := []
		for i in 9:
			var f := i / 8.0
			var ax := (c - a).normalized()
			var side := ax.cross(Vector3.UP).normalized()
			rings.append(MeshBuilder.ring(a.lerp(c, f), lerpf(0.95, 0.6, f), lerpf(0.95, 0.6, f), 10, 2.0, Basis(side, ax, side.cross(ax))))
		b.loft(Mats.get_mat("wood"), rings, Color("#7a5a45"))
		for i in 7:
			var p := a.lerp(c, (i + 0.5) / 7.0)
			b.sphere(_snow_mat, p + Vector3(0, 0.72, 0), Vector3(1.9, 0.42, 0.85), 5, 9, Color(0, 0, 0.52))
		_solid(b, "tree", "FallenTrunk")
		# The banks they rest on.
		_drift(s, ln.x - 13.0, Vector3(8.5, 10.6, 8.0))
		_drift(s + 2.0, ln.x + 13.0, Vector3(8.5, 13.0, 8.0))
	for i in 34:
		var s := rng.randf_range(446.0, 690.0)
		var u := rng.randf_range(-34.0, 34.0)
		if absf(u - SnowTerrain.line(s).x) > 8.0:
			_rock(s, u, rng.randf_range(0.7, 2.0))
	for i in 90:
		var s := rng.randf_range(690.0, 1000.0)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		_fir(s, side * (SnowTerrain.half_width(s) + rng.randf_range(4.0, 40.0)), rng.randf_range(0.8, 1.5))


## The avalanche gallery: a timber roof built against the hill, open to the valley on one side.
func _s_tunnel() -> void:
	var b := MeshBuilder.new()
	var wood := Mats.get_mat("wood")
	var stone := Mats.get_mat("stone")
	var s := SnowTerrain.TUNNEL.x
	var half := 5.4
	var tall := 6.2
	while s < SnowTerrain.TUNNEL.y - 0.1:
		var a := SnowTerrain.at(s)
		var c := SnowTerrain.at(s + 4.0)
		var d := c - a
		var bas := Basis.looking_at(d.normalized(), Vector3.UP)
		var mid := (a + c) * 0.5
		var ln := d.length() + 0.1
		var up := bas.y
		# Back wall, roof planks, snow on top.
		b.box(stone, Transform3D(bas, mid - bas.x * (half + 0.35) + up * 1.2), Vector3(0.7, 3.4, ln), Color("#b9b4b8"))
		b.box(wood, Transform3D(bas, mid - bas.x * (half + 0.2) + up * 4.6), Vector3(0.3, 3.5, ln), Color("#8a6248"))
		b.box(wood, Transform3D(bas, mid + up * (tall + 0.15)), Vector3(half * 2.0 + 2.2, 0.25, ln), Color("#7d5740"))
		b.box(_snow_mat, Transform3D(bas, mid + up * (tall + 0.75)), Vector3(half * 2.0 + 2.6, 0.95, ln), Color(0, 0, 0.5))
		# Posts, braces and beams, a low wall on the open side.
		for u in [-half + 0.2, half + 0.1]:
			b.box(wood, Transform3D(bas, a + bas.x * u + Vector3(0, tall * 0.5, 0)), Vector3(0.42, tall, 0.42), Color("#6f4a38"))
		b.box(wood, Transform3D(bas, a + up * (tall - 0.25)), Vector3(half * 2.0 + 0.6, 0.42, 0.42), Color("#6f4a38"))
		for sd: float in [-1.0, 1.0]:
			b.box(wood, Transform3D(bas * Basis(Vector3.BACK, sd * PI * 0.25), a + bas.x * sd * (half - 1.0) + up * (tall - 1.2)), Vector3(0.24, 2.4, 0.24), Color("#6f4a38"))
		b.box(stone, Transform3D(bas, mid + bas.x * (half + 0.2) + up * 0.4), Vector3(0.6, 1.4, ln), Color("#b9b4b8"))
		if int(s) % 12 < 4:
			_bulbs.append([a + up * (tall - 0.7), Color("#ffd27a"), 0.16])
		s += 4.0
	_solid(b, "wall", "AvalancheTunnel")
	# Snow piled against the hill side, over the roof edge.
	for k in 9:
		_drift(704.0 + k * 10.5, -11.5, Vector3(6.0, 7.6, 7.0))


## The ski lodge on its plateau: deck, flags, a fire pit and racks of skis.
func _s_lodge() -> void:
	var s := SnowTerrain.LODGE
	_chalet(s, 33.0, LODGE_YAW, 17.0, 12.0, 3, true)
	var b := MeshBuilder.new()
	var wood := Mats.get_mat("wood")
	var c := _at(DECK.x, DECK.y)
	var top := SnowTerrain.at(DECK.x, DECK.y, DECK.z)
	# Sun deck in front, just above the snow.
	b.box_mm(wood, Vector3(top.x - 4.4, c.y - 1.6, top.z - 9.0), Vector3(top.x + 3.2, top.y - 0.06, top.z + 4.2), Color("#b07a4f"))
	for i in 12:
		b.box_mm(wood, Vector3(top.x - 4.4, top.y - 0.06, top.z - 9.0 + i * 1.1), Vector3(top.x + 3.2, top.y, top.z - 9.0 + i * 1.1 + 1.03), Color("#b9855a") if i % 2 == 0 else Color("#a97650"))
	# The upper balcony the kid throws from.
	var bal := SnowTerrain.at(BALCONY.x, BALCONY.y, BALCONY.z)
	b.box_mm(wood, bal + Vector3(-1.5, -0.24, -3.4), bal + Vector3(4.4, 0.0, 3.4), Color("#a97650"))
	for z: float in [-3.2, 3.2]:
		b.box_mm(wood, Vector3(bal.x - 1.3, c.y - 0.5, bal.z + z - 0.12), Vector3(bal.x - 1.06, bal.y - 0.2, bal.z + z + 0.12), Color("#6f4a38"))
	for z: float in [-3.35, 3.35]:
		b.box_mm(wood, bal + Vector3(-1.5, 0.85, z - 0.05), bal + Vector3(4.2, 0.95, z + 0.05), Color("#7a4d34"))
		for i in 7:
			b.box_mm(wood, bal + Vector3(-1.45 + i * 0.9, 0.0, z - 0.04), bal + Vector3(-1.37 + i * 0.9, 0.9, z + 0.04), Color("#7a4d34"))
	_solid(b, "wall", "LodgeDeck")
	_light_string(bal + Vector3(-1.5, 3.0, -7.5), bal + Vector3(-1.5, 3.0, 7.5), 0.6)
	var m := _mb(s)
	for i in 6:
		var p := _at(DECK.x - 5.0, 24.0 + i * 1.1)
		m.box_at(Mats.get_mat("solid"), p + Vector3(0, 0.9, 0), Vector3(0.12, 1.9, 0.04), Color(["#c8423b", "#2f6f8f", "#f2c14e", "#3f7d5a", "#cb6ea6", "#e0803a"][i]))
	for i in 5:
		var fp := _at(840.0 + i * 7.0, 30.0)
		m.cylinder(Mats.get_mat("metal"), Transform3D(Basis(), fp), 0.05, 0.05, 6.0, 6, Color("#e8ecf2"))
		_static_cyl("post", fp, 0.06, 6.0)
		var fc := Color(["#c8423b", "#2f7fc0", "#f2c14e", "#3f9d6a", "#8a5ab8"][i])
		for flip: float in [1.0, -1.0]:
			var x := Vector3(0.0, 0.0, -1.6)
			var q := [fp + Vector3(0, 4.8, 0), fp + x + Vector3(0, 4.8, 0), fp + x + Vector3(0, 5.8, 0), fp + Vector3(0, 5.8, 0)]
			if flip < 0.0:
				q.reverse()
			m.quad(Mats.get_mat("cloth_wind"), q[0], q[1], q[2], q[3], Color(fc, 0.6))
	for i in 3:
		_snowman(884.0 + i * 9.0, -24.0 - (i % 2) * 5.0, 0.9 + 0.2 * i)
	_chalet(884.0, -36.0, -PI * 0.5, 9.0, 9.0, 2, true)
	_chalet(858.0, 40.0, PI * 0.5 + 0.3, 8.0, 8.0, 2, true)


# --- The ice gorge -------------------------------------------------------------------------------

func _s_gorge() -> void:
	# Natural arches from wall to wall.
	for a in ICE_ARCHES:
		_ice_arch(a[0], a[1], a[2])
	# Frozen falls running down the walls.
	for f in [[1062.0, -1.0], [1108.0, 1.0], [1150.0, -1.0], [1312.0, 1.0], [1368.0, -1.0]]:
		var s: float = f[0]
		var side: float = f[1]
		var b := _mb(s)
		for k in 7:
			var rings := []
			var sk := s + (k - 3) * 1.15
			var w := SnowTerrain.half_width(sk)
			for i in 9:
				var q := i / 8.0
				var u := side * (w + 7.4 - 6.4 * pow(q, 0.55))
				var r := (0.75 + 0.35 * sin(q * 9.0 + k * 1.7)) * (0.8 + q * 0.5)
				rings.append(MeshBuilder.ring(_at(sk, u, 0.1), r, r, 8, 2.0, Basis(Vector3.BACK, side * 0.5)))
			b.loft(_ice_mat, rings, Color(1, 1, 1, 0.8), [], true)
	# Crystals at the foot of the walls.
	for i in 40:
		var s := rng.randf_range(1012.0, 1392.0)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		_crystal(s, side * (SnowTerrain.half_width(s) + rng.randf_range(-0.2, 1.2)), rng.randf_range(0.7, 1.9), side)
	# The rope bridge.
	var b2 := MeshBuilder.new()
	var s0 := 1345.0
	var wood := Mats.get_mat("wood")
	var half := SnowTerrain.half_width(s0) + 3.2
	var deck := SnowTerrain.floor_y(s0) + 10.2
	var n := 26
	var cx := SnowTerrain.centre(s0)
	for i in n:
		var t := (i + 0.5) / n
		var x := lerpf(-half, half, t)
		var y := deck - 1.5 * 4.0 * t * (1.0 - t)
		b2.box_at(wood, Vector3(cx + x, y, -s0), Vector3(half * 2.0 / n * 0.86, 0.1, 1.7), Color("#9a6a45") if i % 3 else Color("#8a5a3c"))
	for sd: float in [-0.85, 0.85]:
		for lift: float in [0.0, 1.1]:
			var pts := PackedVector3Array()
			for i in 17:
				var t := i / 16.0
				pts.append(Vector3(cx + lerpf(-half, half, t), deck - 6.0 * t * (1.0 - t) + lift, -s0 + sd))
			b2.tube(Mats.get_mat("rope"), pts, 0.05, 4, Color("#d9c7a4"))
		for i in 13:
			var t := (i + 0.5) / 13.0
			b2.box_at(Mats.get_mat("rope"), Vector3(cx + lerpf(-half, half, t), deck - 6.0 * t * (1.0 - t) + 0.55, -s0 + sd), Vector3(0.05, 1.1, 0.05), Color("#d9c7a4"))
	_solid(b2, "bridge", "RopeBridge")


func _ice_arch(s: float, up: float, thick: float) -> void:
	var b := MeshBuilder.new()
	var w := SnowTerrain.half_width(s) + 6.5
	var c := SnowTerrain.at(s)
	var rings := []
	var r := RandomNumberGenerator.new()
	r.seed = int(s)
	var n := 15
	for i in n:
		var t := lerpf(-1.0, 1.0, i / float(n - 1))
		var p := c + Vector3(t * w, up + 2.6 * (1.0 - t * t) - 1.0, 0)
		var fat := thick * (1.0 + 0.9 * t * t) * r.randf_range(0.88, 1.14)
		var slope := -2.0 * t * 2.6 / w
		var ax := Vector3(1, slope, 0).normalized()
		rings.append(MeshBuilder.ring(p + Vector3(0, thick, 0), fat, fat * 1.5, 11, 2.3, Basis(ax.cross(Vector3.BACK), ax, Vector3.BACK)))
	b.loft(_ice_mat, rings, Color(1, 1, 1, 1))
	for i in 9:
		var t := r.randf_range(-0.75, 0.75)
		if absf(t * w - SnowTerrain.line(s).x) < 2.6:
			continue
		_icicle(b, c + Vector3(t * w, up + 2.6 * (1.0 - t * t) - 0.7, r.randf_range(-1.0, 1.0)), r.randf_range(0.7, 1.7), r.randf_range(0.14, 0.26))
	for i in 7:
		var t := lerpf(-0.8, 0.8, i / 6.0)
		b.sphere(_snow_mat, c + Vector3(t * w, up + 2.6 * (1.0 - t * t) - 1.0 + thick * 1.85, 0), Vector3(2.2, 0.5, thick * 1.35), 5, 9, Color(0, 0, 0.52))
	_solid(b, "ice", "IceArch")


func _icicle(b: MeshBuilder, top: Vector3, length: float, r: float) -> void:
	b.cylinder(_ice_mat, Transform3D(Basis(Vector3.RIGHT, PI), top), r, 0.0, length, 6, Color(1, 1, 1, 0.9), false, true)


func _crystal(s: float, u: float, size: float, lean: float) -> void:
	var b := _mb(s)
	var c := _at(s, u, -0.2)
	for k in 4:
		var bas := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.1, 0.6))
		var h := size * rng.randf_range(0.8, 1.6)
		var r := size * 0.2
		var xf := Transform3D(bas, c + Vector3(-lean * 0.2 * k, 0, rng.randf_range(-0.6, 0.6) * size))
		var tint := Color("#cfe6ff").lerp(Color("#d7c4ff"), rng.randf())
		b.cylinder(_ice_mat, xf, r * 0.8, r, h * 0.75, 6, tint, false)
		b.cylinder(_ice_mat, xf * Transform3D(Basis(), Vector3(0, h * 0.75, 0)), r, 0.0, h * 0.35, 6, tint, false)


## The ice cave: a vault over the gorge with pillars to weave round and holes that let the sun in.
func _s_cave() -> void:
	var b := MeshBuilder.new()
	var c0 := SnowTerrain.CAVE.x
	var c1 := SnowTerrain.CAVE.y
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.09
	var rows := []
	var n := 14
	var steps := int((c1 - c0) / 4.0)
	for r in steps + 1:
		var s := c0 + r * 4.0
		var c := SnowTerrain.at(s)
		var w := SnowTerrain.half_width(s) + 4.6
		var row := []
		for i in n + 1:
			var a := PI * i / n
			var bump := noise.get_noise_2d(s, i * 7.0) * 1.7
			row.append(c + Vector3(-cos(a) * (w + bump * 0.4), 2.5 + (10.4 + bump + 1.2 * sin(s * 0.09)) * sin(a), 0))
		rows.append(row)
	var holes := [[8, 5], [8, 6], [17, 8], [17, 9], [24, 6], [24, 7]]
	for r in steps:
		for i in n:
			if [r, i] in holes:
				continue
			# Seen from inside; the snow on top is a separate skin.
			var tint := Color(0.86, 0.95, 1.0, 1.0)
			b.quad(_ice_mat, rows[r][i], rows[r][i + 1], rows[r + 1][i + 1], rows[r + 1][i], tint)
			var up := Vector3(0, 1.6, 0)
			b.quad(_snow_mat, rows[r + 1][i] + up, rows[r + 1][i + 1] + up, rows[r][i + 1] + up, rows[r][i] + up, Color(0, 0, 0.5))
	# The mouths: thick lips of ice hung with icicles.
	for e: int in [0, steps]:
		var s := c0 + e * 4.0
		var rings := []
		for i in n + 1:
			var a := PI * i / n
			var p: Vector3 = rows[e][i]
			rings.append(MeshBuilder.ring(p + Vector3(0, 0.8, 0), 1.15 + 0.3 * sin(i * 2.4), 1.3, 9, 2.0, Basis(Vector3(-cos(a), sin(a), 0), Vector3(sin(a), cos(a), 0), Vector3.FORWARD)))
		b.loft(_ice_mat, rings, Color.WHITE)
		for i in range(3, n - 2):
			_icicle(b, (rows[e][i] as Vector3) + Vector3(0, 0.2, 0), 0.9 + 1.4 * absf(sin(i * 3.1 + e)), 0.22)
	# Pillars of ice.
	for pl in [[1212.0, -4.4, 1.25], [1252.0, 4.4, 1.35], [1232.0, 6.6, 0.8], [1192.0, 6.4, 0.9], [1274.0, -6.4, 0.9]]:
		var foot := SnowTerrain.at(pl[0], pl[1], -0.4)
		var rings := []
		for i in 10:
			var f := i / 9.0
			var rr: float = pl[2] * (0.62 + 1.5 * pow(absf(f - 0.52) * 2.0, 2.4)) * (1.0 + 0.08 * sin(i * 2.7))
			rings.append(MeshBuilder.ring(foot + Vector3(sin(i * 1.3) * 0.15, f * 13.4, cos(i * 1.7) * 0.15), rr, rr, 10, 2.0))
		b.loft(_ice_mat, rings, Color(1, 1, 1, 1))
	_solid(b, "ice", "IceCave")
	# Hanging icicles overhead (above the racing line's headroom) and glowing crystals below.
	for i in 60:
		var r := rng.randi_range(1, steps - 1)
		var k := rng.randi_range(3, n - 3)
		_icicle(_mb(c0 + r * 4.0), (rows[r][k] as Vector3) + Vector3(rng.randf_range(-0.6, 0.6), 0.2, rng.randf_range(-1.8, 1.8)), rng.randf_range(0.7, 2.6), rng.randf_range(0.12, 0.3))
	for i in 34:
		var s := rng.randf_range(c0 + 3.0, c1 - 3.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		_crystal(s, side * (SnowTerrain.half_width(s) + rng.randf_range(-0.6, 0.9)), rng.randf_range(0.7, 2.0), side)
	for i in 4:
		var l := OmniLight3D.new()
		l.light_color = Color("#8fd6ff") if i % 2 == 0 else Color("#c6b4ff")
		l.light_energy = 2.6
		l.omni_range = 19.0
		l.shadow_enabled = false
		l.position = SnowTerrain.at(c0 + 14.0 + i * 29.0, 3.5 if i % 2 == 0 else -3.5, 3.0)
		add_child(l)
	# Sunshine through the holes.
	var bm := MeshBuilder.new()
	var mat := Mats.additive(Color(1.0, 0.93, 0.78, 0.16))
	var to_sun := Vector3(0.62, 0.62, -0.5).normalized()
	for h: Array in [[8, 6], [17, 9], [24, 7]]:
		var top: Vector3 = ((rows[h[0]][h[1]] as Vector3) + (rows[h[0] + 1][h[1]] as Vector3)) * 0.5
		var low := top - to_sun * ((top.y - SnowTerrain.floor_y(-top.z)) / to_sun.y)
		var ax := (top - low).normalized()
		for k in 3:
			var side := ax.cross(Vector3(sin(k * 1.05), 0, cos(k * 1.05))).normalized()
			bm.quad(mat, low - side * 2.2, low + side * 2.2, top + side * 1.4, top - side * 1.4)
	add_child(bm.build_instance("CaveSun", false))


# --- Icefall, lake and village --------------------------------------------------------------------

func _s_icefall() -> void:
	# The frozen waterfall: long columns of ice pouring over the lip.
	var b := MeshBuilder.new()
	for k in 15:
		var u := (k - 7) * 1.9 + rng.randf_range(-0.4, 0.4)
		var rings := []
		for i in 13:
			var f := i / 12.0
			var s := lerpf(1397.0, 1443.0 + rng.randf_range(-2.0, 1.0), f)
			var r := (1.2 + 0.4 * sin(f * 11.0 + k * 2.1)) * (0.8 + 0.7 * f)
			rings.append(MeshBuilder.ring(_at(s, u, 0.1), r, r, 8, 2.0, Basis(Vector3.RIGHT, -0.8)))
		b.loft(_ice_mat, rings, Color(1, 1, 1, 0.7))
	_solid(b, "ice", "FrozenFall")
	# The cable-car station perched beside it (Flight 3 starts from its platform).
	_chalet(CLIFF_HUT.x - 7.0, CLIFF_HUT.y + 10.0, PI * 0.5, 7.0, 7.0, 1, true)
	var d := MeshBuilder.new()
	var p := cliff_platform()
	d.box_mm(Mats.get_mat("wood"), p + Vector3(-2.4, -0.3, -2.6), p + Vector3(6.5, 0.0, 3.4), Color("#a97650"))
	for x: float in [-2.1, 1.8]:
		for z: float in [-2.3, 3.0]:
			var foot := Vector3(p.x + x, SnowTerrain.ground_height(p.x + x, p.z + z) - 0.5, p.z + z)
			d.box_mm(Mats.get_mat("wood"), foot + Vector3(-0.15, 0, -0.15), Vector3(foot.x + 0.15, p.y - 0.2, foot.z + 0.15), Color("#6f4a38"))
	for z: float in [-2.5, 3.3]:
		d.box_mm(Mats.get_mat("wood"), p + Vector3(0.2 if z < 0.0 else -2.4, 0.85, z - 0.05), p + Vector3(6.3, 0.95, z + 0.05), Color("#7a4d34"))
		for i in 5:
			var px := 6.2 - i * 1.5
			if px > 0.0 or z > 0.0:
				d.box_mm(Mats.get_mat("wood"), p + Vector3(px - 0.05, 0.0, z - 0.05), p + Vector3(px + 0.05, 0.9, z + 0.05), Color("#7a4d34"))
	# A storm lantern on a post, so the kid is lit for the evening throw.
	var lamp := p + Vector3(1.9, 2.5, -2.5)
	d.box_mm(Mats.get_mat("wood"), Vector3(lamp.x - 0.07, p.y, lamp.z - 0.07), lamp + Vector3(0.07, 0.35, 0.07), Color("#6f4a38"))
	_bulbs.append([lamp + Vector3(-0.3, 0.1, 0.15), Color("#ffd27a"), 0.17])
	var glow := OmniLight3D.new()
	glow.light_color = Color("#ffc98a")
	glow.light_energy = 2.4
	glow.omni_range = 9.0
	glow.shadow_enabled = false
	glow.position = lamp + Vector3(-0.6, 0.1, 0.3)
	add_child(glow)
	_solid(d, "wall", "CliffPlatform")
	_light_string(p + Vector3(-2.3, 2.6, 3.3), p + Vector3(6.3, 2.6, 3.3), 0.4)


static func cliff_platform() -> Vector3:
	var p := SnowTerrain.at(CLIFF_HUT.x, CLIFF_HUT.y)
	p.y = maxf(SnowTerrain.ground_height(p.x, p.z), SnowTerrain.floor_y(CLIFF_HUT.x) + 10.0) + 0.6
	return p


func _s_lake() -> void:
	var b := MeshBuilder.new()
	var cols := ["#c8423b", "#2f7fc0", "#e0a13a", "#3f9d6a"]
	# Fishing huts on the ice, each with a stovepipe.
	var k := 0
	for h in [[1484.0, -7.5], [1492.0, 15.0], [1520.0, 5.5], [1518.0, -17.0], [1548.0, 13.0], [1470.0, -16.0]]:
		var p := SnowTerrain.at(h[0], h[1])
		var col := Color(cols[k % 4])
		var xf := Transform3D(Basis(Vector3.UP, k * 1.1), p)
		b.box(Mats.get_mat("wood"), xf * Transform3D(Basis(), Vector3(0, 1.05, 0)), Vector3(2.4, 2.1, 2.0), col)
		b.gable_roof(Mats.get_mat("wood"), xf * Transform3D(Basis(), Vector3(0, 2.1, 0)), 2.4, 2.0, 0.8, 0.25, 0.1, Color("#6f4a38"))
		b.gable_roof(_snow_mat, xf * Transform3D(Basis(), Vector3(0, 2.2, 0)), 2.4, 2.0, 0.8, 0.2, 0.2, Color(0, 0, 0.52))
		b.gable_wall(Mats.get_mat("wood"), xf * Transform3D(Basis(), Vector3(0, 2.1, 0)), 2.4, 0.8, 1.0, 1.0, col)
		b.gable_wall(Mats.get_mat("wood"), xf * Transform3D(Basis(), Vector3(0, 2.1, 0)), 2.4, 0.8, -1.0, -1.0, col)
		b.box(Mats.get_mat("window_lit"), xf * Transform3D(Basis(), Vector3(0.55, 1.25, 1.01)), Vector3(0.55, 0.55, 0.04), Color("#fff1c9"))
		b.box(Mats.get_mat("solid"), xf * Transform3D(Basis(), Vector3(-0.45, 0.85, 1.01)), Vector3(0.75, 1.6, 0.05), Color("#f4ead8"))
		b.cylinder(Mats.get_mat("metal"), xf * Transform3D(Basis(), Vector3(-0.7, 2.3, -0.5)), 0.09, 0.09, 1.2, 6, Color("#4a4f58"))
		_smoke.append(xf * Vector3(-0.7, 3.6, -0.5))
		k += 1
	_solid(b, "wall", "FishingHuts")
	for i in 5:
		_snowman(1476.0 + i * 18.0, (-1.0 if i % 2 == 0 else 1.0) * rng.randf_range(26.0, 38.0), rng.randf_range(0.8, 1.2))
	# Lamps round the shore and reeds of frost.
	for i in 14:
		var a := TAU * i / 14.0
		var s := 1506.0 + 58.0 * cos(a)
		var u := 47.0 * sin(a)
		if absf(u) < 12.0:
			continue
		var p := _at(s, u)
		batcher.add("lamp", Transform3D(Basis(), p))
		_lamp_collider(p)
	for i in 120:
		var s := rng.randf_range(1446.0, 1600.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		_fir(s, side * (SnowTerrain.half_width(s) + rng.randf_range(4.0, 50.0)), rng.randf_range(0.8, 1.6))


func _s_village() -> void:
	# Two rows of chalets climbing down the street, more behind them.
	var s := 1612.0
	var i := 0
	while s < 1838.0:
		for side: float in [-1.0, 1.0]:
			var w := rng.randf_range(8.5, 11.0)
			_chalet(s + rng.randf_range(-1.0, 1.0), side * (14.5 + rng.randf_range(0.0, 1.5)), side * PI * 0.5, w, rng.randf_range(8.5, 10.0), 3 if i % 3 == 0 else 2, true)
			if not (side < 0.0 and absf(s - 1790.0) < 24.0):
				_chalet(s + 7.0, side * rng.randf_range(32.0, 36.0), side * PI * 0.5 + rng.randf_range(-0.3, 0.3), rng.randf_range(8.0, 10.0), 9.0, 2, true)
		s += 16.5
		i += 1
	_church(1790.0, -34.0)
	# Street lamps, and coloured lights zigzagging overhead between the roofs.
	s = 1606.0
	i = 0
	while s < 1850.0:
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := _at(s, side * 7.4)
		batcher.add("lamp", Transform3D(Basis(), p))
		_lamp_collider(p)
		s += 17.0
		i += 1
	# Lanterns strung across the street from roof to roof, well above the racing line.
	for k in 13:
		var ls := 1620.0 + k * 16.5
		var h: HazardLine = HAZARD_SCENE.instantiate()
		h.a = SnowTerrain.at(ls, -11.5, 8.6)
		h.b = SnowTerrain.at(ls + 3.0, 11.5, 8.9)
		h.sag = 0.7
		h.kind = "lanterns"
		h.with_posts = false
		h.seed_value = k + 3
		add_child(h)
		hazard_lines.append(h)
	# Kerbs of shovelled snow and barrels, sledges and woodpiles by the doors.
	for k in 34:
		var ks := rng.randf_range(1604.0, 1838.0)
		_drift(ks, (-1.0 if k % 2 == 0 else 1.0) * rng.randf_range(8.4, 9.4), Vector3(1.6, rng.randf_range(0.6, 1.0), rng.randf_range(1.6, 3.2)))
	for k in 12:
		var ks := 1610.0 + k * 19.0
		_sledge(ks, (-1.0 if k % 2 == 0 else 1.0) * 6.6, k)
	for k in 110:
		var ks := rng.randf_range(1600.0, 1930.0)
		var side := -1.0 if k % 2 == 0 else 1.0
		_fir(ks, side * rng.randf_range(44.0, 90.0), rng.randf_range(0.9, 1.7))


func _s_square() -> void:
	var b := MeshBuilder.new()
	# The tree: seven snowy tiers wound with lights, a star on top.
	var foot := SnowTerrain.at(TREE_S)
	b.cylinder(Mats.get_mat("wood"), Transform3D(Basis(), foot), 0.9, 0.7, 3.0, 10, Color("#7a5a45"), false, true)
	var y := 2.2
	var r := 7.2
	var turns := 0.0
	for t in 7:
		var h := lerpf(4.8, 3.4, t / 6.0)
		var r2 := r * 0.42 if t < 6 else 0.0
		b.cylinder(Mats.get_mat("solid"), Transform3D(Basis(), foot + Vector3(0, y, 0)), r, r2, h, 18, Color("#2f6b48").lerp(Color("#3f8258"), t / 6.0), true, true)
		b.cylinder(_snow_mat, Transform3D(Basis(), foot + Vector3(0, y + h * 0.4, 0)), lerpf(r, r2, 0.4) + 0.07, r2 + 0.05, h * 0.6, 18, Color(0, 0, 0.5), false, true)
		for i in 9 + 3 * (6 - t):
			var a := TAU * i / (9 + 3 * (6 - t)) + t * 0.4
			_bulb(foot + Vector3(sin(a) * r * 1.01, y + 0.1 + 0.25 * sin(i * 2.0), cos(a) * r * 1.01), i + t, 0.17)
			if i % 2 == 0:
				b.sphere(Mats.get_mat("metal"), foot + Vector3(sin(a) * r * 0.86, y + h * 0.12, cos(a) * r * 0.86), Vector3.ONE * 0.34, 6, 9, Color(["#d8433a", "#e8b23a", "#2f7fc0"][i / 2 % 3]))
		y += h * 0.62
		r *= 0.8
	var top := foot + Vector3(0, y + 1.6, 0)
	for face in 2:
		var pts := PackedVector3Array()
		for i in 10:
			var a := PI * 0.5 + TAU * i / 10.0
			var rr := 1.15 if i % 2 == 0 else 0.5
			pts.append(top + Vector3(cos(a) * rr, sin(a) * rr, 0.0))
		for i in 10:
			var q := [top + Vector3(0, 0, 0.3), pts[i], pts[(i + 1) % 10]] if face == 0 else [top - Vector3(0, 0, 0.3), pts[(i + 1) % 10], pts[i]]
			b.tri(Mats.get_mat("glow"), q[0], q[1], q[2], Color("#ffe07a"))
	_solid(b, "tree", "GreatTree")
	var gl := OmniLight3D.new()
	gl.light_color = Color("#ffcf7a")
	gl.light_energy = 2.0
	gl.omni_range = 26.0
	gl.position = foot + Vector3(0, 7.0, 11.0)
	add_child(gl)
	# Presents round it, market stalls and houses round the square.
	var m := _mb(TREE_S)
	for i in 16:
		var a := TAU * i / 16.0 + rng.randf_range(-0.1, 0.1)
		var sz := rng.randf_range(0.5, 1.1)
		var p := foot + Vector3(sin(a) * 7.4, sz * 0.4, cos(a) * 7.4)
		var c := Color(["#d8433a", "#2f7fc0", "#e8b23a", "#3f9d6a", "#cb6ea6"][i % 5])
		m.box_at(Mats.get_mat("solid"), p, Vector3(sz, sz * 0.8, sz), c, a)
		m.box_at(Mats.get_mat("solid"), p + Vector3(0, 0.02, 0), Vector3(sz * 0.18, sz * 0.84, sz * 1.03), Color("#fff4d8"), a)
		m.box_at(Mats.get_mat("solid"), p + Vector3(0, 0.02, 0), Vector3(sz * 1.03, sz * 0.84, sz * 0.18), Color("#fff4d8"), a)
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		_stall(1846.0 + (i / 2) * 9.0, side * 12.5, side, i)
	for q in [[1856.0, -27.0, -1.0], [1874.0, -26.0, -1.0], [1856.0, 27.0, 1.0], [1874.0, 26.0, 1.0]]:
		_chalet(q[0], q[1], q[2] * PI * 0.5, 11.0, 10.0, 3, true)
	for u: float in [-22.0, -8.0, 8.0, 22.0]:
		_chalet(1908.0 + absf(u) * -0.2, u, PI, 11.0, 9.0, 3, true)


func _stall(s: float, u: float, side: float, i: int) -> void:
	var p := SnowTerrain.at(s, u)
	var b := MeshBuilder.new()
	var xf := Transform3D(Basis(Vector3.UP, side * PI * 0.5), p)
	var wood := Mats.get_mat("wood")
	b.box(wood, xf * Transform3D(Basis(), Vector3(0, 0.55, -0.9)), Vector3(3.6, 1.1, 0.7), Color("#9a6a45"))
	b.box(wood, xf * Transform3D(Basis(), Vector3(0, 1.4, 1.0)), Vector3(3.8, 2.8, 0.1), Color("#8a5a3c"))
	for x: float in [-1.8, 1.8]:
		b.box(wood, xf * Transform3D(Basis(), Vector3(x, 1.4, -1.1)), Vector3(0.12, 2.8, 0.12), Color("#6f4a38"))
	b.box(Mats.get_mat("awning"), xf * Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0, 2.95, -0.1)), Vector3(4.2, 0.1, 2.8), Color(["#e8574a", "#4f9d6a", "#e8b23a"][i % 3]))
	b.box(_snow_mat, xf * Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0, 3.1, 0.1)), Vector3(4.2, 0.24, 2.3), Color(0, 0, 0.52))
	for k in 9:
		b.sphere(Mats.get_mat("solid"), xf * Vector3(-1.5 + k * 0.38, 1.2, -0.9 + 0.12 * (k % 2)), Vector3.ONE * 0.16, 4, 7, Color(["#d8433a", "#e8a23a", "#c9874f"][k % 3]))
	_solid(b, "stall", "Stall")
	for k in 8:
		_bulb(xf * Vector3(-1.9 + k * 0.54, 2.62, -1.45), k, 0.1)


## A mountain house whose front faces its local -Z (`yaw` = side * PI / 2 faces the street): plaster below, timber above, a balcony, a deep roof under thick snow, lights along the eaves.
func _chalet(s: float, u: float, yaw: float, w: float, d: float, storeys: int, lights: bool) -> void:
	var c := SnowTerrain.at(s, u)
	c.y = SnowTerrain.ground_height(c.x, c.z)
	# Stand on the lowest corner, with a stone footing filling the slope.
	var bas := Basis(Vector3.UP, yaw)
	var low := c.y
	var high := c.y
	for q in [Vector3(-w * 0.5, 0, -d * 0.5), Vector3(w * 0.5, 0, -d * 0.5), Vector3(-w * 0.5, 0, d * 0.5), Vector3(w * 0.5, 0, d * 0.5)]:
		var p: Vector3 = c + bas * q
		low = minf(low, SnowTerrain.ground_height(p.x, p.z))
		high = maxf(high, SnowTerrain.ground_height(p.x, p.z))
	var base := lerpf(low, high, 0.6) + 0.35
	var xf := Transform3D(bas, Vector3(c.x, base, c.z))
	var b := MeshBuilder.new()
	var wood := Mats.get_mat("wood")
	var wall := Color(WALLS[rng.randi() % WALLS.size()])
	var timber := Color(TIMBER[rng.randi() % TIMBER.size()])
	var shut := Color(SHUTTERS[rng.randi() % SHUTTERS.size()])
	var foot := base - low + 0.6
	b.box(Mats.get_mat("stone"), xf * Transform3D(Basis(), Vector3(0, -foot * 0.5 + 0.35, 0)), Vector3(w + 0.3, foot + 0.7, d + 0.3), Color("#b3adb0"))
	var sh := 2.9
	var h := sh * storeys
	b.box(Mats.get_mat("plaster"), xf * Transform3D(Basis(), Vector3(0, sh * 0.5 + 0.2, 0)), Vector3(w, sh, d), wall, 63 - 12)
	if storeys > 1:
		b.box(wood, xf * Transform3D(Basis(), Vector3(0, sh + (h - sh) * 0.5 + 0.2, 0)), Vector3(w + 0.24, h - sh, d + 0.24), timber, 63 - 4)
	var eave := h + 0.2
	var rise := w * 0.36
	var ridge := Transform3D(Basis(), Vector3(0, eave, 0))
	for f: float in [1.0, -1.0]:
		b.gable_wall(wood, xf * ridge, w + 0.24, rise * (w + 0.24) / w, f * (d * 0.5 + 0.12), f, timber)
	b.gable_roof(wood, xf * ridge, w, d, rise, 1.1, 0.18, Color("#5a4034"))
	b.gable_roof(_snow_mat, xf * Transform3D(Basis(), Vector3(0, eave + 0.2, 0)), w, d, rise, 1.0, 0.42, Color(0, 0, 0.53))
	# A soft roll of snow along the eaves, icicles under it.
	var half := w * 0.5 + 1.0
	var ey := eave + rise - half * rise / (w * 0.5) + 0.3
	for sd: float in [-1.0, 1.0]:
		var rings := []
		for i in 7:
			var z := lerpf(-d * 0.5 - 1.0, d * 0.5 + 1.0, i / 6.0)
			rings.append(MeshBuilder.ring(Vector3(sd * half, ey + 0.05 * sin(i * 2.0), z), 0.36, 0.3, 8, 2.0, Basis(Vector3.RIGHT, PI * 0.5)))
		b.loft(_snow_mat, rings, Color(0, 0, 0.52), [], true, xf)
		for i in int(d * 1.6):
			if rng.randf() < 0.6:
				_icicle(b, xf * Vector3(sd * (half - 0.02), ey - 0.1, -d * 0.5 - 0.6 + i / 1.6 + rng.randf() * 0.3), rng.randf_range(0.25, 0.8), 0.06)
	# Front: door, windows and a carved balcony.
	var zf := -d * 0.5 - 0.13
	var front := Basis(Vector3.UP, PI)
	b.box(wood, xf * Transform3D(Basis(), Vector3(-w * 0.2, 1.25, -d * 0.5 - 0.02)), Vector3(1.2, 2.2, 0.12), shut)
	b.box(Mats.get_mat("window_lit"), xf * Transform3D(Basis(), Vector3(-w * 0.2, 1.75, -d * 0.5 - 0.09)), Vector3(0.6, 0.6, 0.04), Color("#ffe9b8"))
	b.box(_snow_mat, xf * Transform3D(Basis(), Vector3(-w * 0.2, 2.62, -d * 0.5 - 0.5)), Vector3(2.0, 0.22, 1.1), Color(0, 0, 0.52))
	for st in storeys:
		var wy := st * sh + 1.75
		var xs := [w * 0.22] if st == 0 else [-w * 0.27, w * 0.27]
		if w > 13.0:
			xs = [w * 0.12, w * 0.33] if st == 0 else [-w * 0.34, -w * 0.12, w * 0.12, w * 0.34]
		for x: float in xs:
			batcher.add("window", xf * Transform3D(front, Vector3(x, wy, zf if st > 0 else -d * 0.5 - 0.01)))
			for k: float in [-1.0, 1.0]:
				batcher.add("shutter", xf * Transform3D(front, Vector3(x + k * 0.76, wy, (zf if st > 0 else -d * 0.5) - 0.04)), shut)
		for sd: float in [-1.0, 1.0]:
			for z in [-d * 0.22, d * 0.22]:
				batcher.add("window", xf * Transform3D(Basis(Vector3.UP, sd * PI * 0.5), Vector3(sd * (w * 0.5 + (0.13 if st > 0 else 0.01)), wy, z)))
	batcher.add("window", xf * Transform3D(front.scaled(Vector3(0.8, 0.8, 0.8)), Vector3(0, eave + rise * 0.38, zf)))
	if storeys > 1 and w < 13.0:
		var by := sh + 0.25
		b.box(wood, xf * Transform3D(Basis(), Vector3(0, by, -d * 0.5 - 0.75)), Vector3(w * 0.94, 0.14, 1.3), Color("#6f4a38"))
		b.box(wood, xf * Transform3D(Basis(), Vector3(0, by + 0.95, -d * 0.5 - 1.36)), Vector3(w * 0.94, 0.1, 0.1), Color("#6f4a38"))
		b.box(_snow_mat, xf * Transform3D(Basis(), Vector3(0, by + 1.05, -d * 0.5 - 1.36)), Vector3(w * 0.94, 0.12, 0.17), Color(0, 0, 0.53))
		for i in int(w * 2.4):
			b.box(wood, xf * Transform3D(Basis(), Vector3(-w * 0.45 + i / 2.4 * 0.94, by + 0.5, -d * 0.5 - 1.36)), Vector3(0.2, 0.85, 0.04), timber.lightened(0.12))
	# Chimney.
	var cx := w * 0.24
	var cy := eave + rise * 0.5
	b.box(Mats.get_mat("stone"), xf * Transform3D(Basis(), Vector3(cx, cy + 0.9, d * 0.15)), Vector3(0.95, 2.6, 0.95), Color("#a39c9e"))
	b.sphere(_snow_mat, xf * Vector3(cx, cy + 2.2, d * 0.15), Vector3(0.62, 0.3, 0.62), 5, 9, Color(0, 0, 0.53))
	_smoke.append(xf * Vector3(cx, cy + 2.6, d * 0.15))
	_solid(b, "wall", "Chalet")
	if lights:
		for sd: float in [-1.0, 1.0]:
			var n := int(half * 1.5)
			for i in n:
				var t := float(i) / n
				_bulb(xf * Vector3(sd * half * (1.0 - t), lerpf(ey - 0.28, eave + rise - 0.12, t), -d * 0.5 - 1.12), i, 0.1)


func _church(s: float, u: float) -> void:
	var c := _at(s, u)
	c.y -= 0.8
	var b := MeshBuilder.new()
	var white := Color("#f6efe2")
	var pl := Mats.get_mat("plaster")
	var xf := Transform3D(Basis(Vector3.UP, -PI * 0.5), c)
	b.box(pl, xf * Transform3D(Basis(), Vector3(0, 3.4, 5.0)), Vector3(8.4, 6.8, 14.0), white)
	b.gable_wall(pl, xf * Transform3D(Basis(), Vector3(0, 6.8, 5.0)), 8.4, 4.4, 7.0, 1.0, white)
	b.gable_wall(pl, xf * Transform3D(Basis(), Vector3(0, 6.8, 5.0)), 8.4, 4.4, -7.0, -1.0, white)
	b.gable_roof(Mats.get_mat("shingle"), xf * Transform3D(Basis(), Vector3(0, 6.8, 5.0)), 8.4, 14.0, 4.4, 0.6, 0.16, Color("#6b5a68"))
	b.gable_roof(_snow_mat, xf * Transform3D(Basis(), Vector3(0, 7.0, 5.0)), 8.4, 14.0, 4.4, 0.5, 0.36, Color(0, 0, 0.53))
	b.box(pl, xf * Transform3D(Basis(), Vector3(0, 7.5, -4.2)), Vector3(4.4, 15.0, 4.4), white)
	b.box(Mats.get_mat("stone"), xf * Transform3D(Basis(), Vector3(0, 11.2, -4.2)), Vector3(4.8, 0.4, 4.8), Color("#c9c1b8"))
	b.pyramid(Mats.get_mat("shingle"), xf * Transform3D(Basis(), Vector3(0, 15.0, -4.2)), Vector2(5.2, 5.2), 10.0, Color("#3f7a6b"))
	b.pyramid(_snow_mat, xf * Transform3D(Basis(), Vector3(0, 18.4, -4.2)), Vector2(3.5, 3.5), 6.7, Color(0, 0, 0.53))
	b.box(Mats.get_mat("wood"), xf * Transform3D(Basis(), Vector3(0, 1.8, -6.42)), Vector3(1.8, 3.4, 0.12), Color("#7a4d34"))
	for a in 4:
		var f := Basis(Vector3.UP, a * PI * 0.5)
		b.box(Mats.get_mat("window_lit"), xf * Transform3D(f, Vector3(0, 13.0, -4.2) + f * Vector3(0, 0, 2.21)), Vector3(1.3, 2.0, 0.06), Color("#ffe2a8"))
	for z: float in [0.0, 4.0, 8.0]:
		for sd: float in [-1.0, 1.0]:
			b.box(Mats.get_mat("window_lit"), xf * Transform3D(Basis(), Vector3(sd * 4.21, 3.7, z)), Vector3(0.06, 2.8, 1.1), Color("#ffd68a"))
	_solid(b, "wall", "Church")
	for a in 4:
		for i in 9:
			var e := Vector3(2.6, 15.1, 0).rotated(Vector3.UP, a * PI * 0.5) + Vector3(0, 0, -2.6 + i * 0.65).rotated(Vector3.UP, a * PI * 0.5)
			_bulb(xf * (e + Vector3(0, 0, -4.2)), i, 0.11)


func _snowman(s: float, u: float, size: float) -> void:
	var b := _mb(s)
	var p := _at(s, u)
	var y := 0.0
	for r: float in [0.75, 0.55, 0.38]:
		b.sphere(_snow_mat, p + Vector3(0, (y + r * 0.85) * size, 0), Vector3.ONE * r * size, 8, 12, Color(0, 0, 0.54))
		y += r * 1.55
	var hd := p + Vector3(0, (y - 0.26) * size, 0)
	b.cylinder(Mats.get_mat("solid"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hd + Vector3(0, 0, 0.3 * size)), 0.07 * size, 0.0, 0.4 * size, 6, Color("#e8803a"))
	for x: float in [-0.13, 0.13]:
		b.sphere(Mats.get_mat("solid"), hd + Vector3(x, 0.1, 0.34) * size, Vector3.ONE * 0.05 * size, 4, 6, Color("#2a2226"))
	b.cylinder(Mats.get_mat("solid"), Transform3D(Basis(), hd + Vector3(0, 0.26 * size, 0)), 0.42 * size, 0.42 * size, 0.06 * size, 12, Color("#2f3340"))
	b.cylinder(Mats.get_mat("solid"), Transform3D(Basis(), hd + Vector3(0, 0.3 * size, 0)), 0.27 * size, 0.25 * size, 0.42 * size, 12, Color("#2f3340"))
	b.cylinder(Mats.get_mat("solid"), Transform3D(Basis(), hd - Vector3(0, 0.4 * size, 0)), 0.42 * size, 0.4 * size, 0.16 * size, 12, Color("#d8433a"))
	for sd: float in [-1.0, 1.0]:
		b.tube(Mats.get_mat("wood"), PackedVector3Array([p + Vector3(sd * 0.45, 1.5, 0) * size, p + Vector3(sd * 1.15, 1.95, 0.1) * size]), 0.035 * size, 5, Color("#6f4a38"))


func _sledge(s: float, u: float, i: int) -> void:
	var b := _mb(s)
	var xf := Transform3D(Basis(Vector3.UP, i * 0.9), _at(s, u))
	for x: float in [-0.3, 0.3]:
		b.box(Mats.get_mat("wood"), xf * Transform3D(Basis(), Vector3(x, 0.08, 0)), Vector3(0.07, 0.12, 1.5), Color("#c8423b"))
	for z in 5:
		b.box(Mats.get_mat("wood"), xf * Transform3D(Basis(), Vector3(0, 0.3, -0.5 + z * 0.25)), Vector3(0.75, 0.05, 0.18), Color("#c99a62"))


# --- The cable car --------------------------------------------------------------------------------

## Towers up the right-hand side from the lodge to the summit, and cabins riding round the cable.
func _s_cable_car() -> void:
	var stops := [[22.0, 13.0, 6.5]]
	for s: float in [96.0, 178.0, 262.0, 346.0, 412.0, 500.0, 596.0, 684.0, 790.0]:
		stops.append([s, SnowTerrain.half_width(s) + 3.0, 15.0])
	stops.append([SnowTerrain.LODGE - 34.0, 34.0, 7.0])
	var b := MeshBuilder.new()
	for i in stops.size():
		var t: Array = stops[i]
		var foot := _at(t[0], t[1], -0.6)
		var top := foot + Vector3(0, t[2] + 0.6, 0)
		_cable.append(top)
		b.cylinder(Mats.get_mat("metal"), Transform3D(Basis(), foot), 0.42, 0.26, t[2] + 0.6, 8, Color("#5f7f9a"), true, true)
		b.box_at(Mats.get_mat("metal"), top, Vector3(4.6, 0.3, 0.4), Color("#5f7f9a"))
		b.box_at(_snow_mat, top + Vector3(0, 0.24, 0), Vector3(4.6, 0.2, 0.5), Color(0, 0, 0.52))
	for sd: float in [-2.0, 2.0]:
		for i in _cable.size() - 1:
			var pts := PackedVector3Array()
			for k in 9:
				pts.append(_cable_point(i, k / 8.0) + Vector3(sd, 0.1, 0))
			b.tube(Mats.get_mat("metal"), pts, 0.04, 4, Color("#3f4650"))
	_solid(b, "post", "CableTowers")
	_cable_len.append(0.0)
	for i in _cable.size() - 1:
		_cable_len.append(_cable_len[-1] + _cable[i].distance_to(_cable[i + 1]))
	var cols := ["#d8433a", "#2f7fc0", "#e8b23a", "#3f9d6a"]
	for i in 16:
		var cb := MeshBuilder.new()
		var col := Color(cols[i % 4])
		var solid := Mats.get_mat("solid")
		cb.loft(solid, [MeshBuilder.ring(Vector3(0, -3.6, 0), 0.7, 0.85, 14, 4.0), MeshBuilder.ring(Vector3(0, -3.4, 0), 0.9, 1.1, 14, 4.0), MeshBuilder.ring(Vector3(0, -2.6, 0), 0.95, 1.15, 14, 4.0)], col)
		cb.loft(Mats.get_mat("glass"), [MeshBuilder.ring(Vector3(0, -2.6, 0), 0.92, 1.12, 14, 4.0), MeshBuilder.ring(Vector3(0, -1.8, 0), 0.82, 1.0, 14, 4.0)], Color("#8fb6cc"))
		cb.loft(solid, [MeshBuilder.ring(Vector3(0, -1.8, 0), 0.9, 1.08, 14, 4.0), MeshBuilder.ring(Vector3(0, -1.55, 0), 0.7, 0.85, 14, 4.0)], col)
		cb.sphere(_snow_mat, Vector3(0, -1.55, 0), Vector3(0.8, 0.2, 0.95), 5, 10, Color(0, 0, 0.52))
		cb.box_at(Mats.get_mat("metal"), Vector3(0, -0.75, 0), Vector3(0.09, 1.6, 0.09), Color("#3f4650"))
		var body := AnimatableBody3D.new()
		body.name = "Cabin%d" % i
		body.sync_to_physics = false
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta("kind", "cabin")
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(1.8, 2.1, 2.2)
		cs.shape = bx
		cs.position = Vector3(0, -2.6, 0)
		body.add_child(cs)
		body.add_child(cb.build_instance("Car"))
		body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(body)
		_cabins.append(body)


func _cable_point(i: int, t: float) -> Vector3:
	return _cable[i].lerp(_cable[i + 1], t) - Vector3(0, 6.0 * t * (1.0 - t), 0)


func _place_cabin(c: Node3D, d: float) -> void:
	var total := _cable_len[-1]
	d = fposmod(d, total * 2.0)
	var down := d < total
	if not down:
		d = total * 2.0 - d
	var i := 0
	while i < _cable.size() - 2 and _cable_len[i + 1] < d:
		i += 1
	var t := (d - _cable_len[i]) / (_cable_len[i + 1] - _cable_len[i])
	c.position = _cable_point(i, t) + Vector3(2.0 if down else -2.0, 0.1, 0)


# --- Life --------------------------------------------------------------------------------------

func _s_life() -> void:
	for s: float in [140.0, 470.0, 880.0, 1500.0]:
		var birds := BIRDS_SCENE.instantiate()
		birds.position = SnowTerrain.at(s, 18.0, 30.0)
		add_child(birds)
	var picked := PackedVector3Array()
	var gap := 3 if Settings.is_mobile else 2
	for i in _smoke.size():
		if i % gap == 0:
			picked.append(_smoke[i])
	# In three groups, so far-off chimneys aren't drawn.
	for band in [[-INF, 1000.0], [1000.0, 1720.0], [1720.0, INF]]:
		var part := PackedVector3Array()
		for p: Vector3 in picked:
			if -p.z >= band[0] and -p.z < band[1]:
				part.append(p)
		if not part.is_empty():
			add_child(ChimneySmoke.create(part))


## Showreel clips flown behind the menu while the mountain is loaded: [points, start, end].
func showreel() -> Array:
	var out := []
	for r in [[60.0, 330.0], [1010.0, 1170.0], [1180.0, 1330.0], [1600.0, 1830.0], [470.0, 690.0]]:
		var pts := PackedVector3Array()
		var s: float = r[0]
		while s <= r[1]:
			pts.append(SnowTerrain.line_at(s) + Vector3(0, 0.6, 0))
			s += 14.0
		out.append([pts, 0.0, 1.0])
	return out
