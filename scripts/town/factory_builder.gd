class_name FactoryBuilder
extends TownBuilder
## Builds the Toy Factory (FactoryTerrain has the floor plan): eight machine halls to dodge through.
## Every machine is a pure function of `clock`, which starts again with each throw, so a flight
## always meets the same factory: it can be learned, and store/level_tools can plan a way through.

const KINDS := ["bear", "block", "duck", "drum", "robot", "rocket"]
const PLAY := ["#e8483f", "#f7b32b", "#2f9e8f", "#3b7dd8", "#f07fa8", "#7a5bd0"]
const LOOKS := {
	# floor, lower wall, upper wall, trim
	"dock": ["#5f93b8", "#2f6f9f", "#e9f1f4", "#f7b32b"],
	"press": ["#b56a50", "#8f2f2c", "#ffffff", "#3a3f4a"],
	"clock": ["#c98f5a", "#8a5a34", "#f3d99a", "#d79a35"],
	"paint": ["#cfd3ea", "#6f7fd0", "#fbf3f0", "#f07fa8"],
	"robot": ["#4fa58f", "#2f8f82", "#cfeadb", "#f0763a"],
	"belts": ["#e8a868", "#e0772b", "#ffe6a8", "#2f6f9f"],
	"duct": ["#5a87a0", "#5f9ab4", "#a9c0c8", "#f7b32b"],
	"laser": ["#5a5ca8", "#4a4a8f", "#8f88cf", "#e8483f"],
	"gift": ["#d96a86", "#d1476b", "#ffd9dc", "#f7c948"],
	"pass": ["#a9a6a6", "#59616e", "#d8d2c6", "#f7b32b"],
	"chute": ["#e8a33b", "#c8423b", "#f3e4c8", "#ffffff"],
}

## Seconds since the throw (the machines' only input).
var clock := 0.0
var _pace := PackedFloat32Array()
var _pace_from := 0.0
var _plane: PaperPlane
## Each: {body, s, reach, parts, fn (Callable or null), kind}. parts: [type, xf, size].
var machines: Array[Dictionary] = []
var _solidm: Material
var _metal: Material
var _floor_mat: ShaderMaterial
var _stripe_mat: ShaderMaterial
var _glow: StandardMaterial3D
var _pane: StandardMaterial3D
var _meshes := {}
var _fine := 1               # 0 while drawing the small shelf toys
var _shelf := {}            # toy kind -> [[Transform3D, Color]...]
var _bulbs: Array = []
var _lamps: Array[OmniLight3D] = []
var _shafts: MeshInstance3D
var _beams_red: Array[Node3D] = []


func _init() -> void:
	map_id = "factory"
	build_steps = 14


func build() -> void:
	if is_built:
		return
	Terrain.map = "factory"
	rng.seed = SEED + 41
	batcher = Batcher.new()
	batcher.name = "Instances"
	add_child(batcher)
	_environment()
	_make_mats()
	_mood()
	await _step_yield()
	for i in FactoryTerrain.ROOMS.size():
		_shell(i)
		if i % 4 == 3:
			await _step_yield()
	_dock()
	_press_hall()
	await _step_yield()
	_clock_hall()
	await _step_yield()
	_paint_hall()
	_robot_hall()
	await _step_yield()
	_belt_hall()
	await _step_yield()
	_duct()
	_laser_hall()
	await _step_yield()
	_gift_hall()
	_dress()
	await _step_yield()
	_build_shelf_toys()
	_build_bulbs()
	_sun_effects()
	_sun_glow.visible = false
	batcher.finalize()
	_on_quality(Settings.quality)
	_place_all(0.0)
	var sounds := MachineSounds.new()
	sounds.name = "MachineSounds"
	sounds.machines = machines
	add_child(sounds)
	build_progress = 1.0
	is_built = true
	built.emit()


# --- The clock -------------------------------------------------------------------------------------

## A plane is thrown: every machine starts its round again.
func start_shift(plane: PaperPlane, level: LevelData) -> void:
	clock = 0.0
	_plane = plane
	_pace = level.pace
	_pace_from = -level.platform_position.z


## Machines run a touch slower or faster to keep in step with the plane, so a pilot who swerves
## wide still finds the gaps where the rings promised them.
func _hurry() -> float:
	if _plane == null or not is_instance_valid(_plane) or _plane.mode != PaperPlane.Mode.FLYING or _pace.is_empty():
		return 1.0
	var at := (-_plane.state.pos.z - _pace_from) / 10.0
	var i := clampi(int(at), 0, _pace.size() - 2)
	var due := lerpf(_pace[i], _pace[i + 1], clampf(at - i, 0.0, 1.0))
	return 1.0 + clampf((due - clock) * 2.0, -0.4, 0.4)


func _physics_process(delta: float) -> void:
	if not is_built:
		return
	clock += delta * _hurry()
	var cam := get_viewport().get_camera_3d()
	_place_all(-cam.global_position.z if cam else 0.0)


func _place_all(near_s: float) -> void:
	for m in machines:
		if m.fn == null or absf(float(m.s) - near_s) > 150.0:
			continue
		var body: Node3D = m.body
		var xf: Transform3D = (m.fn as Callable).call(clock)
		var jump := body.position.distance_squared_to(xf.origin) > 4.0
		body.transform = xf
		if jump:
			body.reset_physics_interpolation()


## Once the plane is past a machine it melts away, so nothing swings between plane and camera.
func _process(delta: float) -> void:
	super(delta)
	var cam := get_viewport().get_camera_3d() as ChaseCamera
	var following := cam != null and cam.mode == ChaseCamera.Mode.FOLLOW and cam.plane != null
	var ps := -cam.plane.state.pos.z if following else 0.0
	for m in machines:
		var v: GeometryInstance3D = m.get("skin")
		if v == null or m.fn == null:
			continue
		var past := following and float(m.s) + 0.3 < ps and float(m.s) > ps - 14.0
		if Settings.is_mobile:
			v.visible = not past
		elif past or v.transparency > 0.0:
			v.transparency = move_toward(v.transparency, 0.92 if past else 0.0, delta * 9.0)


## Distance from `p` to the nearest machine at time `t` (for planning flights).
func clearance(p: Vector3, t: float) -> float:
	var best := 9.0
	for m in machines:
		if absf(-p.z - float(m.s)) > float(m.reach):
			continue
		var q: Vector3 = ((m.fn as Callable).call(t) as Transform3D).affine_inverse() * p if m.fn != null else p
		for part in m.parts:
			best = minf(best, _part_distance(part, q))
	return best


static func _part_distance(part: Array, p: Vector3) -> float:
	var q: Vector3 = (part[1] as Transform3D).affine_inverse() * p
	var size: Vector3 = part[2]
	match part[0]:
		"box":
			var d := q.abs() - size * 0.5
			return Vector3(maxf(d.x, 0.0), maxf(d.y, 0.0), maxf(d.z, 0.0)).length() + minf(maxf(d.x, maxf(d.y, d.z)), 0.0)
		"ball":
			return q.length() - size.x
		"rod":
			var h := maxf(size.y * 0.5 - size.x, 0.0)
			return Vector3(q.x, q.y - clampf(q.y, -h, h), q.z).length() - size.x
		"hole":
			# A wall across the hall (thickness size.z) with a round hole of radius size.x.
			var dz := absf(q.z) - size.z * 0.5
			var dr := size.x - Vector2(q.x, q.y).length()
			if dz <= 0.0:
				return dr
			return dz if dr < 0.0 else Vector2(dz, dr).length()
	return 9.0


# --- Light ------------------------------------------------------------------------------------------

func set_time_of_day(mode: String) -> void:
	super(mode)
	if world_env:
		_mood()


## Day shift: sun through the skylights. Night shift: blue dark, coloured lamps and glowing lasers.
func _mood() -> void:
	var dusk := time_of_day == "dusk"
	var env := world_env.environment
	_sky_mat.sky_top_color = Color("#141a3c") if dusk else Color("#7fb4ea")
	_sky_mat.sky_horizon_color = Color("#3c3f78") if dusk else Color("#fff0d8")
	_sky_mat.ground_horizon_color = _sky_mat.sky_horizon_color
	_sky_mat.ground_bottom_color = Color("#2a2c55") if dusk else Color("#e6c9a8")
	env.fog_light_color = Color("#34356a") if dusk else Color("#f7e2c4")
	env.fog_depth_begin = 45.0
	env.fog_depth_end = 210.0 if dusk else 300.0
	# At night the sky gives next to nothing indoors: a soft violet fill keeps every machine readable.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if dusk else Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("#8f8fe0")
	env.ambient_light_energy = 0.52 if dusk else 0.72
	env.tonemap_exposure = 1.05 if dusk else 0.9
	sun.look_at_from_position(Vector3.ZERO, -Vector3(0.42, 0.86, -0.28).normalized(), Vector3.UP)
	sun.light_color = Color("#8fa4ff") if dusk else Color("#ffe2b4")
	sun.light_energy = 0.35 if dusk else 2.3
	sun.light_angular_distance = 0.0
	_pane.emission = Color("#3a4aa8") if dusk else Color("#ffeed0")
	_pane.emission_energy_multiplier = 0.3 if dusk else 0.95
	for l in _lamps:
		l.light_energy = float(l.get_meta("night" if dusk else "day"))
	if _shafts:
		_shafts.visible = not dusk


func _make_mats() -> void:
	_solidm = Mats.get_mat("solid")
	_metal = Mats.get_mat("metal")
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.02
	n.fractal_octaves = 4
	var img := n.get_seamless_image(256, 256)
	img.generate_mipmaps()
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = load("res://shaders/factory_floor.gdshader")
	_floor_mat.set_shader_parameter("noise_tex", ImageTexture.create_from_image(img))
	_stripe_mat = ShaderMaterial.new()
	_stripe_mat.shader = load("res://shaders/hazard_stripe.gdshader")
	_glow = Mats.get_mat("glow") as StandardMaterial3D
	_pane = StandardMaterial3D.new()
	_pane.vertex_color_use_as_albedo = true
	_pane.roughness = 0.2
	_pane.emission_enabled = true
	_pane.emission_operator = BaseMaterial3D.EMISSION_OP_ADD


# --- Machine helpers -------------------------------------------------------------------------------

func _p(s: float, u := 0.0, up := 0.0) -> Vector3:
	return FactoryTerrain.at(s, u, up)


static func _box(center: Vector3, size: Vector3, basis := Basis()) -> Array:
	return ["box", Transform3D(basis, center), size]


static func _ball(center: Vector3, r: float) -> Array:
	return ["ball", Transform3D(Basis(), center), Vector3(r, 0, 0)]


static func _rod(center: Vector3, r: float, length: float, basis := Basis()) -> Array:
	return ["rod", Transform3D(basis, center), Vector3(r, length, 0)]


## A machine part: a body with exact shapes, wearing `mesh`. `fn(t)` gives its place at time t.
func _machine(kind: String, s: float, parts: Array, mesh: Mesh, fn: Variant, reach := 4.0, shadow := true) -> Dictionary:
	var body: PhysicsBody3D
	if fn == null:
		body = StaticBody3D.new()
	else:
		var ab := AnimatableBody3D.new()
		ab.sync_to_physics = false
		body = ab
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("kind", kind)
	body.set_meta("machine", true)
	for part in parts:
		var cs := CollisionShape3D.new()
		var size: Vector3 = part[2]
		match part[0]:
			"box":
				var bs := BoxShape3D.new()
				bs.size = size
				cs.shape = bs
			"ball":
				var sp := SphereShape3D.new()
				sp.radius = size.x
				cs.shape = sp
			"rod":
				var cp := CapsuleShape3D.new()
				cp.radius = size.x
				cp.height = maxf(size.y, size.x * 2.0)
				cs.shape = cp
			"hole":
				var tri := mesh.create_trimesh_shape()
				tri.backface_collision = true
				cs.shape = tri
		cs.transform = part[1] if part[0] != "hole" else Transform3D()
		body.add_child(cs)
	var skin: MeshInstance3D = null
	if mesh:
		skin = MeshInstance3D.new()
		skin.mesh = mesh
		if not shadow:
			skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(skin)
	add_child(body)
	if fn != null:
		body.transform = (fn as Callable).call(0.0)
	var m := {"body": body, "s": s, "reach": reach, "parts": parts, "fn": fn, "kind": kind, "skin": skin}
	machines.append(m)
	return m


## A mesh built once and shared.
func _shared(key: String, make: Callable) -> Mesh:
	if not _meshes.has(key):
		var b := MeshBuilder.new()
		make.call(b)
		_meshes[key] = b.build()
	return _meshes[key]


static func _wave(t: float, period: float, phase := 0.0) -> float:
	return sin(TAU * (t / period + phase))


## A stamping press: 0 = up, 1 = down. Trembles, slams, holds and climbs back.
static func _stamp(t: float, period: float, phase: float) -> float:
	var c := fposmod(t / period + phase, 1.0)
	if c < 0.46:
		return 0.0
	if c < 0.56:
		return 0.05 * smoothstep(0.46, 0.5, c) + 0.012 * sin(t * 60.0)
	if c < 0.62:
		return lerpf(0.05, 1.0, pow((c - 0.56) / 0.06, 2.0))
	if c < 0.76:
		return 1.0
	return 1.0 - smoothstep(0.76, 1.0, c)


## A lazy open-and-shut: 0 = open, 1 = shut, resting at both ends.
static func _shut(t: float, period: float, phase := 0.0) -> float:
	return smoothstep(-0.6, 0.6, sin(TAU * (t / period + phase)))


func _bulb(p: Vector3, col: Color, size := 0.12) -> void:
	_bulbs.append([p, col, size])


func _lamp(p: Vector3, col: Color, day: float, night: float, reach := 24.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	l.position = p
	l.set_meta("day", day)
	l.set_meta("night", night)
	l.light_energy = day
	add_child(l)
	_lamps.append(l)


func _sign(text: String, p: Vector3, col: Color, size := 0.012) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UIKit.display_font()
	l.font_size = 120
	l.pixel_size = size
	l.outline_size = 0
	l.modulate = col
	l.position = p
	add_child(l)


# --- Rooms -----------------------------------------------------------------------------------------

## Floor, walls, windows, roof and lights of one room, and the wall around its doorway.
func _shell(i: int) -> void:
	var r: Array = FactoryTerrain.ROOMS[i]
	var id: String = r[0]
	var s0: float = r[1]
	var s1: float = r[2]
	var uc: float = r[3]
	var w: float = r[4]
	var h: float = r[5]
	var y0: float = r[6]
	var y1: float = r[7]
	var look: Array = LOOKS[id]
	var lower := Color(look[1])
	var upper := Color(look[2])
	var trim := Color(look[3])
	var small := id == "pass" or id == "chute"
	var slope := Basis(Vector3.RIGHT, atan2(y1 - y0, s1 - s0))
	var run := Vector2(s1 - s0, y1 - y0).length()
	var mid := Vector3(uc, (y0 + y1) * 0.5, -(s0 + s1) * 0.5)
	# Pieces of about 20 m, so lights and culling stay local.
	var n := maxi(1, int(round((s1 - s0) / 20.0)))
	for k in n:
		var b := MeshBuilder.new()
		var a0 := lerpf(s0, s1, float(k) / n)
		var a1 := lerpf(s0, s1, float(k + 1) / n)
		_floor_piece(uc, w, a0, a1, Color(look[0]))
		var len := run / n
		var c := Vector3(uc, (FactoryTerrain.floor_y(a0 + 0.01) + FactoryTerrain.floor_y(a1 - 0.01)) * 0.5, -(a0 + a1) * 0.5)
		if id == "duct":
			_duct_piece(b, c, len, lower, trim)
		else:
			for sd: float in [-1.0, 1.0]:
				var wall := Transform3D(slope, c + Vector3(sd * (w + 0.25), 0, 0))
				var face := 2 if sd > 0.0 else 1
				b.box(Mats.get_mat("paint"), wall * Transform3D(Basis(), Vector3(0, 1.3, 0)), Vector3(0.5, 2.6, len), lower, face)
				b.box(_solidm, wall * Transform3D(Basis(), Vector3(-sd * 0.06, 2.68, 0)), Vector3(0.62, 0.2, len), trim)
				b.box(Mats.get_mat("brick" if id == "press" else "plaster"), wall * Transform3D(Basis(), Vector3(0, 2.6 + (h - 2.6) * 0.5, 0)), Vector3(0.5, h - 2.6, len), upper, face)
				if not small:
					_window(b, wall * Transform3D(Basis(Vector3.UP, -sd * PI * 0.5), Vector3(-sd * 0.26, 3.9, 0)), minf(len * 0.62, 10.0), h - 5.6, trim)
					# Fat coloured pipes under the roof.
					for q in 2:
						var pc := Color(PLAY[(i + q * 2 + (1 if sd > 0.0 else 0)) % PLAY.size()])
						b.cylinder(_metal, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), wall * Vector3(-sd * (0.6 + q * 0.62), h - 0.75 - q * 0.05, -len * 0.5)), 0.24, 0.24, len, 10, pc, false, true)
						b.cylinder(_metal, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), wall * Vector3(-sd * (0.6 + q * 0.62), h - 0.75 - q * 0.05, -0.2)), 0.31, 0.31, 0.4, 10, pc.darkened(0.25), true, true)
			# Roof: solid over the sides, a skylight down the middle of the halls.
			var roof := Transform3D(slope, c + Vector3(0, h + 0.2, 0))
			if small:
				b.box(_solidm, roof, Vector3(w * 2.0 + 1.0, 0.4, len), upper.darkened(0.2), 12)
			else:
				var gap := 2.3
				var sw := (w + 0.5 - gap)
				for sd: float in [-1.0, 1.0]:
					b.box(_solidm, roof * Transform3D(Basis(), Vector3(sd * (gap + sw * 0.5), 0, 0)), Vector3(sw, 0.4, len), upper.darkened(0.12), 15)
				b.box(_solidm, roof * Transform3D(Basis(), Vector3(0, 0, len * 0.5 - 1.6)), Vector3(gap * 2.0, 0.4, 3.2), upper.darkened(0.12), 60)
				# Trusses.
				for q in 2:
					var tz := -len * 0.25 + q * len * 0.5
					var tr := roof * Transform3D(Basis(), Vector3(0, -0.5, tz))
					b.box(_metal, tr, Vector3(w * 2.0, 0.22, 0.24), trim.darkened(0.15))
					b.box(_metal, tr * Transform3D(Basis(), Vector3(0, 0.45, 0)), Vector3(w * 2.0, 0.12, 0.2), trim.darkened(0.15))
					for g in 8:
						b.box(_metal, tr * Transform3D(Basis(Vector3.BACK, 0.7 if g % 2 == 0 else -0.7), Vector3((g - 3.5) * w * 0.25, 0.22, 0)), Vector3(0.08, 0.6, 0.12), trim.darkened(0.15))
		add_child(b.build_instance("Room_%s_%d" % [id, k]))
	# What the plane bumps into.
	if id != "duct":
		for sd: float in [-1.0, 1.0]:
			_wall_box(mid + Vector3(sd * (w + 0.5), h * 0.5, 0), Vector3(1.0, h + 2.0, run + 0.2), slope)
		_wall_box(mid + Vector3(0, h + 0.5, 0), Vector3(w * 2.0 + 2.0, 1.4, run + 0.2), slope, "ceiling")
	# Doorway walls where a wide room meets a narrow one.
	if i > 0:
		_doorway(i)
	else:
		_end_wall(s0, 1.0, r)
	if i == FactoryTerrain.ROOMS.size() - 1:
		_end_wall(s1, -1.0, r)
	if not small and id != "duct":
		for k in 3:
			var ls := lerpf(s0, s1, (k + 0.5) / 3.0)
			var lc := Color(PLAY[(i + k) % PLAY.size()]).lerp(Color("#ffd9a0"), 0.35)
			_lamp(_p(ls, 0.0, h - 1.8), lc if id in ["laser", "gift", "duct"] else Color("#ffd9a0").lerp(lc, 0.25), 0.7, 4.6)
	elif small:
		_lamp(_p((s0 + s1) * 0.5, 0.0, h - 1.2) , Color("#ffcf8a"), 0.9, 2.2, 11.0)


func _floor_piece(uc: float, w: float, a0: float, a1: float, col: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_floor_mat)
	var y0 := FactoryTerrain.floor_y(a0 + 0.001)
	var y1 := FactoryTerrain.floor_y(a1 - 0.001)
	var nrm := Vector3(0, a1 - a0, -(y0 - y1)).normalized()
	for v in [[-w, a0], [-w, a1], [w, a1], [-w, a0], [w, a1], [w, a0]]:
		st.set_color(col)
		st.set_normal(nrm)
		st.set_uv(Vector2(v[0], v[1]))
		st.set_uv2(Vector2(w, 0))
		st.add_vertex(Vector3(uc + float(v[0]), y0 if v[1] == a0 else y1, -float(v[1])))
	var mi := MeshInstance3D.new()
	mi.name = "Floor"
	mi.mesh = st.commit()
	add_child(mi)


## A tall window with bars, facing local +Z, `ww` wide and `hh` high, standing on the origin.
func _window(b: MeshBuilder, xf: Transform3D, ww: float, hh: float, trim: Color) -> void:
	b.box(_pane, xf * Transform3D(Basis(), Vector3(0, hh * 0.5, 0.0)), Vector3(ww, hh, 0.05), Color("#8fb6d8"), 16)
	var frame := trim.lerp(Color("#3a3f4a"), 0.55)
	for e: float in [0.0, hh]:
		b.box(_solidm, xf * Transform3D(Basis(), Vector3(0, e, 0.06)), Vector3(ww + 0.3, 0.22, 0.22), frame)
	b.box(_solidm, xf * Transform3D(Basis(), Vector3(0, hh * 0.5, 0.05)), Vector3(ww, 0.08, 0.1), frame)
	var n := maxi(2, int(ww / 1.3))
	for k in n + 1:
		b.box(_solidm, xf * Transform3D(Basis(), Vector3(lerpf(-ww * 0.5, ww * 0.5, float(k) / n), hh * 0.5, 0.05)), Vector3(0.08 if k > 0 and k < n else 0.2, hh, 0.12), frame)


func _wall_box(center: Vector3, size: Vector3, basis := Basis(), kind := "wall") -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("kind", kind)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.transform = Transform3D(basis, center)
	body.add_child(cs)
	add_child(body)


## Fills the big room's end wall around the small room's opening, with a striped frame.
func _doorway(i: int) -> void:
	var a: Array = FactoryTerrain.ROOMS[i - 1]
	var c: Array = FactoryTerrain.ROOMS[i]
	var big := a if a[4] > c[4] else c
	var small := c if a[4] > c[4] else a
	var s: float = c[1]
	var y: float = c[6]
	var out := 1.0 if big == a else -1.0      # the wall stands on the small room's side
	var z := -s - out * 0.25
	var l0: float = big[3] - big[4]
	var l1: float = small[3] - small[4]
	var r1: float = small[3] + small[4]
	var r0: float = big[3] + big[4]
	var bh: float = big[5]
	var sh: float = small[5]
	var look: Array = LOOKS[big[0]]
	var b := MeshBuilder.new()
	for box in [[l0, l1, 0.0, bh], [r1, r0, 0.0, bh], [l1, r1, sh, bh]]:
		if box[1] - box[0] < 0.05:
			continue
		var ctr := Vector3((box[0] + box[1]) * 0.5, y + (box[2] + box[3]) * 0.5, z)
		var size := Vector3(box[1] - box[0], box[3] - box[2], 0.5)
		b.box_at(Mats.get_mat("brick" if big[0] == "press" else "plaster"), ctr, size, Color(look[2]), 0.0, 16 | 32)
		_wall_box(ctr, size)
		if box[2] == 0.0:
			b.box_at(Mats.get_mat("paint"), Vector3(ctr.x, y + 1.3, z), Vector3(size.x, 2.6, 0.56), Color(look[1]), 0.0, 16 | 32)
	for u: float in [l1 - 0.2, r1 + 0.2]:
		b.box_at(_stripe_mat, Vector3(u, y + sh * 0.5, z), Vector3(0.4, sh, 0.8))
	b.box_at(_stripe_mat, Vector3((l1 + r1) * 0.5, y + sh + 0.2, z), Vector3(r1 - l1 + 0.8, 0.4, 0.8))
	add_child(b.build_instance("Doorway"))
	for u in 9:
		_bulb(Vector3(lerpf(l1, r1, u / 8.0), y + sh + 0.62, z + 0.3), Color(PLAY[u % PLAY.size()]), 0.13)


func _end_wall(s: float, facing: float, r: Array) -> void:
	var b := MeshBuilder.new()
	var c := Vector3(r[3], float(r[6]) + float(r[5]) * 0.5, -s + facing * -0.25 * -1.0)
	c.z = -s + 0.25 * facing
	b.box_at(Mats.get_mat("plaster"), c, Vector3(r[4] * 2.0 + 1.0, r[5], 0.5), Color(LOOKS[r[0]][2]), 0.0, 16 | 32)
	b.box_at(Mats.get_mat("paint"), Vector3(c.x, float(r[6]) + 1.3, c.z), Vector3(r[4] * 2.0, 2.6, 0.56), Color(LOOKS[r[0]][1]), 0.0, 16 | 32)
	add_child(b.build_instance("EndWall"))
	_wall_box(c, Vector3(r[4] * 2.0 + 1.0, r[5], 0.5))


# --- 1: the loading dock ---------------------------------------------------------------------------

## A full wall across the hall at `s` with an opening `ow` wide and `oh` high.
func _portal(s: float, ow: float, oh: float, text: String) -> void:
	var r: Array = FactoryTerrain.ROOMS[FactoryTerrain.room_index(s)]
	var w: float = r[4]
	var h: float = r[5]
	var look: Array = LOOKS[r[0]]
	var b := MeshBuilder.new()
	var parts := []
	for sd: float in [-1.0, 1.0]:
		parts.append(_box(Vector3(sd * (ow + w) * 0.5, h * 0.5, 0), Vector3(w - ow, h, 0.5)))
	parts.append(_box(Vector3(0, (oh + h) * 0.5, 0), Vector3(ow * 2.0, h - oh, 0.5)))
	for q in parts:
		b.box(Mats.get_mat("paint"), q[1], q[2], Color(look[1]).lerp(Color.WHITE, 0.12))
	for sd: float in [-1.0, 1.0]:
		b.box_at(_stripe_mat, Vector3(sd * (ow + 0.2), oh * 0.5, 0.0), Vector3(0.4, oh, 0.9))
	b.box_at(_stripe_mat, Vector3(0, oh + 0.2, 0), Vector3(ow * 2.0 + 0.8, 0.4, 0.9))
	var m := _machine("wall", s, parts, b.build(), null)
	(m.body as Node3D).position = _p(s)
	# (Static machines keep their parts in world space for clearance().)
	for q in m.parts:
		q[1] = Transform3D(Basis(), _p(s)) * (q[1] as Transform3D)
	if text != "":
		_sign(text, _p(s, 0.0, oh + (h - oh) * 0.55) + Vector3(0, 0, 0.3), Color("#fff6e0"))


## A ribbed roller-shutter panel, w x h, origin at its bottom middle, striped along the bottom.
func _shutter_mesh(w: float, h: float, col: Color, edge := "bottom") -> Mesh:
	return _shared("shutter%.1f_%.1f_%s_%s" % [w, h, col.to_html(), edge], func(b: MeshBuilder):
		b.box_at(_solidm, Vector3(0, h * 0.5, 0), Vector3(w, h, 0.22), col)
		var n := int(h / 0.45)
		for k in n:
			b.box_at(_solidm, Vector3(0, (k + 0.5) * h / n, 0.13), Vector3(w, h / n * 0.55, 0.08), col.lightened(0.12))
		var up := edge in ["top", "bottom"]
		var at := Vector3(0, 0.25 if edge == "bottom" else h - 0.25, 0) if up else Vector3((w * 0.5 - 0.25) * (-1.0 if edge == "left" else 1.0), h * 0.5, 0)
		b.box_at(_stripe_mat, at, Vector3(w + 0.02, 0.5, 0.42) if up else Vector3(0.5, h, 0.42)))


func _dock() -> void:
	# The kid throws from a stack of crates.
	var b := MeshBuilder.new()
	for q in [[-1.7, 0.0, 0.0], [0.15, 0.0, 0.1], [1.9, 0.0, -0.1], [-0.9, 1.6, 0.0], [0.9, 1.6, 0.05]]:
		_crate(b, _p(1.0 + q[2], q[0], q[1]), 1.6, 0.0)
	add_child(b.build_instance("CrateStack"))
	_wall_box(_p(1.0, 0.0, 1.6), Vector3(3.5, 3.2, 1.7), Basis(), "crate")
	# Shutter that drops and lifts.
	_portal(40.0, 5.0, 7.0, "TOY FACTORY")
	var at40 := _p(40.0)
	_machine("shutter", 40.0, [_box(Vector3(0, 4.0, 0), Vector3(10.0, 8.0, 0.4))], _shutter_mesh(10.0, 8.0, Color("#e8483f")),
		func(t: float) -> Transform3D: return Transform3D(Basis(), at40 + Vector3(0, 0.3 + 6.4 * (1.0 - _shut(t, 6.0, 0.25)), -0.5)))
	# A pair of sliding doors whose gap wanders from side to side.
	_portal(64.0, 6.2, 6.6, "")
	_sliding_pair(64.4, 6.2, 6.6, 1.9, 3.6, 4.0, 0.0, "shutter", Color("#f7b32b"))
	# Top and bottom halves that take turns.
	_portal(86.0, 5.2, 7.2, "")
	var at86 := _p(86.0)
	_machine("shutter", 86.4, [_box(Vector3(0, 3.6, 0), Vector3(10.4, 7.2, 0.4))], _shutter_mesh(10.4, 7.2, Color("#2f9e8f")),
		func(t: float) -> Transform3D: return Transform3D(Basis(), at86 + Vector3(0, 5.4 + 1.7 * _wave(t, 4.0), -0.5)))
	_machine("shutter", 87.0, [_box(Vector3(0, 3.6, 0), Vector3(10.4, 7.2, 0.4))], _shutter_mesh(10.4, 7.2, Color("#3b7dd8"), "top"),
		func(t: float) -> Transform3D: return Transform3D(Basis(), at86 + Vector3(0, -5.1 + 1.7 * _wave(t, 4.0), -1.1)))
	# Crates swinging by on two overhead rails.
	_hook_row(104.0, "crate", 2.2, 3.4, 6.4, 2.13333, 0.0)
	_hook_row(112.0, "crate", 2.2, 6.4, 6.4, -2.13333, 0.35)


func _crate(b: MeshBuilder, base: Vector3, size: float, yaw: float, col := Color("#c99a62")) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), base + Vector3(0, size * 0.5, 0))
	b.box(Mats.get_mat("wood"), xf, Vector3.ONE * size * 0.96, col)
	var e := size * 0.5
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			b.box(Mats.get_mat("wood"), xf * Transform3D(Basis(), Vector3(x * (e - 0.07), 0, z * (e - 0.07))), Vector3(0.18, size, 0.18), col.darkened(0.22))
		b.box(Mats.get_mat("wood"), xf * Transform3D(Basis(Vector3.BACK, x * PI * 0.25), Vector3(0, 0, e - 0.01)), Vector3(0.16, size * 1.25, 0.05), col.darkened(0.15))
	for y: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			b.box(Mats.get_mat("wood"), xf * Transform3D(Basis(), Vector3(0, y * (e - 0.07), z * (e - 0.07))), Vector3(size, 0.18, 0.18), col.darkened(0.22))


## Two doors with a gap (half width `gap`) whose middle swings `swing` metres either way.
func _sliding_pair(s: float, ow: float, oh: float, gap: float, swing: float, period: float, phase: float, kind: String, col: Color) -> void:
	var base := _p(s)
	var pw := ow * 2.0 + 2.0
	for sd: float in [-1.0, 1.0]:
		var mesh := _shutter_mesh(pw, oh, col, "right" if sd < 0.0 else "left")
		_machine(kind, s, [_box(Vector3(0, oh * 0.5, 0), Vector3(pw, oh, 0.4))], mesh,
			func(t: float) -> Transform3D: return Transform3D(Basis(), base + Vector3(swing * _wave(t, period, phase) + sd * (gap + pw * 0.5), 0.02, -0.2)))


## Things hanging from an overhead rail, crossing the hall at `speed`, `gap` metres apart.
func _hook_row(s: float, toy: String, size: float, up: float, gap: float, speed: float, phase: float) -> void:
	var r: Array = FactoryTerrain.ROOMS[FactoryTerrain.room_index(s)]
	var w: float = r[4]
	var h: float = r[5]
	var base := _p(s)
	var b := MeshBuilder.new()
	b.box_at(_metal, base + Vector3(0, h - 0.95, 0), Vector3(w * 2.0, 0.22, 0.3), Color("#f7b32b"))
	_hatches(b, s, up - 0.4, minf(h - 1.2, up + size + 1.0), size + 0.8)
	add_child(b.build_instance("Rail"))
	var n := int(ceil((w * 2.0 + 5.0) / gap))
	var span := n * gap
	var mesh := _shared("hook_%s_%.1f_%.1f" % [toy, size, h - up], func(m: MeshBuilder):
		m.box_at(_metal, Vector3(0, size + (h - 1.0 - up - size) * 0.5, 0), Vector3(0.1, h - 1.0 - up - size, 0.1), Color("#4a4f5a"))
		m.box_at(_metal, Vector3(0, h - 1.05 - up, 0), Vector3(0.5, 0.3, 0.5), Color("#e8483f"))
		if toy == "crate":
			_crate(m, Vector3.ZERO, size, 0.0)
		else:
			_toy(m, toy, size, 0))
	var parts := [_box(Vector3(0, size * 0.5, 0), Vector3.ONE * size * (0.98 if toy == "crate" else 0.78)),
		_rod(Vector3(0, size + (h - 1.0 - up - size) * 0.5, 0), 0.08, h - 1.0 - up - size)]
	for k in n:
		_machine("crate" if toy == "crate" else "toy", s, parts, mesh, func(t: float) -> Transform3D:
			var u := fposmod((k + phase) * gap + speed * t, span) - span * 0.5
			return Transform3D(Basis(Vector3.BACK, 0.06 * sin(t * 2.0 + k)), base + Vector3(u, up, 0)))


## Dark openings in both side walls where things ride in and out.
func _hatches(b: MeshBuilder, s: float, y0: float, y1: float, wide: float) -> void:
	var r: Array = FactoryTerrain.ROOMS[FactoryTerrain.room_index(s)]
	for sd: float in [-1.0, 1.0]:
		var c := _p(s, sd * (float(r[4]) - 0.04), (y0 + y1) * 0.5)
		b.box_at(_solidm, c, Vector3(0.12, y1 - y0, wide), Color("#23262e"))
		b.box_at(_stripe_mat, c + Vector3(0, (y1 - y0) * 0.5 + 0.15, 0), Vector3(0.3, 0.3, wide + 0.6))
		for z: float in [-1.0, 1.0]:
			b.box_at(_stripe_mat, c + Vector3(0, 0, z * (wide * 0.5 + 0.15)), Vector3(0.3, y1 - y0, 0.3))


# --- 2: the stamping hall --------------------------------------------------------------------------

func _press_hall() -> void:
	# Phase of each of the four presses in a row; at least one is always up.
	var rows := [[150.0, 4.0, [0.0, 0.5, 0.0, 0.5]], [167.0, 4.0, [0.0, 0.25, 0.5, 0.75]], [184.0, 3.0, [0.66, 0.33, 0.0, 0.33]],
		[201.0, 3.0, [0.75, 0.5, 0.25, 0.0]], [218.0, 3.0, [0.0, 0.5, 0.5, 0.0]], [234.0, 2.4, [0.0, 0.33, 0.66, 0.0]]]
	var b := MeshBuilder.new()
	for ri in rows.size():
		var s: float = rows[ri][0]
		var col := Color(PLAY[ri % PLAY.size()])
		var mesh := _shared("press%d" % ri, func(m: MeshBuilder):
			m.box_at(_solidm, Vector3(0, 0.95, 0), Vector3(3.0, 1.1, 2.4), col)
			m.box_at(_stripe_mat, Vector3(0, 0.2, 0), Vector3(3.12, 0.4, 2.52))
			m.box_at(_solidm, Vector3(0, 1.6, 0), Vector3(2.2, 0.3, 1.8), col.darkened(0.25))
			for x: float in [-0.7, 0.7]:
				m.cylinder(_metal, Transform3D(Basis(), Vector3(x, 1.7, 0)), 0.24, 0.24, 8.0, 10, Color("#c9d2da"), false, true)
			m.cylinder(_metal, Transform3D(Basis(), Vector3(0, 1.7, 0)), 0.42, 0.42, 8.0, 12, Color("#8a939e"), false, true)
			# A star stamped on the front.
			for k in 5:
				var a := TAU * k / 5.0
				m.tri(_solidm, Vector3(0, 0.95, 1.22), Vector3(sin(a - 0.5) * 0.17, 0.95 + cos(a - 0.5) * 0.17, 1.22), Vector3(sin(a) * 0.42, 0.95 + cos(a) * 0.42, 1.22), Color("#fff3d6"))
				m.tri(_solidm, Vector3(0, 0.95, 1.22), Vector3(sin(a) * 0.42, 0.95 + cos(a) * 0.42, 1.22), Vector3(sin(a + 0.5) * 0.17, 0.95 + cos(a + 0.5) * 0.17, 1.22), Color("#fff3d6")))
		var parts := [_box(Vector3(0, 0.88, 0), Vector3(3.1, 1.76, 2.45)), _box(Vector3(0, 5.6, 0), Vector3(1.9, 8.0, 0.84))]
		for k in 4:
			var base := _p(s, (k - 1.5) * 3.2)
			var per: float = rows[ri][1]
			var ph: float = rows[ri][2][k]
			_machine("press", s, parts, mesh, func(t: float) -> Transform3D:
				return Transform3D(Basis(), base + Vector3(0, lerpf(7.7, 0.32, _stamp(t, per, ph)), 0)), 3.5)
			# Its bed: a low plate with a half-made toy on it.
			b.box_at(_metal, base + Vector3(0, 0.12, 0), Vector3(3.1, 0.24, 2.5), Color("#59616e"))
			b.box_at(_stripe_mat, base + Vector3(0, 0.05, 1.45), Vector3(3.1, 0.1, 0.4))
			_bulb(base + Vector3(0, 9.0, 1.1), Color("#ff5a4a") if k % 2 == 0 else Color("#ffd05a"), 0.16)
		for sd: float in [-1.0, 1.0]:
			b.box_at(_metal, _p(s, sd * 6.85, 5.0), Vector3(0.7, 10.0, 1.6), Color("#3a3f4a"))
			b.box_at(_stripe_mat, _p(s, sd * 6.85, 1.2), Vector3(0.76, 2.4, 1.66))
			_static_part("press", s, _box(_p(s, sd * 6.85, 5.0), Vector3(0.7, 10.0, 1.6)))
		b.box_at(_solidm, _p(s, 0.0, 9.55), Vector3(14.2, 0.8, 1.8), Color("#3a3f4a"))
	add_child(b.build_instance("PressFrames"))
	_sign("STAMPING", _p(132.4, -1.4, 8.4) + Vector3(0, 0, 0.6), Color("#c8423b"), 0.012)


## A fixed obstacle whose looks are drawn elsewhere (its part is in world space).
func _static_part(kind: String, s: float, part: Array) -> void:
	_machine(kind, s, [part], null, null, 3.5)


# --- 3: the clockworks -----------------------------------------------------------------------------

## A flat ring with teeth, facing +Z and -Z.
func _gear_ring(b: MeshBuilder, r_in: float, r_out: float, thick: float, teeth: int, tooth: float, col: Color, z := 0.0) -> void:
	var n := maxi(24, teeth * 2)
	for i in n:
		var a := TAU * i / n
		var c := TAU * (i + 1) / n
		var da := Vector3(sin(a), cos(a), 0)
		var dc := Vector3(sin(c), cos(c), 0)
		var f := Vector3(0, 0, z + thick * 0.5)
		var k := Vector3(0, 0, z - thick * 0.5)
		b.quad(_metal, dc * r_in + f, da * r_in + f, da * r_out + f, dc * r_out + f, col)
		b.quad(_metal, da * r_in + k, dc * r_in + k, dc * r_out + k, da * r_out + k, col)
		b.quad(_metal, da * r_out + f, da * r_out + k, dc * r_out + k, dc * r_out + f, col.darkened(0.2))
		b.quad(_metal, da * r_in + k, da * r_in + f, dc * r_in + f, dc * r_in + k, col.darkened(0.2))
	for i in teeth:
		var a := TAU * i / teeth
		b.box(_metal, Transform3D(Basis(Vector3.BACK, -a), Vector3(sin(a) * (r_out + tooth * 0.45), cos(a) * (r_out + tooth * 0.45), z)), Vector3(TAU * r_out / teeth * 0.5, tooth, thick), col)


## A wall with a round hole of radius `r`, middle `cy` above the floor, faced with brass.
func _round_wall(s: float, r: float, cy: float, kind: String) -> void:
	var room: Array = FactoryTerrain.ROOMS[FactoryTerrain.room_index(s)]
	var w: float = room[4]
	var h: float = room[5]
	var look: Array = LOOKS[room[0]]
	var b := MeshBuilder.new()
	var n := 48
	for i in n:
		var pts := []
		for q in [i, i + 1]:
			var a: float = TAU * q / n
			var d := Vector2(sin(a), cos(a))
			# Out to the room's rectangle.
			var tx := w / maxf(absf(d.x), 0.0001)
			var ty := ((h - cy) if d.y > 0.0 else cy) / maxf(absf(d.y), 0.0001)
			pts.append([d * r, d * minf(tx, ty)])
		for z: float in [0.3, -0.3]:
			var i0 := Vector3(pts[0][0].x, pts[0][0].y, z)
			var o0 := Vector3(pts[0][1].x, pts[0][1].y, z)
			var i1 := Vector3(pts[1][0].x, pts[1][0].y, z)
			var o1 := Vector3(pts[1][1].x, pts[1][1].y, z)
			if z > 0.0:
				b.quad(Mats.get_mat("paint"), i1, i0, o0, o1, Color(look[1]))
			else:
				b.quad(Mats.get_mat("paint"), i0, i1, o1, o0, Color(look[1]))
		var a0 := Vector3(pts[0][0].x, pts[0][0].y, 0)
		var a1 := Vector3(pts[1][0].x, pts[1][0].y, 0)
		b.quad(_stripe_mat, a0 + Vector3(0, 0, -0.45), a0 + Vector3(0, 0, 0.45), a1 + Vector3(0, 0, 0.45), a1 + Vector3(0, 0, -0.45), Color.WHITE)
	var c := _p(s, 0.0, cy)
	var m := _machine(kind, s, [["hole", Transform3D(), Vector3(r, 0, 0.6)]], b.build(), null)
	(m.body as Node3D).position = c
	m.parts[0][1] = Transform3D(Basis(), c)
	for i in 24:
		var a := TAU * i / 24.0
		_bulb(c + Vector3(sin(a) * (r + 1.0), cos(a) * (r + 1.0), 0.4) if absf(cos(a)) * (r + 1.0) < minf(cy, h - cy) - 0.3 else c + Vector3(sin(a) * (r + 0.35), cos(a) * (r + 0.35), 0.4), Color("#ffd27a"), 0.1)


## A big wheel turning in front of a round hole: fly between its spokes.
func _spoke_gate(s: float, r: float, cy: float, spokes: int, period: float, phase: float, col: Color, kind := "gear") -> void:
	var c := _p(s, 0.0, cy)
	var mesh := _shared("spokes_%s_%d_%.1f_%s" % [kind, spokes, r, col.to_html()], func(b: MeshBuilder):
		if kind == "gear":
			_gear_ring(b, r - 0.15, r + 0.55, 0.4, 28, 0.45, col)
			_gear_ring(b, 0.3, 1.0, 0.7, 12, 0.3, Color("#c8743a"))
			b.cylinder(_metal, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.5)), 0.5, 0.5, 1.0, 14, Color("#8a5a34"), true, true)
			for k in spokes:
				var sb := Basis(Vector3.BACK, TAU * k / spokes)
				b.box(_metal, Transform3D(sb, sb * Vector3(0, r * 0.5 + 0.3, 0)), Vector3(0.75, r - 0.7, 0.4), col.lightened(0.08))
				b.box(_stripe_mat, Transform3D(sb, sb * Vector3(0, r * 0.5 + 0.3, 0.0)), Vector3(0.36, r - 1.4, 0.5))
				b.sphere(_metal, sb * Vector3(0, r - 0.4, 0.2), Vector3.ONE * 0.22, 5, 8, Color("#f3d08a"))
		else:
			b.sphere(_metal, Vector3.ZERO, Vector3(0.85, 0.85, 0.7), 8, 14, Color("#f7b32b"))
			for k in spokes:
				var sb := Basis(Vector3.BACK, TAU * k / spokes) * Basis(Vector3.UP, 0.5)
				b.loft(_solidm, [MeshBuilder.ring(sb * Vector3(0, 0.5, 0), 0.32, 0.1, 10, 3.0, sb), MeshBuilder.ring(sb * Vector3(0, r * 0.5, 0), 0.72, 0.09, 10, 3.0, sb), MeshBuilder.ring(sb * Vector3(0, r - 0.5, 0), 0.92, 0.07, 10, 3.0, sb), MeshBuilder.ring(sb * Vector3(0, r - 0.25, 0), 0.75, 0.05, 10, 3.0, sb)], col)
				b.box(_stripe_mat, Transform3D(sb, sb * Vector3(0, r - 0.85, 0)), Vector3(1.86, 0.4, 0.22)))
	var parts := [_ball(Vector3.ZERO, 0.95 if kind == "gear" else 0.8)]
	for k in spokes:
		var sb := Basis(Vector3.BACK, TAU * k / spokes)
		if kind == "gear":
			parts.append(_box(sb * Vector3(0, r * 0.5 + 0.2, 0), Vector3(0.75, r - 0.4, 0.45), sb))
		else:
			var tb := sb * Basis(Vector3.UP, 0.5)
			parts.append(_box(sb * Vector3(0, r * 0.5 + 0.1, 0), Vector3(1.5, r - 0.6, 0.18), tb))
	_machine(kind, s, parts, mesh, func(t: float) -> Transform3D:
		return Transform3D(Basis(Vector3.BACK, TAU * (t / period + phase)), c), 3.0)


## A ball on a rod swinging across the hall.
func _pendulum(s: float, pivot_up: float, length: float, reach_angle: float, period: float, phase: float, ball_r: float, kind: String, mesh: Mesh) -> void:
	var c := _p(s, 0.0, pivot_up)
	_machine(kind, s, [_ball(Vector3(0, -length, 0), ball_r), _rod(Vector3(0, -length * 0.5, 0), 0.1, length)], mesh, func(t: float) -> Transform3D:
		return Transform3D(Basis(Vector3.BACK, reach_angle * _wave(t, period, phase)), c))


func _clock_hall() -> void:
	var brass := Color("#e0a63f")
	_round_wall(276.0, 4.5, 5.1, "gear")
	_spoke_gate(275.2, 4.5, 5.1, 3, 9.0, 0.0, brass)
	var bob := _shared("bob", func(b: MeshBuilder):
		b.box_at(_metal, Vector3(0, -2.9, 0), Vector3(0.18, 5.8, 0.18), Color("#8a5a34"))
		b.sphere(_metal, Vector3(0, -6.2, 0), Vector3(1.25, 1.25, 0.6), 10, 18, brass)
		b.sphere(_metal, Vector3(0, -6.2, 0.25), Vector3(0.8, 0.8, 0.5), 8, 14, Color("#f6d27a"))
		b.box_at(_stripe_mat, Vector3(0, -4.6, 0), Vector3(0.3, 0.7, 0.3)))
	_pendulum(293.0, 10.2, 6.2, 0.85, 4.0, 0.0, 1.15, "gear", bob)
	_pendulum(301.0, 10.2, 6.2, 0.85, 4.0, 0.33, 1.15, "gear", bob)
	_round_wall(318.0, 4.5, 5.1, "gear")
	_spoke_gate(317.2, 4.5, 5.1, 3, -7.2, 0.1, Color("#c8743a"))
	# Two toothed rollers, floor and ceiling, whose gap rises and sinks.
	var roller := _shared("roller", func(b: MeshBuilder):
		b.cylinder(_metal, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(7.0, 0, 0)), 2.6, 2.6, 14.0, 24, Color("#b98a3a"), true, true)
		for k in 14:
			var a := TAU * k / 14.0
			b.box(_metal, Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, cos(a) * 2.75, sin(a) * 2.75)), Vector3(13.6, 0.7, 0.55), brass)
		for x: float in [-4.5, 0.0, 4.5]:
			b.cylinder(_stripe_mat, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x + 0.4, 0, 0)), 2.75, 2.75, 0.8, 24, Color.WHITE, true, true))
	var c337 := _p(337.0)
	for sd: float in [-1.0, 1.0]:
		var turn := 1.3 * sd
		_machine("gear", 337.0, [["rod", Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), Vector3(3.0, 20.0, 0)]], roller, func(t: float) -> Transform3D:
			return Transform3D(Basis(Vector3.RIGHT, turn * t), c337 + Vector3(0, 5.2 + 2.0 * _wave(t, 4.0, 0.1) + sd * 4.75, 0)), 6.0)
	_round_wall(358.0, 4.5, 5.1, "gear")
	_spoke_gate(357.2, 4.5, 5.1, 4, 9.6, 0.0, Color("#5f9e8f"))
	# Idle clockwork on the walls.
	var b := MeshBuilder.new()
	for k in 12:
		var s := 266.0 + k * 10.0
		if absf(s - 337.0) < 5.0:
			continue
		var sd := -1.0 if k % 2 == 0 else 1.0
		var g := MeshBuilder.new()
		_gear_ring(g, 0.5, 1.5, 0.25, 14, 0.35, Color(["#e0a63f", "#c8743a", "#5f9e8f"][k % 3]))
		for q in 3:
			var sb := Basis(Vector3.BACK, TAU * q / 3.0)
			g.box(_metal, Transform3D(sb, sb * Vector3(0, 0.3, 0)), Vector3(0.25, 0.8, 0.2), Color("#8a5a34"))
		var mi := g.build_instance("WallGear")
		mi.transform = Transform3D(Basis(Vector3.UP, -sd * PI * 0.5), _p(s, sd * 7.35, 1.9 + (k % 3) * 0.3))
		add_child(mi)
	add_child(b.build_instance("Clockwork"))
	_sign("CLOCKWORKS", _p(260.4, 0.0, 8.6) + Vector3(-2.0, 0, 11.2), Color("#d79a35"), 0.012)
	# Flight 1 lands on the toy train's flat wagon.
	var tb := MeshBuilder.new()
	_wagon(tb, _p(383.0))
	add_child(tb.build_instance("ToyWagon"))


## The landing wagon: a round wooden deck, 0.7 m high, on red wheels.
func _wagon(b: MeshBuilder, c: Vector3) -> void:
	b.cylinder(Mats.get_mat("wood"), Transform3D(Basis(), c + Vector3(0, 0.42, 0)), 2.9, 2.9, 0.26, 28, Color("#e8c389"), true, true)
	b.cylinder(_solidm, Transform3D(Basis(), c + Vector3(0, 0.3, 0)), 2.7, 2.98, 0.2, 28, Color("#3b7dd8"), true, true)
	for x: float in [-1.7, 1.7]:
		for z: float in [-1.5, 1.5]:
			b.cylinder(_solidm, Transform3D(Basis(Vector3.BACK, PI * 0.5), c + Vector3(x + 0.15, 0.36, z)), 0.36, 0.36, 0.3, 14, Color("#e8483f"), true, true)


# --- 4: the paint shop -----------------------------------------------------------------------------

func _paint_hall() -> void:
	# Buckets of paint swinging one after the other.
	var k := 0
	for q in [[440.0, 4.0, 0.0], [448.0, 4.0, 0.3], [456.0, 4.0, 0.6]]:
		var col := Color(PLAY[k])
		var mesh := _shared("bucket%d" % k, func(b: MeshBuilder):
			b.box_at(_metal, Vector3(0, -2.4, 0), Vector3(0.12, 4.8, 0.12), Color("#59616e"))
			b.cylinder(_metal, Transform3D(Basis(), Vector3(0, -6.7, 0)), 0.95, 1.2, 1.9, 18, Color("#dfe5ea"), true, true)
			b.cylinder(_solidm, Transform3D(Basis(), Vector3(0, -6.2, 0)), 1.05, 1.14, 0.8, 18, col, false, true)
			b.sphere(_solidm, Vector3(0, -4.85, 0), Vector3(1.12, 0.3, 1.12), 5, 16, col)
			for d in 6:
				var a := TAU * d / 6.0
				b.sphere(_solidm, Vector3(sin(a) * 1.16, -5.3 - 0.3 * (d % 3), cos(a) * 1.16), Vector3(0.16, 0.5, 0.1), 5, 6, col))
		_pendulum(q[0], 9.7, 5.8, 0.95, q[1], q[2], 1.2, "paint", mesh)
		k += 1
	# Rows of paint fountains: a bubble warns, then the column shoots up.
	var rows := [[474.0, 3.0, [0.0, 0.5, 0.0, 0.5]], [488.0, 3.0, [0.0, 0.33, 0.66, 0.0]], [502.0, 2.4, [0.5, 0.0, 0.5, 0.0]]]
	var b2 := MeshBuilder.new()
	for row in rows:
		for i in 4:
			var col := Color(PLAY[(i + k) % PLAY.size()])
			var base := _p(row[0], (i - 1.5) * 3.5)
			b2.cylinder(_metal, Transform3D(Basis(), base), 1.35, 1.15, 0.3, 20, Color("#59616e"), true, true)
			b2.cylinder(_solidm, Transform3D(Basis(), base + Vector3(0, 0.02, 0)), 1.0, 0.95, 0.33, 20, col, true, true)
			var mesh := _shared("fountain" + col.to_html(), func(b: MeshBuilder):
				var rings := []
				for r in 12:
					var f := r / 11.0
					rings.append(MeshBuilder.ring(Vector3(0, -9.0 + 9.0 * f, 0), 0.78 + 0.12 * sin(r * 2.1), 0.78 + 0.12 * cos(r * 1.7), 14))
				b.loft(_solidm, rings, col)
				b.sphere(_solidm, Vector3.ZERO, Vector3(1.2, 0.75, 1.2), 7, 14, col.lightened(0.12))
				for d in 7:
					var a := TAU * d / 7.0
					b.sphere(_solidm, Vector3(sin(a) * 1.25, 0.15 + 0.35 * (d % 2), cos(a) * 1.25), Vector3.ONE * (0.22 + 0.08 * (d % 3)), 5, 8, col))
			var per: float = row[1]
			var ph: float = row[2][i]
			_machine("paint", row[0], [_rod(Vector3(0, -4.4, 0), 0.8, 9.2), _ball(Vector3.ZERO, 0.95)], mesh, func(t: float) -> Transform3D:
				return Transform3D(Basis(Vector3.UP, t * 2.0), base + Vector3(0, _spout(t, per, ph), 0)))
	add_child(b2.build_instance("PaintPots"))
	# Paint rollers: the gap between them moves up and down.
	var rl := _shared("paintroller", func(b: MeshBuilder):
		b.cylinder(_solidm, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(7.8, 0, 0)), 2.7, 2.7, 15.6, 28, Color("#f7f2ea"), true, true)
		for q in 6:
			b.cylinder(_solidm, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-6.4 + q * 2.6 + 0.9, 0, 0)), 2.78, 2.78, 1.8, 28, Color(PLAY[q]), true, true))
	var c := _p(520.0)
	for sd: float in [-1.0, 1.0]:
		_machine("paint", 520.0, [["rod", Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), Vector3(2.8, 22.0, 0)]], rl, func(t: float) -> Transform3D:
			return Transform3D(Basis(Vector3.RIGHT, sd * t * 1.5), c + Vector3(0, 5.0 + 2.1 * _wave(t, 3.6) + sd * 4.5, 0)), 6.0)
	_sign("PAINT SHOP", _p(424.4, 4.0, 8.5) + Vector3(0, 0, -1.2), Color("#f07fa8"), 0.012)
	# Splashes on the walls and floor.
	var sp := MeshBuilder.new()
	for i in 46:
		var col := Color(PLAY[rng.randi() % PLAY.size()])
		var s := rng.randf_range(427.0, 533.0)
		var sz := rng.randf_range(0.3, 1.2)
		if i % 3 == 0:
			sp.sphere(_solidm, _p(s, rng.randf_range(-6.0, 6.0), 0.0), Vector3(sz, 0.02, sz * 0.8), 4, 12, col)
		else:
			var sd := -1.0 if i % 2 == 0 else 1.0
			var at := _p(s, sd * 8.0, rng.randf_range(0.8, 3.4))
			sp.sphere(_solidm, at, Vector3(0.03, sz, sz), 6, 12, col)
			sp.sphere(_solidm, at - Vector3(0, sz * 1.1, 0), Vector3(0.03, sz * 0.9, 0.09), 5, 6, col)
	add_child(sp.build_instance("Splashes", false))


## Height of a paint fountain's top at time t.
static func _spout(t: float, period: float, phase: float) -> float:
	var c := fposmod(t / period + phase, 1.0)
	if c < 0.4:
		return -1.2
	if c < 0.52:
		return lerpf(-1.2, 0.35, smoothstep(0.4, 0.46, c)) + 0.1 * sin(t * 24.0)
	if c < 0.6:
		return lerpf(0.35, 8.4, 1.0 - pow(1.0 - (c - 0.52) / 0.08, 2.0))
	if c < 0.84:
		return 8.4 + 0.25 * sin(t * 14.0)
	return lerpf(8.4, -1.2, pow((c - 0.84) / 0.16, 2.0))


# --- 5: the robots ---------------------------------------------------------------------------------

## A robot by the side wall swinging a giant toy across the hall on a long arm.
func _robot_arm(s: float, side: float, period: float, phase: float, toy: String, size: float, up: float, i: int) -> void:
	var b := MeshBuilder.new()
	var col := Color(PLAY[i % PLAY.size()])
	var foot := _p(s, side * 7.0)
	var boom := up + size + 0.75
	b.cylinder(_metal, Transform3D(Basis(), foot), 0.95, 0.8, 0.6, 16, Color("#3a3f4a"), true, true)
	b.cylinder(_solidm, Transform3D(Basis(), foot + Vector3(0, 0.6, 0)), 0.6, 0.5, boom - 1.0, 14, col, true, true)
	b.box_at(_stripe_mat, foot + Vector3(0, 1.4, 0), Vector3(1.15, 0.6, 1.15))
	add_child(b.build_instance("RobotFoot"))
	_static_part("robot", s, _box(foot + Vector3(0, boom * 0.5, 0), Vector3(1.2, boom, 1.2)))
	var length := 10.2
	var mesh := _shared("arm_%s_%.1f_%d" % [toy, size, i % PLAY.size()], func(m: MeshBuilder):
		# Points along -X from the shoulder: friendly head, two-part boom, claw and its toy.
		m.sphere(_solidm, Vector3(0, 0.2, 0), Vector3(0.95, 0.85, 0.95), 8, 14, col)
		for z: float in [-0.35, 0.35]:
			m.sphere(_solidm, Vector3(-0.72, 0.42, z), Vector3(0.2, 0.26, 0.24), 6, 10, Color("#fffaf0"))
			m.sphere(_solidm, Vector3(-0.88, 0.42, z), Vector3(0.1, 0.14, 0.12), 5, 8, Color("#23262e"))
		m.box_at(_metal, Vector3(0, 1.35, 0), Vector3(0.08, 0.6, 0.08), Color("#59616e"))
		m.sphere(_glow, Vector3(0, 1.7, 0), Vector3.ONE * 0.2, 5, 8, Color("#ff6a4a"))
		m.box_at(_solidm, Vector3(-length * 0.32, 0, 0), Vector3(length * 0.6, 0.62, 0.62), col)
		m.box_at(_metal, Vector3(-length * 0.75, 0, 0), Vector3(length * 0.5, 0.42, 0.42), Color("#dfe5ea"))
		m.sphere(_metal, Vector3(-length * 0.6, 0, 0), Vector3.ONE * 0.5, 6, 10, Color("#59616e"))
		m.cylinder(_metal, Transform3D(Basis(), Vector3(-length, -0.7, 0)), 0.3, 0.3, 0.9, 10, Color("#59616e"), true, true)
		for q in 3:
			var a := TAU * q / 3.0
			m.box(_metal, Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.35), Vector3(-length + sin(a) * 0.45, -0.75, cos(a) * 0.45)), Vector3(0.16, 0.8, 0.12), Color("#f7b32b"))
		var tb := MeshBuilder.new()
		_toy(m, toy, size, i, Transform3D(Basis(), Vector3(-length, -0.75 - size, 0))))
	var parts := [_box(Vector3(-length * 0.5, 0, 0), Vector3(length, 0.62, 0.62)), _box(Vector3(-length, -0.75 - size * 0.5, 0), Vector3(size * 0.82, size, size * 0.72))]
	var pivot := foot + Vector3(0, boom, 0)
	_machine("robot", s - 0.0, parts, mesh, func(t: float) -> Transform3D:
		# 0 = folded back along the wall (toward the oncoming plane), 1 = right across.
		var f := _shut(t, period, phase)
		var a := lerpf(-1.35, 0.25, f)
		return Transform3D(Basis(Vector3.UP, a if side > 0.0 else PI - a), pivot), 13.0)


func _robot_hall() -> void:
	var toys := ["block", "bear", "drum", "duck", "rocket", "robot"]
	var arms := [[566.0, 1.0, 4.0, 0.0, 1.0], [581.0, -1.0, 4.0, 0.2, 3.0], [596.0, 1.0, 4.0, 0.5, 1.6], [609.0, -1.0, 3.0, 0.0, 1.0], [622.0, 1.0, 3.0, 0.4, 3.0], [634.0, -1.0, 3.0, 0.7, 1.4]]
	for i in arms.size():
		_robot_arm(arms[i][0], arms[i][1], arms[i][2], arms[i][3], toys[i], 3.4, arms[i][4], i)
	# The end of the line: jaws from the floor and ceiling, left and right by turns.
	_portal(652.0, 6.4, 7.6, "")
	var c := _p(652.6)
	for q in [[-3.2, 0.2], [3.2, 0.7]]:
		var ux: float = q[0]
		var ph: float = q[1]
		_machine("shutter", 652.6, [_box(Vector3(0, 3.8, 0), Vector3(6.4, 7.6, 0.4))], _shutter_mesh(6.4, 7.6, Color("#f0763a")),
			func(t: float) -> Transform3D: return Transform3D(Basis(), c + Vector3(ux, 0.2 + 6.8 * (1.0 - _shut(t, 3.0, ph)), -0.2)))
	_sign("ROBOTS AT WORK", _p(546.4, 0.0, 8.5) + Vector3(0, 0, -1.2), Color("#f0763a"), 0.011)


# --- 6: the crossing belts -------------------------------------------------------------------------

## A belt across the hall with toys riding on it.
func _belt_row(s: float, toy: String, size: float, gap: float, speed: float, phase: float, deck := 0.7) -> void:
	var r: Array = FactoryTerrain.ROOMS[FactoryTerrain.room_index(s)]
	var w: float = r[4]
	var base := _p(s, 0.0, deck)
	var b := MeshBuilder.new()
	var deep := size * 0.9 + 0.5
	b.box_at(_solidm, base - Vector3(0, 0.18, 0), Vector3(w * 2.0, 0.36, deep), Color("#2b2f38"))
	for z: float in [-1.0, 1.0]:
		b.box_at(_stripe_mat, base + Vector3(0, -0.2, z * (deep * 0.5 + 0.1)), Vector3(w * 2.0, 0.5, 0.2))
	for k in 7:
		b.box_at(_metal, _p(s, (k - 3) * 2.4, (deck - 0.3) * 0.5), Vector3(0.24, deck - 0.3, deep * 0.8), Color("#59616e"))
	_hatches(b, s, deck, minf(float(r[5]) - 1.0, deck + size + 0.6), deep + 0.6)
	add_child(b.build_instance("Belt"))
	_static_part("wall", s, _box(base - Vector3(0, 0.3, 0), Vector3(w * 2.0, 0.6, deep + 0.4)))
	var n := int(ceil((w * 2.0 + size + 2.0) / gap))
	var span := n * gap
	for k in n:
		var col := (k * 2 + int(s)) % PLAY.size()
		var mesh := _shared("toy_%s_%.1f_%d" % [toy, size, col], func(m: MeshBuilder): _toy(m, toy, size, col))
		_machine("toy", s, _toy_parts(toy, size), mesh, func(t: float) -> Transform3D:
			var u := fposmod((k + phase) * gap + speed * t, span) - span * 0.5
			return Transform3D(Basis(Vector3.BACK, 0.04 * sin(t * 7.0 + k)), base + Vector3(u, 0.03 + 0.05 * absf(sin(t * 7.0 + k)), 0)))


func _belt_hall() -> void:
	_belt_row(694.0, "block", 3.0, 6.0, 2.0, 0.0)
	_hook_row(697.5, "bear", 3.0, 5.4, 6.0, -2.0, 0.2)
	_belt_row(714.0, "bear", 5.2, 7.5, 2.5, 0.3)
	_belt_row(730.0, "duck", 4.4, 7.0, -3.5, 0.0)
	_hook_row(733.8, "rocket", 3.6, 5.0, 7.0, 3.5, 0.5)
	_belt_row(748.0, "robot", 6.0, 7.5, 3.0, 0.1)
	_belt_row(763.0, "drum", 4.6, 7.0, -3.5, 0.6)
	_belt_row(771.0, "block", 4.0, 7.0, 3.5, 0.2)
	_sign("PACKING", _p(678.4, -4.6, 8.5) + Vector3(0, 0, -1.2), Color("#2f6f9f"), 0.012)
	# Flight 2 lands in a crate of soft wrapping.
	var b := MeshBuilder.new()
	_nest(b, _p(790.0), Color("#f7b32b"))
	add_child(b.build_instance("SoftCrate"))


## A round, low basket of coloured paper balls to land in (rim 0.5 m).
func _nest(b: MeshBuilder, c: Vector3, col: Color) -> void:
	b.cylinder(_solidm, Transform3D(Basis(), c), 3.3, 3.5, 0.4, 32, col, true, true)
	b.cylinder(_solidm, Transform3D(Basis(), c + Vector3(0, 0.38, 0)), 3.5, 3.5, 0.1, 32, Color("#fff6e0"), true, true)
	for k in 90:
		var a := k * 2.39996
		var r := sqrt(k / 90.0) * 3.15
		b.sphere(_solidm, c + Vector3(sin(a) * r, 0.42, cos(a) * r), Vector3(0.34, 0.12, 0.34), 5, 8, Color(PLAY[k % PLAY.size()]).lightened(0.25))


# --- 7: the fan duct -------------------------------------------------------------------------------

func _duct_piece(b: MeshBuilder, c: Vector3, len: float, col: Color, trim: Color) -> void:
	var n := 28
	var r := 5.2
	var mid := c + Vector3(0, r, 0)
	for i in n:
		var a := TAU * i / n
		var e := TAU * (i + 1) / n
		var p0 := Vector3(sin(a), cos(a), 0) * r
		var p1 := Vector3(sin(e), cos(e), 0) * r
		var h := Vector3(0, 0, len * 0.5)
		var shade := col.lightened(0.14) if i % 2 == 0 else col
		b.quad(_solidm, mid + p1 - h, mid + p1 + h, mid + p0 + h, mid + p0 - h, shade)
	for q in 4:
		var z := -len * 0.5 + (q + 0.5) * len / 4.0
		for i in n:
			var a := TAU * (i + 0.5) / n
			b.box(_metal, Transform3D(Basis(Vector3.BACK, -a), mid + Vector3(sin(a) * (r - 0.06), cos(a) * (r - 0.06), z)), Vector3(TAU * r / n * 1.05, 0.14, 0.3), trim if q % 2 == 0 else col.darkened(0.3))
	# Round walls for the plane to bump into.
	for i in 16:
		var a := TAU * i / 16.0
		_wall_box(mid + Vector3(sin(a), cos(a), 0) * (r + 0.4), Vector3(2.4, 0.8, len + 0.1), Basis(Vector3.BACK, -a))


func _duct() -> void:
	var fans := [[846.0, 3, 6.0, 0.0], [862.0, 3, -5.0, 0.1], [876.0, 4, 8.0, 0.0], [888.0, 3, -4.0, 0.2], [900.0, 4, 6.4, 0.05], [914.0, 3, -3.6, 0.0]]
	for i in fans.size():
		_spoke_gate(fans[i][0], 5.1, 5.2, fans[i][1], fans[i][2], fans[i][3], Color(PLAY[i % PLAY.size()]), "fan")
		var b := MeshBuilder.new()
		var c := _p(fans[i][0], 0.0, 5.2)
		b.cylinder(_metal, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 0, -1.6)), 0.55, 0.7, 1.3, 14, Color("#59616e"), true, true)
		add_child(b.build_instance("FanMotor"))
		_static_part("fan", float(fans[i][0]) + 0.9, _box(c + Vector3(0, 0, -0.95), Vector3(1.0, 1.0, 1.3)))
		for k in 14:
			var a := TAU * k / 14.0
			_bulb(c + Vector3(sin(a) * 4.95, cos(a) * 4.95, 1.2), Color(PLAY[i % PLAY.size()]).lightened(0.3), 0.1)
	for k in 5:
		_lamp(_p(842.0 + k * 20.0, 0.0, 8.2), Color(PLAY[k]).lerp(Color("#ffe6c0"), 0.4), 1.6, 3.0, 13.0)


# --- 8: the night watch (lasers) -------------------------------------------------------------------

## Glowing beams moving together. `beams`: [center, length, basis] in the machine's space.
func _laser(s: float, key: String, beams: Array, col: Color, fn: Callable) -> void:
	var mesh := _shared("laser_" + key, func(b: MeshBuilder):
		for q in beams:
			var xf := Transform3D(q[2], q[0]) * Transform3D(Basis(), Vector3(0, -float(q[1]) * 0.5, 0))
			b.cylinder(_beam_solid(col), xf, 0.07, 0.07, q[1], 6, Color.WHITE, false, true)
			b.cylinder(_beam_core(Color(col.r, col.g, col.b, 0.5)), xf, 0.13, 0.13, q[1], 8, Color.WHITE, false, true)
			b.cylinder(_beam_core(Color(col.r, col.g, col.b, 0.16)), xf, 0.32, 0.32, q[1], 8, Color.WHITE, false, true))
	var parts := []
	for q in beams:
		parts.append(_rod(q[0], 0.09, q[1], q[2]))
	_machine("laser", s, parts, mesh, fn, 3.0, false)


func _beam_solid(col: Color) -> Material:
	var key := "solid" + col.to_html()
	if not _beam_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col.lightened(0.25)
		m.disable_fog = true
		_beam_mats[key] = m
	return _beam_mats[key]


var _beam_mats := {}
func _beam_core(col: Color) -> Material:
	var key := col.to_html()
	if not _beam_mats.has(key):
		_beam_mats[key] = Mats.additive(col)
	return _beam_mats[key]


func _laser_hall() -> void:
	var red := Color(1.0, 0.16, 0.2)
	var cyan := Color(0.1, 0.8, 1.0)
	var pink := Color(1.0, 0.25, 0.8)
	var across := Basis(Vector3.BACK, PI * 0.5)
	var h := 9.5
	# Two level bars riding up and down out of step.
	for q in [[956.0, 4.0, 0.0], [964.0, 4.0, 0.4]]:
		var c := _p(q[0])
		var per: float = q[1]
		var ph: float = q[2]
		_laser(q[0], "bars", [[Vector3(0, -2.0, 0), 15.2, across], [Vector3(0, 2.0, 0), 15.2, across], [Vector3(0, -5.6, 0), 15.2, across], [Vector3(0, 5.6, 0), 15.2, across]], red,
			func(t: float) -> Transform3D: return Transform3D(Basis(), c + Vector3(0, 4.7 + 2.0 * _wave(t, per, ph), 0)))
	# Combs of upright beams with one gap, sliding from side to side.
	var comb := []
	for k in range(-11, 12):
		if absf(k) > 1:
			comb.append([Vector3(k * 1.25, h * 0.5, 0), h, Basis()])
	for q in [[980.0, 4.0, 0.0, 3.4], [1012.0, 3.0, 0.3, 3.8]]:
		var c := _p(q[0])
		var per: float = q[1]
		var ph: float = q[2]
		var sw: float = q[3]
		_laser(q[0], "comb", comb, cyan, func(t: float) -> Transform3D: return Transform3D(Basis(), c + Vector3(sw * _wave(t, per, ph), 0, 0)))
	# Turning crosses.
	var cross := [[Vector3.ZERO, 22.0, Basis()], [Vector3.ZERO, 22.0, across]]
	for q in [[996.0, 8.0], [1028.0, -6.4]]:
		var c := _p(q[0], 0.0, 4.7)
		var per: float = q[1]
		_laser(q[0], "cross", cross, pink, func(t: float) -> Transform3D: return Transform3D(Basis(Vector3.BACK, TAU * t / per), c))
	# The last one: bars and a comb together, a moving window.
	var c2 := _p(1046.0)
	var win := []
	for k in range(-11, 12):
		if absf(k) > 1:
			win.append([Vector3(k * 1.35, 0, 0), 24.0, Basis()])
	for y: float in [-1.9, 1.9]:
		win.append([Vector3(0, y, 0), 34.0, across])
	_laser(1046.0, "window", win, red, func(t: float) -> Transform3D:
		return Transform3D(Basis(), c2 + Vector3(3.2 * _wave(t, 4.0), 4.7 + 1.9 * _wave(t, 4.0, 0.25), 0)))
	# Housings on the walls.
	var b := MeshBuilder.new()
	for s: float in [956.0, 964.0, 980.0, 996.0, 1012.0, 1028.0, 1046.0]:
		for sd: float in [-1.0, 1.0]:
			b.box_at(_metal, _p(s, sd * 7.4, 4.75), Vector3(0.4, 9.4, 0.7), Color("#2b2d4a"))
			for k in 5:
				_bulb(_p(s, sd * 7.15, 1.2 + k * 1.8) + Vector3(0, 0, 0.3), red if k % 2 == 0 else cyan, 0.1)
		b.box_at(_metal, _p(s, 0.0, 9.2), Vector3(15.0, 0.4, 0.7), Color("#2b2d4a"))
		b.box_at(_metal, _p(s, 0.0, 0.05), Vector3(15.0, 0.12, 0.7), Color("#2b2d4a"))
	add_child(b.build_instance("LaserFrames"))
	_sign("NIGHT WATCH", _p(940.4, 2.0, 8.2) + Vector3(0, 0, -1.2), Color("#ff8a8a"), 0.012)


# --- 9: the gift hall ------------------------------------------------------------------------------

## Two padded walls closing in from the sides; the gap between them wanders.
func _rams(s: float, gap: float, swing: float, period: float, phase: float, col: Color) -> void:
	var base := _p(s)
	var mesh := _shared("ram" + col.to_html(), func(b: MeshBuilder):
		b.box_at(_solidm, Vector3(0, 4.6, 0), Vector3(12.0, 9.2, 2.4), col)
		for x in 6:
			b.box_at(_solidm, Vector3(-5.0 + x * 2.0, 4.6, 0), Vector3(0.7, 9.24, 2.46), Color("#fff6e0"))
		b.box_at(_solidm, Vector3(0, 4.6, 0), Vector3(12.1, 1.1, 2.6), Color("#f7c948"))
		for e: float in [-6.0, 6.0]:
			b.box_at(_stripe_mat, Vector3(e, 4.6, 0), Vector3(0.3, 9.2, 2.6)))
	for sd: float in [-1.0, 1.0]:
		_machine("ram", s, [_box(Vector3(0, 4.6, 0), Vector3(12.3, 9.2, 2.6))], mesh, func(t: float) -> Transform3D:
			return Transform3D(Basis(), base + Vector3(swing * _wave(t, period, phase) + sd * (gap + 6.15), 0.05, 0)), 4.0)


## Jack-in-the-boxes: a head on a spring that jumps up to `high`.
func _jacks(s: float, period: float, phases: Array) -> void:
	var b := MeshBuilder.new()
	for i in phases.size():
		var col := Color(PLAY[(i + int(s)) % PLAY.size()])
		var base := _p(s, (i - (phases.size() - 1) * 0.5) * 3.7)
		b.box_at(_solidm, base + Vector3(0, 0.75, 0), Vector3(2.3, 1.5, 2.3), col)
		b.box_at(_solidm, base + Vector3(0, 1.45, 0), Vector3(2.45, 0.2, 2.45), Color("#fff6e0"))
		b.box_at(_solidm, base + Vector3(0, 0.75, 1.17), Vector3(0.9, 0.9, 0.04), Color("#fff6e0"))
		_static_part("toy", s, _box(base + Vector3(0, 0.78, 0), Vector3(2.45, 1.56, 2.45)))
		var mesh := _shared("jack" + col.to_html(), func(m: MeshBuilder):
			var pts := PackedVector3Array()
			for k in 90:
				var a := k * 0.72
				pts.append(Vector3(sin(a) * 0.62, -k * 0.085 - 0.6, cos(a) * 0.62))
			m.tube(_metal, pts, 0.07, 4, Color("#dfe5ea"))
			m.sphere(_solidm, Vector3.ZERO, Vector3(1.05, 1.0, 1.0), 10, 16, Color("#ffdcb8"))
			m.cylinder(_solidm, Transform3D(Basis(), Vector3(0, 0.65, 0)), 0.92, 0.0, 1.5, 16, col, false, true)
			m.sphere(_solidm, Vector3(0, 2.15, 0), Vector3.ONE * 0.26, 6, 10, Color("#fff6e0"))
			m.cylinder(_solidm, Transform3D(Basis(), Vector3(0, 0.52, 0)), 1.0, 1.0, 0.24, 16, Color("#fff6e0"), true, true)
			m.sphere(_solidm, Vector3(0, -0.1, 1.0), Vector3.ONE * 0.24, 6, 10, Color("#e8483f"))
			for x: float in [-0.36, 0.36]:
				m.sphere(_solidm, Vector3(x, 0.22, 0.9), Vector3(0.13, 0.18, 0.1), 5, 8, Color("#23262e"))
				m.sphere(_solidm, Vector3(x * 1.7, -0.18, 0.82), Vector3(0.17, 0.12, 0.08), 5, 8, Color("#f59aa8"))
			m.sphere(_solidm, Vector3(0, -0.45, 0.88), Vector3(0.36, 0.1, 0.1), 5, 8, Color("#a8324a")))
		var ph: float = phases[i]
		_machine("toy", s, [_ball(Vector3.ZERO, 1.0), _rod(Vector3(0, 1.2, 0), 0.4, 2.0), _rod(Vector3(0, -4.0, 0), 0.62, 7.4)], mesh, func(t: float) -> Transform3D:
			var c := fposmod(t / period + ph, 1.0)
			var y := 0.2
			if c > 0.44 and c < 0.54:
				y = 0.2 + 0.7 * smoothstep(0.44, 0.48, c)
			elif c >= 0.54 and c < 0.86:
				y = 7.0 - 6.1 * exp(-(c - 0.54) * 22.0) * cos((c - 0.54) * 40.0)
			elif c >= 0.86:
				y = lerpf(7.0, 0.2, smoothstep(0.86, 1.0, c))
			return Transform3D(Basis(), base + Vector3(0, y, 0)))
	add_child(b.build_instance("JackBoxes"))


func _gift_hall() -> void:
	_rams(1090.0, 2.4, 3.4, 4.8, 0.0, Color("#e8483f"))
	_jacks(1106.0, 3.0, [0.0, 0.5, 0.0, 0.5])
	_rams(1122.0, 2.3, 3.4, 4.4, 0.3, Color("#2f9e8f"))
	for s: float in [1080.0, 1098.0, 1113.0, 1130.0]:
		_lamp(_p(s, 0.0, 6.5), Color("#ffd6a0"), 0.0, 3.6, 20.0)
	_jacks(1137.0, 2.4, [0.5, 0.0, 0.33, 0.66])
	_sign("GIFT WRAP", _p(1072.4, 1.0, 9.2) + Vector3(0, 0, -1.2), Color("#d1476b"), 0.012)
	# The last landing: a giant open present.
	var c := _p(1164.0)
	var b := MeshBuilder.new()
	_nest(b, c, Color("#d1476b"))
	for sd: float in [-1.0, 1.0]:
		b.box(_solidm, Transform3D(Basis(Vector3.BACK, sd * 0.5), c + Vector3(sd * 5.0, 1.2, 0)), Vector3(0.2, 3.0, 5.4), Color("#e8483f"))
		b.box(_solidm, Transform3D(Basis(Vector3.BACK, sd * 0.5), c + Vector3(sd * 4.98, 1.2, 0)), Vector3(0.26, 3.02, 0.9), Color("#f7c948"))
	b.box(_solidm, Transform3D(Basis(Vector3.RIGHT, -0.4), c + Vector3(0, 1.9, -5.6)), Vector3(7.0, 4.4, 0.2), Color("#e8483f"))
	b.box(_solidm, Transform3D(Basis(Vector3.RIGHT, -0.4), c + Vector3(0, 1.9, -5.58)), Vector3(1.0, 4.42, 0.26), Color("#f7c948"))
	for sd: float in [-1.0, 1.0]:
		b.sphere(_solidm, c + Vector3(sd * 1.2, 4.6, -6.6), Vector3(1.3, 0.75, 0.45), 8, 14, Color("#f7c948"))
	b.sphere(_solidm, c + Vector3(0, 4.5, -6.5), Vector3.ONE * 0.5, 7, 12, Color("#ffdf7a"))
	add_child(b.build_instance("GiantPresent"))
	for k in 60:
		var a := TAU * k / 60.0
		_bulb(c + Vector3(sin(a) * 3.62, 0.4, cos(a) * 3.62), Color(PLAY[k % PLAY.size()]).lightened(0.2), 0.09)


# --- Toys ------------------------------------------------------------------------------------------

## Exact-enough shapes of a toy of height `h` standing on the origin.
func _toy_parts(toy: String, h: float) -> Array:
	match toy:
		"block": return [_box(Vector3(0, h * 0.5, 0), Vector3.ONE * h * 0.96)]
		"drum": return [_box(Vector3(0, h * 0.45, 0), Vector3(h * 0.86, h * 0.9, h * 0.72))]
		"bear": return [_ball(Vector3(0, h * 0.34, 0), h * 0.32), _ball(Vector3(0, h * 0.74, 0), h * 0.24), _box(Vector3(0, h * 0.1, 0), Vector3(h * 0.6, h * 0.2, h * 0.5))]
		"duck": return [_ball(Vector3(0, h * 0.32, 0), h * 0.33), _ball(Vector3(-h * 0.12, h * 0.74, 0), h * 0.24)]
		"rocket": return [_rod(Vector3(0, h * 0.5, 0), h * 0.2, h), _box(Vector3(0, h * 0.15, 0), Vector3(h * 0.7, h * 0.28, h * 0.12))]
	return [_box(Vector3(0, h * 0.42, 0), Vector3(h * 0.62, h * 0.84, h * 0.36)), _box(Vector3(0, h * 0.86, 0), Vector3(h * 0.34, h * 0.28, h * 0.32))]


## Draws a toy of height `h` standing at `xf` (facing +Z). `c` picks its colour.
func _toy(b: MeshBuilder, toy: String, h: float, c: int, xf := Transform3D()) -> void:
	var col := Color(PLAY[c % PLAY.size()])
	var alt := Color(PLAY[(c + 2) % PLAY.size()])
	var cream := Color("#fff3da")
	var dark := Color("#2a2622")
	var o := xf.origin
	var ball := func(p: Vector3, r: Vector3, k: Color) -> void: b.sphere(_solidm, o + p * h, r * h, 8 if _fine else 5, 12 if _fine else 8, k)
	match toy:
		"block":
			var e := h * 0.48
			b.box_at(_solidm, o + Vector3(0, h * 0.5, 0), Vector3.ONE * h * 0.9, cream)
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					b.box_at(_solidm, o + Vector3(x * (e - h * 0.05), h * 0.5, z * (e - h * 0.05)), Vector3(h * 0.12, h * 0.96, h * 0.12), col)
				for y: float in [-1.0, 1.0]:
					b.box_at(_solidm, o + Vector3(0, h * 0.5 + y * (e - h * 0.05), x * (e - h * 0.05)), Vector3(h * 0.96, h * 0.12, h * 0.12), col)
					b.box_at(_solidm, o + Vector3(x * (e - h * 0.05), h * 0.5 + y * (e - h * 0.05), 0), Vector3(h * 0.12, h * 0.12, h * 0.96), col)
			# A chunky letter on the front and back.
			for z: float in [-1.0, 1.0]:
				for q in [[-0.16, 0.0, 0.1, 0.5], [0.16, 0.0, 0.1, 0.5], [0.0, 0.2, 0.3, 0.1], [0.0, -0.02, 0.3, 0.1]] if c % 2 == 0 else [[-0.14, 0.0, 0.1, 0.5], [0.02, 0.2, 0.3, 0.1], [0.02, 0.0, 0.3, 0.1], [0.02, -0.2, 0.3, 0.1], [0.17, 0.1, 0.09, 0.16], [0.17, -0.1, 0.09, 0.16]]:
					b.box_at(_solidm, o + Vector3(q[0] * h * z, h * 0.5 + q[1] * h, z * h * 0.46), Vector3(q[2] * h, q[3] * h, h * 0.03), alt)
		"bear":
			var fur := Color(["#b9784a", "#d9a066", "#8a5a3c", "#e3b98a", "#c98a94", "#9a86b8"][c % 6])
			ball.call(Vector3(0, 0.34, 0), Vector3(0.29, 0.31, 0.26), fur)
			ball.call(Vector3(0, 0.33, 0.12), Vector3(0.2, 0.23, 0.16), fur.lightened(0.35))
			ball.call(Vector3(0, 0.74, 0), Vector3(0.23, 0.21, 0.21), fur)
			ball.call(Vector3(0, 0.69, 0.17), Vector3(0.1, 0.08, 0.08), fur.lightened(0.4))
			ball.call(Vector3(0, 0.72, 0.25), Vector3(0.035, 0.028, 0.02), dark)
			for x: float in [-1.0, 1.0]:
				ball.call(Vector3(x * 0.18, 0.91, 0), Vector3(0.085, 0.085, 0.05), fur)
				ball.call(Vector3(x * 0.18, 0.91, 0.035), Vector3(0.05, 0.05, 0.03), fur.lightened(0.35))
				ball.call(Vector3(x * 0.085, 0.79, 0.19), Vector3(0.025, 0.032, 0.02), dark)
				ball.call(Vector3(x * 0.31, 0.42, 0.08), Vector3(0.09, 0.17, 0.09), fur)
				ball.call(Vector3(x * 0.17, 0.09, 0.16), Vector3(0.1, 0.1, 0.17), fur)
				ball.call(Vector3(x * 0.17, 0.09, 0.32), Vector3(0.065, 0.065, 0.025), fur.lightened(0.35))
				b.sphere(_solidm, o + Vector3(x * 0.09, 0.545, 0.2) * h, Vector3(0.085, 0.055, 0.04) * h, 6, 8, col)
			ball.call(Vector3(0, 0.545, 0.21), Vector3(0.035, 0.035, 0.035), col.darkened(0.2))
		"duck":
			var y := Color("#f9c22e") if c % 2 == 0 else col.lightened(0.15)
			ball.call(Vector3(0, 0.3, 0), Vector3(0.4, 0.29, 0.29), y)
			ball.call(Vector3(0.34, 0.46, 0), Vector3(0.12, 0.13, 0.1), y)
			ball.call(Vector3(-0.12, 0.73, 0), Vector3(0.23, 0.23, 0.22), y)
			ball.call(Vector3(-0.37, 0.68, 0), Vector3(0.13, 0.045, 0.11), Color("#f0763a"))
			for z: float in [-1.0, 1.0]:
				ball.call(Vector3(-0.24, 0.8, z * 0.16), Vector3(0.03, 0.04, 0.03), dark)
				ball.call(Vector3(0.05, 0.34, z * 0.25), Vector3(0.2, 0.14, 0.07), y.darkened(0.1))
		"drum":
			b.cylinder(_solidm, Transform3D(Basis(), o + Vector3(0, h * 0.1, 0)), h * 0.42, h * 0.42, h * 0.72, 20, col, false, true)
			for y: float in [0.06, 0.76]:
				b.cylinder(_solidm, Transform3D(Basis(), o + Vector3(0, h * y, 0)), h * 0.45, h * 0.45, h * 0.12, 20, Color("#f7c948"), true, true)
			b.cylinder(_solidm, Transform3D(Basis(), o + Vector3(0, h * 0.86, 0)), h * 0.41, h * 0.41, h * 0.03, 20, cream, true, true)
			for k in 12:
				var a := TAU * k / 12.0
				b.box(_solidm, Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.4 if k % 2 == 0 else -0.4), o + Vector3(sin(a), 0, cos(a)) * h * 0.425 + Vector3(0, h * 0.46, 0)), Vector3(h * 0.025, h * 0.6, h * 0.03), cream)
		"rocket":
			b.loft(_solidm, [MeshBuilder.ring(o + Vector3(0, h * 0.1, 0), h * 0.12, h * 0.12, 16), MeshBuilder.ring(o + Vector3(0, h * 0.3, 0), h * 0.19, h * 0.19, 16), MeshBuilder.ring(o + Vector3(0, h * 0.65, 0), h * 0.18, h * 0.18, 16)], cream)
			b.loft(_solidm, [MeshBuilder.ring(o + Vector3(0, h * 0.65, 0), h * 0.183, h * 0.183, 16), MeshBuilder.ring(o + Vector3(0, h * 0.85, 0), h * 0.11, h * 0.11, 16), MeshBuilder.ring(o + Vector3(0, h, 0), h * 0.01, h * 0.01, 16)], col)
			ball.call(Vector3(0, 0.5, 0.17), Vector3(0.075, 0.075, 0.03), alt)
			for k in 3:
				var fb := Basis(Vector3.UP, TAU * k / 3.0 + PI * 0.5)
				b.box(_solidm, Transform3D(fb * Basis(Vector3.BACK, 0.35), o + fb * Vector3(h * 0.24, h * 0.15, 0)), Vector3(h * 0.16, h * 0.3, h * 0.04), col)
		_:
			b.box_at(_solidm, o + Vector3(0, h * 0.48, 0), Vector3(h * 0.42, h * 0.4, h * 0.3), col)
			b.box_at(_solidm, o + Vector3(0, h * 0.5, h * 0.155), Vector3(h * 0.26, h * 0.2, h * 0.02), cream)
			for k in 3:
				ball.call(Vector3((k - 1) * 0.08, 0.5, 0.17), Vector3(0.025, 0.025, 0.015), Color(PLAY[(c + k + 1) % PLAY.size()]))
			b.box_at(_solidm, o + Vector3(0, h * 0.83, 0), Vector3(h * 0.32, h * 0.24, h * 0.28), Color("#dfe5ea"))
			b.box_at(_solidm, o + Vector3(0, h * 0.78, h * 0.145), Vector3(h * 0.18, h * 0.04, h * 0.02), dark)
			b.box_at(_metal, o + Vector3(0, h * 0.97, 0), Vector3(h * 0.02, h * 0.08, h * 0.02), Color("#59616e"))
			ball.call(Vector3(0, 1.0, 0), Vector3(0.03, 0.03, 0.03), Color("#e8483f"))
			for x: float in [-1.0, 1.0]:
				ball.call(Vector3(x * 0.075, 0.87, 0.14), Vector3(0.04, 0.04, 0.03), Color("#f7c948"))
				b.box_at(_solidm, o + Vector3(x * h * 0.26, h * 0.48, 0), Vector3(h * 0.1, h * 0.34, h * 0.14), Color("#dfe5ea"))
				b.box_at(_solidm, o + Vector3(x * h * 0.11, h * 0.15, 0), Vector3(h * 0.13, h * 0.3, h * 0.18), Color("#59616e"))
				b.box_at(_solidm, o + Vector3(x * h * 0.11, h * 0.04, h * 0.04), Vector3(h * 0.16, h * 0.08, h * 0.28), col)


# --- Dressing: shelves, shafts of light, lamps -----------------------------------------------------

func _dress() -> void:
	# Shelves of finished toys along the walls, between the machines.
	var busy := []
	for m in machines:
		busy.append([float(m.s), 2.4 if m.kind != "robot" else 11.0])
	for r in FactoryTerrain.ROOMS:
		if r[0] in ["pass", "chute", "duct", "laser"]:
			continue
		var b := MeshBuilder.new()
		var s: float = maxf(r[1], 0.0) + 5.0
		while s < float(r[2]) - 4.0:
			var free := true
			for q in busy:
				if absf(q[0] - s) < q[1] + 2.0:
					free = false
			if free:
				for sd: float in [-1.0, 1.0]:
					_toy_shelf(b, s, sd, float(r[4]))
			s += 4.4
		if not b.is_empty():
			add_child(b.build_instance("Shelves"))
	# Slanting light from the skylights.
	var sh := MeshBuilder.new()
	var mat := Mats.additive(Color(1.0, 0.9, 0.7, 0.05))
	var down := Vector3(-0.42, -0.86, 0.28).normalized()
	for r in FactoryTerrain.ROOMS:
		if r[0] in ["pass", "chute", "duct", "laser"]:
			continue
		var s: float = float(r[1]) + 14.0
		while s < float(r[2]) - 8.0:
			var top := _p(s, 0.0, r[5])
			var l := down * float(r[5]) / 0.86
			for q in 3:
				var x := (q - 1) * 1.5
				var a := top + Vector3(x - 0.5, 0, -4.0 + q)
				var c := top + Vector3(x + 0.5, 0, 3.0 + q)
				sh.quad(mat, a, a + l, c + l, c)
			s += 20.0
	_shafts = sh.build_instance("SunShafts", false)
	add_child(_shafts)


func _toy_shelf(b: MeshBuilder, s: float, sd: float, w: float) -> void:
	var c := _p(s, sd * (w - 0.45))
	var wood := Color("#d9a566")
	for y: float in [0.05, 1.15, 2.25]:
		b.box_at(Mats.get_mat("wood"), c + Vector3(0, y, 0), Vector3(0.9, 0.1, 3.8), wood)
	for z: float in [-1.9, 1.9]:
		b.box_at(Mats.get_mat("wood"), c + Vector3(0, 1.15, z), Vector3(0.9, 2.3, 0.1), wood.darkened(0.15))
	_static_part("crate", s, _box(c + Vector3(0, 1.55, 0), Vector3(0.9, 3.1, 3.9)))
	for y: float in [0.1, 1.2, 2.3]:
		for k in 4:
			var kind: String = KINDS[rng.randi() % KINDS.size()]
			var size := rng.randf_range(0.62, 0.86)
			var xf := Transform3D(Basis(Vector3.UP, -sd * PI * 0.5 + rng.randf_range(-0.3, 0.3)).scaled(Vector3.ONE * size), c + Vector3(0, y, (k - 1.5) * 0.9))
			var key := "%d_%s%d" % [int(s / 40.0), kind, rng.randi() % 3 * 2]
			if not _shelf.has(key):
				_shelf[key] = []
			_shelf[key].append(xf)


func _build_shelf_toys() -> void:
	for key: String in _shelf:
		var kind := key.get_slice("_", 1).left(-1)
		var c := int(key.right(1))
		var toy_mesh := _shared("shelf_%s%d" % [kind, c], func(b: MeshBuilder):
			_fine = 0
			_toy(b, kind, 1.0, c)
			_fine = 1)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = toy_mesh
		mm.instance_count = _shelf[key].size()
		for i in _shelf[key].size():
			mm.set_instance_transform(i, _shelf[key][i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "ShelfToys"
		mi.visibility_range_end = 70.0 if Settings.is_mobile else 130.0
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(mi)
	_shelf.clear()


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


## The menu's plane follows the flights' own ways through the machines: [level, from, to].
func showreel() -> Array:
	var out := []
	for r in [[26, 142.0, 244.0], [27, 684.0, 778.0], [26, 266.0, 366.0], [27, 430.0, 530.0], [27, 556.0, 662.0], [26, 30.0, 120.0]]:
		var ends := []
		for s: float in [r[1], r[2]]:
			var best := Vector3.ZERO
			for p in Game.levels[r[0]].route_points():
				if absf(p.z + s) < absf(best.z + s):
					best = p
			ends.append(best)
		out.append([r[0], ends[0], ends[1]])
	return out


## Sets the machines to where they are when a plane on flight `level` comes by `p` (menu showreel).
func show_at(level: LevelData, p: Vector3) -> void:
	_plane = null
	var at := (-p.z + level.platform_position.z) / 10.0
	var i := clampi(int(at), 0, level.pace.size() - 2)
	clock = lerpf(level.pace[i], level.pace[i + 1], clampf(at - i, 0.0, 1.0))


## Free flight: somewhere a little before `s` with two clear seconds ahead.
func clear_spot(s: float, back := false) -> float:
	var step := 1.0 if back else -1.0
	for k in range(18, 64, 2):
		var ok := true
		# The first two seconds of flight from there, with the machines moving on meanwhile.
		for a in 12:
			if clearance(FactoryTerrain.at(s + step * (k - a * 2), 2.4, 4.2), clock + a * 2 / 11.0) < 0.6:
				ok = false
		if ok:
			return s + step * k
	return s + step * 24.0
