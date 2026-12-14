extends "res://tools/autopilot_test.gd"
## Path-following pilot: curvature feed-forward plus damped cross-track and height control, only
## through the stick inputs a player has. Args as autopilot_test, plus --noise=0.1 (sloppy hands).
var noise := 0.0
var _nt := 0.0
var max_lat := 0.0
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--noise="):
			noise = float(a.substr(8))
	super()
func _autopilot() -> Vector2:
	var s := plane.state
	var c := level.curve
	var off := _track_offset(c, s.pos)
	var L := level.route_length
	_nt += 1.0 / 60.0
	_log_t += 1.0 / 60.0
	var q := c.sample_baked(off, true)
	var lead := s.v * 0.42
	var d0 := c.sample_baked(minf(off + lead + 0.8, L), true) - c.sample_baked(minf(off + lead - 0.8, L - 1.6), true)
	var d1 := c.sample_baked(minf(off + lead + 2.2, L), true) - c.sample_baked(minf(off + lead + 0.6, L - 1.6), true)
	var h0 := atan2(-d0.x, -d0.z)
	var h1 := atan2(-d1.x, -d1.z)
	var kappa := wrapf(h1 - h0, -PI, PI) / 1.4 if off + lead < L - 3.0 else 0.0
	var dn := c.sample_baked(minf(off + 0.8, L), true) - c.sample_baked(maxf(off - 0.8, 0.0), true)
	var hn := atan2(-dn.x, -dn.z)
	var left := Vector3(-cos(hn), 0, sin(hn))  # unit vector to the left of the path
	var lat := (s.pos - q).dot(left)
	if off < L - 8.0:
		max_lat = maxf(max_lat, absf(lat))
	var yaw_rate := s.v * kappa + 2.6 * wrapf(hn - s.yaw, -PI, PI) - lat * 1.9 / s.v
	if off > L - 3.0:
		var pp := level.data.pad_position
		yaw_rate = 2.5 * wrapf(atan2(-(pp.x - s.pos.x), -(pp.z - s.pos.z)) - s.yaw, -PI, PI)
	var ix := -yaw_rate / (plane.turn_rate * plane.roll_gain * clampf(s.v / 9.0, 0.6, 1.5))
	var la := minf(off + s.v * 0.45, L)
	var ya := c.sample_baked(la, true).y
	var hd := level.horizontal_distance_to_pad(s.pos)
	if hd < 3.5 and off > L * 0.8:
		ya = level.pad_top() + 0.1
	var want_vy := clampf((ya - s.pos.y) / 0.45, -15.0, 3.5)
	var iy := clampf(((want_vy - s.vy) / s.v * 1.6 + s.pitch + 0.07) / 0.55, -1.0, 1.0)
	if s.v < 6.2:
		iy = minf(iy, -0.2)
	if ya - s.pos.y > 1.0 and plane.gusts >= 1.0 and s.flap_v < 0.5:
		plane.use_gust()
	if _log_t > 1.0:
		_log_t = 0.0
		print("  t=%.1f pos=(%.1f, %.1f, %.1f) v=%.1f dy=%.2f lat=%.2f rings=%d/%d gusts=%.1f max_lat=%.2f" % [plane.flight_time, s.pos.x, s.pos.y, s.pos.z, s.v, s.pos.y - q.y, lat, level.rings_passed, level.gates.size(), plane.gusts, max_lat])
	if noise > 0.0:
		ix += noise * (sin(_nt * 2.3) + sin(_nt * 5.1 + 1.0))
		iy += noise * (sin(_nt * 1.9 + 2.0) + sin(_nt * 4.3))
	return Vector2(clampf(ix, -1, 1), clampf(iy, -1, 1))
