extends Node
## Flies levels along the dotted line with a simple autopilot and reports the outcome.
## Args: --levels=0,1,2 (0-based indices).

var main: Node
var plane: PaperPlane
var level: LevelRuntime
var _log_t := 0.0
var _last_off := 0.0

@export var levels_to_run := [0, 1, 2]
@export var lookahead := 9.0


func _ready() -> void:
	if get_parent() != get_tree().root:
		return
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.5).timeout
	while not main.town.is_built or is_instance_valid(main._loading):
		await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--levels="):
			levels_to_run = []
			for s in a.substr(9).split(","):
				levels_to_run.append(int(s))
	for i in levels_to_run:
		Game.unlocked = Game.levels.size()
		await main.start_level(i)
		await get_tree().create_timer(0.3).timeout
		plane = main.plane
		level = main.level
		_last_off = 0.0
		plane.autopilot = _autopilot
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--launch="):
				plane.launch_speed = float(a.substr(9))
			if a == "--fast":
				Engine.physics_ticks_per_second = 180
				Engine.max_physics_steps_per_frame = 40
				Engine.time_scale = 3.0
		main.throw_plane()
		var shots := []
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--shots="):
				for x in a.substr(8).split(","):
					shots.append(float(x))
		var t := 0.0
		var best_streak := 0
		while Game.state in [Game.State.THROWING, Game.State.FLYING] and t < 120.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			best_streak = maxi(best_streak, main._streak)
			if not shots.is_empty() and plane.flight_time >= shots[0]:
				var at: float = shots.pop_front()
				get_viewport().get_texture().get_image().save_png("res://tools/shot_%d_%.2f.png" % [i + 1, at])
		await get_tree().create_timer(0.1).timeout
		var r: Dictionary = main._pending.duplicate()
		if r.get("kind", "") == "land":
			print("LEVEL %d LANDED: %s zone=%s ribbons=%d total=%d best_streak=%d rings=%d/%d time=%.1f" % [i + 1, r.score.headline, r.score.zone, r.score.ribbons, r.score.total, best_streak, level.rings_passed, level.gates.size(), plane.flight_time])
		else:
			print("LEVEL %d FAILED: %s kind=%s at %s time=%.1f rings=%d/%d" % [i + 1, r.get("message", "timeout"), r.get("crash_kind", ""), str(plane.state.pos), plane.flight_time, level.rings_passed, level.gates.size()])
		plane.autopilot = Callable()
	get_tree().quit()


func _track_offset(curve: Curve3D, p: Vector3) -> float:
	var best := _last_off
	var best_d := INF
	var o := maxf(0.0, _last_off - 4.0)
	var end := minf(_last_off + 40.0, level.route_length)
	while o <= end:
		var d := curve.sample_baked(o, true).distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = o
		o += 0.5
	_last_off = maxf(_last_off, best)
	return best


func _autopilot() -> Vector2:
	var p := plane.state.pos
	var curve := level.curve
	var off := _track_offset(curve, p)
	var near_end := off > level.route_length - 14.0
	var target := curve.sample_baked(minf(off + lookahead, level.route_length), true)
	var alt_target := curve.sample_baked(minf(off + 2.0 + plane.state.v * 0.6, level.route_length), true).y - 0.3
	if level.data.platform_kind in ["attic", "treehouse"]:
		alt_target = curve.sample_baked(minf(off + 2.5, level.route_length), true).y
	var hd := level.horizontal_distance_to_pad(p)
	_log_t += 1.0 / 60.0
	if _log_t > 1.5:
		_log_t = 0.0
		print("  t=%.1f pos=(%.1f, %.1f, %.1f) v=%.1f rings=%d/%d gusts=%.1f off=%.0f/%.0f" % [plane.flight_time, p.x, p.y, p.z, plane.state.v, level.rings_passed, level.gates.size(), plane.gusts, off, level.route_length])
	var gain := 0.9
	var pp := level.data.pad_position
	var slope_range: float = 45.0 if pp.y > 5.0 else 16.0
	var landing := off > level.route_length * 0.75
	if hd < slope_range and landing:
		alt_target = minf(alt_target, level.pad_top() + (0.05 + hd * 0.1 if slope_range > 20.0 else -0.3 + hd * 0.22))
		gain = 1.6
	if near_end:
		target = level.data.pad_position
	if hd < 7.0 and landing:
		alt_target = level.pad_top() + 0.05
		gain = 3.0
	var desired := atan2(-(target.x - p.x), -(target.z - p.z))
	var err := wrapf(desired - plane.state.yaw, -PI, PI)
	var ix := clampf(-err * 2.8, -1.0, 1.0)
	var e := alt_target - p.y
	if level.data.platform_kind in ["attic", "treehouse"] and hd >= slope_range:
		gain = 2.2
	var min_vy := -7.0 if level.data.platform_kind in ["attic", "treehouse"] else -4.0
	var want_vy := clampf(e * gain, min_vy, 3.0)
	var iy := clampf(e * 0.18 + (want_vy - plane.state.vy) * 0.25, -1.0, 1.0)
	if level.data.platform_kind in ["attic", "treehouse"] and e < -0.6 and hd >= slope_range:
		iy = -1.0
	if plane.state.v < 6.0:
		iy = minf(iy, -0.25)
	var gust_threshold := 0.5 if hd < slope_range else 1.2
	if e > gust_threshold and plane.gusts >= 1.0 and plane.state.flap_v < 0.5:
		plane.use_gust()
	return Vector2(ix, iy)
