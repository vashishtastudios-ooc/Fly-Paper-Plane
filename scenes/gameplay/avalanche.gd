extends Node3D
## The avalanche: when the plane is well down the slalom slope the snow above it lets go. A wall of
## powder chases it over the ledge and through the woods; the timber tunnel is safety. It keeps its
## own pace, so diving opens the gap and dawdling closes it.

const START := 235.0
const SAFE := 704.0
const FIRST_GAP := 46.0
const CATCH := 2.0
const BONUS := 500

var level: LevelRuntime
var _state := "waiting"   # waiting, chasing, over
var _front := 0.0         # metres down the run
var _plane_s := 0.0
var _wave: GPUParticles3D
var _core: GPUParticles3D
var _tongues: Array[GPUParticles3D] = []
var _spill: GPUParticles3D
var _balls: Array[MeshInstance3D] = []
## The wall itself: a heap of big tumbling lumps, darker underneath so it stands out on white snow.
var _wall: MultiMesh
var _wall_node: MultiMeshInstance3D
const LUMPS := 84
var _rumble: AudioStreamPlayer
var _time := 0.0
## A little rear-view picture taped to the screen while the avalanche is coming (not on phones).
var _mirror: CanvasLayer
var _mirror_view: SubViewport
var _mirror_cam: Camera3D
var _mirror_card: Control


func _ready() -> void:
	_wave = _powder("Wave", 150, 2.4, 6.0, 12.0)
	_core = _powder("Core", 90, 1.5, 4.0, 7.0)
	for i in 2:
		_tongues.append(_powder("Tongue%d" % i, 90, 1.5, 3.0, 7.5))
		var tp := _tongues[i].process_material as ParticleProcessMaterial
		tp.initial_velocity_min = 14.0
		tp.initial_velocity_max = 24.0
		tp.spread = 24.0
	_spill = _powder("Spill", 130, 1.8, 1.6, 4.0)
	var pm := _spill.process_material as ParticleProcessMaterial
	pm.emission_box_extents = Vector3(1.2, 0.5, (SnowTerrain.TUNNEL.y - SnowTerrain.TUNNEL.x) * 0.5)
	pm.direction = Vector3(0.7, -0.3, -0.4)
	pm.gravity = Vector3(0, -9.0, 0)
	var mid := (SnowTerrain.TUNNEL.x + SnowTerrain.TUNNEL.y) * 0.5
	var a := SnowTerrain.at(SnowTerrain.TUNNEL.x)
	var b := SnowTerrain.at(SnowTerrain.TUNNEL.y)
	_spill.transform = Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP), SnowTerrain.at(mid, 6.6, 7.4))
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 1.9
	ball.radial_segments = 9
	ball.rings = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#dbe5f4")
	mat.roughness = 1.0
	ball.material = mat
	for i in 14:
		var m := MeshInstance3D.new()
		m.mesh = ball
		m.scale = Vector3.ONE * (0.5 + 0.13 * (i * 5 % 8))
		m.visible = false
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(m)
		_balls.append(m)
	_build_wall()
	if not Settings.is_mobile:
		_build_mirror()
	_rumble = AudioStreamPlayer.new()
	_rumble.bus = "SFX"
	_rumble.stream = _rumble_loop()
	_rumble.volume_db = -60.0
	add_child(_rumble)


func _build_wall() -> void:
	var lump := SphereMesh.new()
	lump.radius = 1.0
	lump.height = 2.0
	lump.radial_segments = 12
	lump.rings = 7
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/avalanche.gdshader")
	lump.material = mat
	_wall = MultiMesh.new()
	_wall.transform_format = MultiMesh.TRANSFORM_3D
	_wall.mesh = lump
	_wall.instance_count = LUMPS
	_wall_node = MultiMeshInstance3D.new()
	_wall_node.multimesh = _wall
	_wall_node.visible = false
	_wall_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall_node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_wall_node)


## Three rows of lumps, each climbing over the front, falling and starting again at the back.
func _roll_wall() -> void:
	var w := SnowTerrain.half_width(_front) + 9.0
	for i in LUMPS:
		var across := fposmod(i * 0.618034, 1.0) * 2.0 - 1.0
		var turn := fposmod(_time * (0.55 + 0.05 * (i % 5)) + i * 0.377, 1.0)
		var tall := (1.0 - 0.45 * across * across) * (10.5 + 3.0 * sin(i * 2.4 + _time * 0.8))
		var s := _front - 9.0 + 12.0 * turn
		var u := across * w
		var at := SnowTerrain.at(s, u)
		at.y = SnowTerrain.ground_height(at.x, at.z) + sin(turn * PI) * tall
		var size := (3.0 + 0.6 * (i * 7 % 5)) * (0.45 + 0.55 * sin(turn * PI))
		var b := Basis.from_euler(Vector3(-_time * 3.0 - i, i * 1.3, 0.0)).scaled(Vector3(size * 1.15, size, size))
		_wall.set_instance_transform(i, Transform3D(b, at))
	_wall.custom_aabb = AABB(SnowTerrain.at(_front) - Vector3(60, 30, 40), Vector3(120, 80, 80))


func _build_mirror() -> void:
	_mirror = CanvasLayer.new()
	_mirror.layer = 6
	_mirror.visible = false
	add_child(_mirror)
	_mirror_card = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIKit.PAPER
	sb.set_corner_radius_all(4)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 5
	_mirror_card.add_theme_stylebox_override("panel", sb)
	_mirror_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mirror_card.size = Vector2(286, 136)
	_mirror.add_child(_mirror_card)
	var box := SubViewportContainer.new()
	box.position = Vector2(8, 8)
	box.size = Vector2(270, 120)
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Mirrored left to right, like a real one.
	box.pivot_offset = box.size * 0.5
	box.scale = Vector2(-1, 1)
	_mirror_card.add_child(box)
	_mirror_view = SubViewport.new()
	_mirror_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror_view.positional_shadow_atlas_size = 0
	box.add_child(_mirror_view)
	_mirror_cam = Camera3D.new()
	_mirror_cam.fov = 44.0
	_mirror_cam.far = 400.0
	_mirror_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mirror_view.add_child(_mirror_cam)


func _update_mirror() -> void:
	if _mirror == null:
		return
	var on := _state == "chasing" and Game.state == Game.State.FLYING and Settings.viewport_size().x >= 1200.0
	_mirror.visible = on
	_mirror_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not on:
		return
	# Every other frame is plenty for a picture this small, and it halves the cost.
	if Engine.get_process_frames() % 2 == 0:
		_mirror_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var main := get_viewport().get_camera_3d() as ChaseCamera
	if main == null or main.plane == null:
		return
	# Top left, between the height card and the ring card.
	_mirror_card.position = Vector2(122.0, 16.0)
	_mirror_card.rotation = 0.012 * sin(_time * 17.0)
	# Looks back up the run from just above the plane.
	var p := main.plane.get_global_transform_interpolated().origin
	var back := SnowTerrain.at(_plane_s - 24.0, 0.0, 4.5)
	_mirror_cam.global_position = p + Vector3(0, 1.3, 0) + (p - back).normalized() * 1.2
	_mirror_cam.look_at(back, Vector3.UP)


## Billowing snow, `size0`..`size1` metres across.
func _powder(node_name: String, amount: int, life: float, size0: float, size1: float) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = node_name
	gp.amount = amount / 2 if Settings.is_mobile else amount
	gp.lifetime = life
	gp.emitting = false
	gp.local_coords = false
	gp.randomness = 0.4
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	gp.visibility_aabb = AABB(Vector3(-80, -50, -90), Vector3(160, 110, 180))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 1.6, 5)
	pm.direction = Vector3(0, 0.45, -1.0)
	pm.spread = 32.0
	pm.initial_velocity_min = 7.0
	pm.initial_velocity_max = 15.0
	pm.gravity = Vector3(0, -2.0, 0)
	pm.damping_min = 1.0
	pm.damping_max = 3.0
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.angular_velocity_min = -40.0
	pm.angular_velocity_max = 40.0
	pm.scale_min = size0
	pm.scale_max = size1
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.3))
	grow.add_point(Vector2(0.4, 0.8))
	grow.add_point(Vector2(1.0, 1.0))
	var gct := CurveTexture.new()
	gct.curve = grow
	pm.scale_curve = gct
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.1, Color(1, 1, 1, 0.9))
	fade.add_point(0.55, Color(0.95, 0.97, 1.0, 0.65))
	fade.set_color(fade.get_point_count() - 1, Color(0.9, 0.94, 1.0, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = fade
	pm.color_ramp = gt
	gp.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := Mats.soft_alpha(Color("#eaf0fa"), TexGen.get_tex("cloud_1"), true, false)
	# Without this the puffs ignore their size and come out as specks.
	m.billboard_keep_scale = true
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.5
	m.distance_fade_max_distance = 6.0
	q.material = m
	gp.draw_pass_1 = q
	add_child(gp)
	return gp


func _rumble_loop() -> AudioStreamWAV:
	var rate := 11025
	var n := rate * 2
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	var mid := 0.0
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var w := r.randf_range(-1.0, 1.0)
		low += (w - low) * 0.025
		mid += (w - mid) * 0.12
		out[i] = low * 5.0 * (0.8 + 0.2 * sin(TAU * 3.0 * i / rate)) + mid * 0.5
	for i in n:
		# Blend the last stretch into the first, so the loop has no click.
		var k := clampf((i - (n - 2000)) / 2000.0, 0.0, 1.0)
		data.encode_s16(i * 2, int(clampf(lerpf(out[i], out[maxi(0, i - (n - 2000))] if k > 0.0 else 0.0, k), -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 2000
	s.loop_end = n
	return s


# --- Called by LevelRuntime ---------------------------------------------------------------------

func reset() -> void:
	_state = "waiting"
	_emit(false)
	if _wall_node:
		_wall_node.visible = false
	if _spill:
		_spill.emitting = false
	for b in _balls:
		b.visible = false


func flight_tick(pos: Vector3) -> void:
	_plane_s = -pos.z
	var dt := get_physics_process_delta_time()
	match _state:
		"waiting":
			if _plane_s > START and _plane_s < SAFE - 100.0:
				_state = "chasing"
				_wall_node.visible = true
				_front = _plane_s - FIRST_GAP
				_emit(true)
				for b in _balls:
					b.visible = true
				if not _rumble.playing:
					_rumble.play()
				level.announced.emit("AVALANCHE!  Dive! Dive!", Color("#ffd2c4"))
		"chasing":
			_front += clampf(17.0 + (gap() - 26.0) * 0.4, 13.0, 30.0) * dt
			if _plane_s > SAFE:
				_state = "over"
				_emit(false)
				_spill.emitting = true
				level.bonus_points += BONUS
				level.bonus_ring_passed.emit(pos, BONUS, "Outran the avalanche! +%d" % BONUS)


func gap() -> float:
	return _plane_s - _front


func hit(_pos: Vector3) -> String:
	return "Swallowed by the avalanche!" if _state == "chasing" and gap() < CATCH else ""


func danger_text() -> String:
	return "Avalanche %d m behind!" % maxi(1, roundi(gap())) if _state == "chasing" else ""


# --- Show ------------------------------------------------------------------------------------------

func _emit(on: bool) -> void:
	for p in [_wave, _core] + _tongues:
		if p:
			p.emitting = on


func _process(delta: float) -> void:
	_time += delta
	_update_mirror()
	var near := clampf(1.0 - (gap() - 6.0) / 45.0, 0.0, 1.0) if _state == "chasing" else 0.0
	if _state == "over":
		near = clampf(1.0 - (_plane_s - SAFE) / 90.0, 0.0, 1.0)
		if _plane_s > SnowTerrain.TUNNEL.y + 40.0:
			_spill.emitting = false
	if _rumble:
		_rumble.volume_db = lerpf(_rumble.volume_db, lerpf(-22.0, 3.0, near) if near > 0.0 else -60.0, 1.0 - exp(-4.0 * delta))
		if _rumble.volume_db < -55.0 and _state != "chasing":
			_rumble.stop()
	if near > 0.0 and Game.state == Game.State.FLYING:
		var cam := get_viewport().get_camera_3d() as ChaseCamera
		if cam:
			cam.shake(0.03 + 0.09 * near)
	if _state != "chasing":
		# It piles up against the mouth of the tunnel and settles.
		if _wall_node.visible and _state == "over" and _front < SAFE - 8.0:
			_front = move_toward(_front, SAFE - 8.0, 17.0 * delta)
			_roll_wall()
		for b in _balls:
			if b.visible:
				b.scale = b.scale.move_toward(Vector3.ONE * 0.01, delta)
				b.visible = b.scale.x > 0.05
		return
	_roll_wall()
	var w := SnowTerrain.half_width(_front)
	for p: GPUParticles3D in [_wave, _core]:
		p.global_transform = Transform3D(Basis(Vector3.UP, SnowTerrain.yaw(_front)), SnowTerrain.at(_front - 3.0, 0.0, 6.0))
		(p.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(w + 6.0, 2.0, 5.0)
	# Two arms of the slide run down the gullies either side, level with the plane and just ahead.
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var s := _plane_s + 4.0 + 16.0 * near + 5.0 * sin(_time * 1.3 + i * 2.0)
		var u := side * (SnowTerrain.half_width(s) + 4.0)
		var at := SnowTerrain.at(s, u)
		at.y = SnowTerrain.ground_height(at.x, at.z) + 1.0
		_tongues[i].global_transform = Transform3D(Basis(Vector3.UP, SnowTerrain.yaw(s)), at)
		(_tongues[i].process_material as ParticleProcessMaterial).emission_box_extents = Vector3(4.0, 1.0, 13.0)
	for i in _balls.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		var lead := fposmod(_time * (3.0 + i % 4) + i * 7.3, 52.0) - 8.0
		var s := _plane_s + lead
		var x := SnowTerrain.centre(s) + side * (SnowTerrain.half_width(s) + 1.0 + (i * 3 % 7))
		var size := 0.6 + 0.2 * (i * 5 % 8)
		_balls[i].scale = Vector3.ONE * size
		_balls[i].position = Vector3(x, SnowTerrain.ground_height(x, -s) + size * 0.7 + absf(sin(_time * 6.0 + i)) * 1.1, -s)
		_balls[i].rotation = Vector3(-_time * 9.0 - i, i * 0.7, 0)
