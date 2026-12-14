extends Node
## Films trailer shots inside the real game. Args: --list=<shots.json> --out=<dir> --sub=N [--only=a,b]
## The engine runs at a fixed 60*N fps; ffmpeg blends the N sub-frames for real motion blur.
const OUT_FPS := 60
var main: Node
var plane: PaperPlane
var cam: ChaseCamera
var fp: Node
var sub := 1
var out := ""
var clock := -1.0        # flight time; negative during the throw
var events := {}         # shot name -> [[kind, seconds into the shot], ...]
var cur: Dictionary = {}
var rec_t := 0.0
var _f := Vector3.FORWARD
var _look := Vector3.ZERO
var _p := Vector3.ZERO
var _anchor := Vector3.ZERO
var _ar := Vector3.RIGHT
var _af := Vector3.FORWARD
var _snap := true
var _noise := FastNoiseLite.new()
var _nt := 0.0
var _pipe: StreamPeerTCP
var _port := 9410
var _pid := 0
var _stick: Array = []
var _base_ap: Callable
var _attr := CameraAttributesPractical.new()
var _sz := Vector2i.ZERO
var _fill := OmniLight3D.new()

func _arg(n: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + n + "="):
			return a.substr(n.length() + 3)
	return d

func _v(a: Variant, d := Vector3.ZERO) -> Vector3:
	return Vector3(a[0], a[1], a[2]) if a is Array else d

func _ready() -> void:
	process_priority = 1000
	var r := _arg("size", "").split("x", false)
	if r.size() == 2:
		get_window().borderless = true
		get_window().size = Vector2i(int(r[0]), int(r[1]))
		get_window().position = Vector2i(0, 1072)
	_noise.frequency = 0.9
	sub = int(_arg("sub", "1"))
	out = _arg("out", "F:/ppp_trailer/prev")
	DirAccess.make_dir_recursive_absolute(out)
	var only := _arg("only", "").split(",", false)
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string(_arg("list", "F:/ppp_trailer/shots.json")))
	var by := {}
	for s in all:
		if only.is_empty() or only.has(s.name):
			var k := "%d/%s" % [int(s.level), s.get("run", "")]
			if not by.has(k): by[k] = []
			by[k].append(s)
	_fill.omni_range = 2.6
	_fill.light_color = Color(1.0, 0.86, 0.7)
	_fill.shadow_enabled = false
	_fill.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_fill)
	_fill.visible = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.5).timeout
	while not main.town.is_built or is_instance_valid(main._loading):
		await get_tree().process_frame
	plane = main.plane
	cam = main.cam
	Settings.show_ghost = false
	Settings.show_fps = false
	Settings.show_tips = false
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_4X
	var hud = main.hud
	hud._fx.get_parent().remove_child(hud._fx)
	hud.add_child(hud._fx)
	fp = load("res://tools/film_pilot.gd").new()
	fp.setup(main)
	plane.half_roll_done.connect(func(): _ev("roll"))
	plane.gust_used.connect(func(): _ev("gust"))
	plane.crashed.connect(func(_m, _k): _ev("crash"))
	plane.landed.connect(func(_i): _ev("land"))
	main.level.ring_passed.connect(func(_x): _ev("ring"))
	main.level.star_collected.connect(func(_x): _ev("star"))
	var keys := by.keys()
	keys.sort_custom(func(a, b): return Game.levels[int(a.get_slice("/", 0))].map < Game.levels[int(b.get_slice("/", 0))].map)
	for k in keys:
		var list: Array = by[k]
		list.sort_custom(func(a, b): return a.t < b.t)
		await _flight(int(k.get_slice("/", 0)), list)
	var f := FileAccess.open(out + "/events_%d.json" % (Time.get_unix_time_from_system() as int), FileAccess.WRITE)
	f.store_string(JSON.stringify(events))
	f.close()
	get_tree().quit()

func _ev(kind: String) -> void:
	if not cur.is_empty():
		events[cur.name].append([kind, rec_t])

func _style(s: Dictionary) -> void:
	var c: Array = s.get("style", ["notebook", "white", "dart", "none"])
	Game.cosmetics = {"paper": c[0], "trail": c[1], "shape": c[2], "sticker": c[3]}
	main._apply_cosmetics()

func _ap() -> Vector2:
	var v: Vector2 = _base_ap.call()
	for s in _stick:
		if clock >= s[0] and clock < s[1]:
			v = Vector2(s[2] if s[2] != null else v.x, s[3] if s[3] != null else v.y)
	return v

func _flight(index: int, list: Array) -> void:
	Engine.time_scale = 1.0
	Game.unlocked = Game.levels.size()
	await main.start_level(index)
	await get_tree().create_timer(0.5).timeout
	fp.begin(index, index in [18, 21] or list[0].get("precise", false))
	_base_ap = plane.autopilot
	plane.autopilot = _ap
	_stick = list[0].get("stick", [])
	_style(list[0])
	clock = -0.53
	var k := 0
	var vp := get_viewport()
	var done_roll := {}
	var extra := 0.0
	vp.disable_3d = list[0].t > 1.0
	for c in main.level._arrow.get_children(): c.visible = false
	if main.level._dots: main.level._dots.visible = false
	main.intro.close()
	main.throw_plane()
	while k < list.size():
		var s: Dictionary = list[k]
		await get_tree().process_frame
		var dt := get_process_delta_time()
		if Game.state == Game.State.FLYING:
			clock = plane.flight_time
		elif Game.state == Game.State.THROWING:
			clock = minf(clock + dt, -0.001)
		else:
			extra += dt
			clock = plane.flight_time + extra
			main._end_timer = 5.0
			if extra > 8.0:
				print("SHOT MISSED ", s.name)
				k += 1
				continue
		main.hud._root.visible = false
		if vp.disable_3d and clock > s.t - 0.8:
			vp.disable_3d = false
			_style(s)
		for r in s.get("rolls", []):
			if clock >= r[0] and clock < r[1] and not done_roll.has(r):
				done_roll[r] = 1
				Input.action_press("roll_left" if r[2] < 0 else "roll_right")
				plane.half_roll(r[2])
			elif clock >= r[1] and done_roll.get(r, 0) == 1:
				done_roll[r] = 2
				Input.action_release("roll_left" if r[2] < 0 else "roll_right")
		for g in s.get("gusts", []):
			if clock >= g and not done_roll.has("g%s" % g):
				done_roll["g%s" % g] = 1
				plane.gusts = maxf(plane.gusts, 1.0)
				plane.use_gust()
		if clock >= s.t:
			if cur.is_empty():
				_begin(s)
			_drive(dt)
			await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			if _pipe.put_data(img.get_data()) != OK: print("WRITE FAILED ", s.name)
			rec_t += 1.0 / (OUT_FPS * sub)
			_set_ts(s)
			if rec_t >= float(s.dur) - 0.0001:
				_end()
				k += 1
				if k < list.size():
					_style(list[k])
					vp.disable_3d = list[k].t - clock > 1.2
	vp.disable_3d = false
	plane.autopilot = Callable()
	for a in ["roll_left", "roll_right"]: Input.action_release(a)
	plane.reset()

func _set_ts(s: Dictionary) -> void:
	var ks: Array = s.get("ts", [[0.0, 1.0]])
	var v: float = ks[-1][1]
	if rec_t <= ks[0][0]: v = ks[0][1]
	else:
		for i in ks.size() - 1:
			if rec_t >= ks[i][0] and rec_t < ks[i + 1][0]:
				v = lerpf(ks[i][1], ks[i + 1][1], smoothstep(ks[i][0], ks[i + 1][0], rec_t))
	Engine.time_scale = v

func _begin(s: Dictionary) -> void:
	cur = s
	rec_t = 0.0
	events[s.name] = []
	_snap = true
	_set_ts(s)
	cam.set_process(s.cam == "game")
	_sz = get_viewport().get_texture().get_image().get_size()
	var dof: Variant = s.get("dof")
	if dof:
		cam.attributes = _attr
		_attr.dof_blur_far_enabled = true
		_attr.dof_blur_far_distance = dof[0]
		_attr.dof_blur_far_transition = dof[1]
		_attr.dof_blur_amount = dof[2]
	else:
		cam.attributes = null
	main.hud._fx.visible = s.get("fx", s.cam == "game" or s.cam == "rel" and _v(s.a).z < -0.5)
	print("SIZE ", _sz)
	var vf := "null"
	if sub > 1:
		var n := maxi(2, int(round(sub * 0.75)))
		vf = "tmix=frames=%d,framestep=%d" % [n, sub]
	var args := ["-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", "%dx%d" % [_sz.x, _sz.y],
		"-r", str(OUT_FPS * sub), "-i", "tcp://127.0.0.1:%d?listen" % _port, "-vf", vf, "-r", str(OUT_FPS), "-c:v", "libx264", "-preset", "veryfast",
		"-crf", "10" if sub > 1 else "20", "-pix_fmt", "yuv420p", out + "/" + s.name + ".mp4"]
	_pid = OS.create_process("ffmpeg", args)
	for tries in 100:
		OS.delay_msec(60)
		_pipe = StreamPeerTCP.new()
		_pipe.connect_to_host("127.0.0.1", _port)
		while _pipe.get_status() == StreamPeerTCP.STATUS_CONNECTING:
			_pipe.poll()
			OS.delay_msec(2)
		if _pipe.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			break
	_pipe.set_no_delay(true)
	_port += 1

func _end() -> void:
	print("SHOT %s done, clock=%.2f state=%d" % [cur.name, clock, Game.state])
	_pipe.disconnect_from_host()
	while OS.is_process_running(_pid):
		OS.delay_msec(5)
	cam.set_process(true)
	cam.attributes = null
	cur = {}
	Engine.time_scale = 1.0

## Places the camera for this frame.
func _drive(dt: float) -> void:
	var s := cur
	_nt += dt / maxf(Engine.time_scale, 0.2)
	if s.cam == "game":
		return
	var u := clampf(rec_t / float(s.dur), 0.0, 1.0)
	match s.get("ease", "inout"):
		"inout": u = smoothstep(0.0, 1.0, u)
		"out": u = 1.0 - pow(1.0 - u, 2.5)
		"in": u = pow(u, 2.2)
	_p = plane.get_global_transform_interpolated().origin
	if Game.state == Game.State.THROWING:
		_p = main.kid.hand_position()
	var vel := plane.velocity()
	var f := vel.normalized() if vel.length() > 0.5 else -plane.global_basis.z
	if s.cam == "kid":
		f = -main.kid.global_basis.z
	if Game.state in [Game.State.LANDED, Game.State.CRASHED] and not _snap:
		f = _f
	f = Vector3(f.x, f.y * float(s.get("tilt", 0.5)), f.z).normalized()
	_f = f if _snap else _f.lerp(f, 1.0 - exp(-float(s.get("lag", 9.0)) * dt)).normalized()
	var r := _f.cross(Vector3.UP).normalized()
	var a := _v(s.get("a"))
	var b := _v(s.get("b"), a)
	var la := _v(s.get("la"))
	var lb := _v(s.get("lb"), la)
	var o := a.lerp(b, u)
	var l := la.lerp(lb, u)
	var pos: Vector3
	var look: Vector3
	match s.cam:
		"rel":
			pos = _p + r * o.x + Vector3.UP * o.y + _f * o.z
			look = _p + r * l.x + Vector3.UP * l.y + _f * l.z
		"orbit":  # a/b = [angle deg (0 = behind, 180 = in front), height, distance]
			var an := deg_to_rad(o.x)
			pos = _p - _f * cos(an) * o.z + r * sin(an) * o.z + Vector3.UP * o.y
			look = _p + r * l.x + Vector3.UP * l.y + _f * l.z
		"fix", "kid":
			if _snap:
				if s.cam == "kid":
					_anchor = main.kid.global_position
					_af = -main.kid.global_basis.z
				else:
					var c: Curve3D = main.level.curve
					var off := c.get_closest_offset(_p) + float(s.ahead)
					_anchor = c.sample_baked(off, true)
					_af = (c.sample_baked(off + 0.6, true) - c.sample_baked(off - 0.6, true))
					_af.y = 0.0
					_af = _af.normalized()
				_ar = _af.cross(Vector3.UP).normalized()
			pos = _anchor + _ar * o.x + Vector3.UP * o.y + _af * o.z
			look = _p + r * l.x + Vector3.UP * l.y + _f * l.z
	if s.get("walls", s.cam == "rel" or s.cam == "orbit"):
		pos = cam._avoid_walls(_p + Vector3(0, 0.08, 0), pos)
	var g := Terrain.surface_height(pos.x, pos.z)
	if s.get("ground", true):
		pos.y = maxf(pos.y, g + 0.18)
	_look = look if _snap else _look.lerp(look, 1.0 - exp(-float(s.get("follow", 40.0)) * dt))
	var sh := float(s.get("shake", 0.012))
	var n := Vector3(_noise.get_noise_2d(_nt * 2.2, 0.0), _noise.get_noise_2d(_nt * 2.2, 50.0), _noise.get_noise_2d(_nt * 2.2, 90.0))
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.global_position = pos + n * sh * 2.0
	if pos.distance_to(_look) > 0.02:
		cam.look_at(_look + n * sh * 6.0, Vector3.UP)
	var roll: Array = s.get("roll", [0.0, 0.0])
	cam.rotate_object_local(Vector3.BACK, deg_to_rad(lerpf(roll[0], roll[1], u)) - plane.state.roll * float(s.get("bank", 0.25)))
	var fv: Array = s.get("fov", [64.0, 64.0])
	cam.fov = lerpf(fv[0], fv[1], u)
	cam.reset_physics_interpolation()
	_fill.visible = s.has("fill")
	if _fill.visible:
		_fill.light_energy = float(s.fill)
		_fill.global_position = _p.lerp(cam.global_position, 0.6) + Vector3(0, 0.5, 0)
	for st in main.level.stars:
		if st.global_position.distance_to(cam.global_position) < 1.5:
			st._model.visible = false
			st._glow.visible = false
	_snap = false
