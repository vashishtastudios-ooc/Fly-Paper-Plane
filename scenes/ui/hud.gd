extends CanvasLayer
## In-flight HUD, drawn like notes stuck on the screen: a taped paper tag with height and speed,
## small tags for gusts, stars and the clock, the target tag with its heading arrow, a paper
## climb / sink gauge, banners and floating score texts, the screen-edge target arrow, and the
## flight "juice": ring pops, the ring streak, speed lines and bullseye confetti. Things you
## collect fly up into their counters: rings into the target tag, stars into the star tag and
## their points into the score tag, which counts up as they land.

const INK := Color("#2b3a5c")
const PENCIL := Color("#6b665c")

var _root: Control
var _fps: Label
var _tl: PaperTag
var _height: Label
var _speed: Label
var _tr: HBoxContainer
var _gusts: GustDoodles
var _stars: Label
var _timer: Label
var _target_pill: PaperTag
## "Avalanche 20 m behind!" under the target tag.
var _danger: Label
var _target_label: Label
var _heading: UIWidgets.HeadingArrow
var _ring_icon: RingIcon
var _vario: PaperVario
var _banner: Label
var _banner_tween: Tween
var _banner_queue: Array = []
## Flying tips: a small note low on the screen, out of the way of where the plane is heading.
var _tip_tag: PaperTag
var _tip_label: Label
var _tip_tween: Tween
var _tip_queue: Array = []
var _floaters: Array = []
var _float_root: Control
var _edge: UIWidgets.EdgeArrow
var _fx: FxLayer
var _fly: FlyLayer
var _score_tag: PaperTag
var _score_label: Label
var _streak_badge: Label
## The score so far this flight (points that have landed in the tag) and the number showing,
## which counts up to it.
var _score := 0
var _score_shown := 0.0
## Stars on their way up to the star tag (the tag counts them when they arrive).
var _stars_flying := 0
var _last_tick_ms := 0
var _tick_pitch := 1.0
## Free flight: no rings, stars, timer or landing spot to point at.
var free_mode := false
## Flying Lessons: no score, so points stay as floating texts.
var show_score := true


func _ready() -> void:
	layer = 5
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Speed lines and pops sit under the paper tags.
	_fx = FxLayer.new()
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_fx)

	_tl = PaperTag.new()
	_tl.tape = true
	_tl.seed_value = 3
	var tlv := VBoxContainer.new()
	tlv.add_theme_constant_override("separation", -8)
	_tl.add_child(tlv)
	_height = UIKit.label("14 m", UIKit.display_font(), 30, INK)
	_speed = UIKit.label("36 km/h", UIKit.ui_font(), 20, PENCIL)
	tlv.add_child(_height)
	tlv.add_child(_speed)
	_root.add_child(_tl)
	_fps = UIKit.label("", UIKit.ui_font(), 18, Color.WHITE)
	_fps.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_fps.add_theme_constant_override("outline_size", 6)
	_fps.visible = false
	_root.add_child(_fps)

	_tr = HBoxContainer.new()
	_tr.add_theme_constant_override("separation", 6)
	_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_tr)
	var gp := PaperTag.new()
	gp.seed_value = 7
	_gusts = GustDoodles.new()
	gp.add_child(_gusts)
	_tr.add_child(gp)
	var sp := PaperTag.new()
	sp.seed_value = 11
	_stars = UIKit.label("★ 0/0", UIKit.display_font(), 26, Color("#c98a12"))
	sp.add_child(_stars)
	_tr.add_child(sp)
	var tp := PaperTag.new()
	tp.seed_value = 13
	_timer = UIKit.label("0.0 s", UIKit.display_font(), 26, INK)
	_timer.custom_minimum_size.x = 70
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tp.add_child(_timer)
	_tr.add_child(tp)

	_score_tag = PaperTag.new()
	_score_tag.seed_value = 19
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 6)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score_tag.add_child(sh)
	var spark := SparkleIcon.new()
	sh.add_child(spark)
	_score_label = UIKit.label("0", UIKit.display_font(), 28, Color("#c98a12"))
	_score_label.custom_minimum_size.x = 44
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sh.add_child(_score_label)
	_root.add_child(_score_tag)
	_streak_badge = UIKit.label("", UIKit.display_font(), 32, UIKit.PATH)
	_streak_badge.add_theme_color_override("font_outline_color", Color.WHITE)
	_streak_badge.add_theme_constant_override("outline_size", 8)
	_streak_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streak_badge.visible = false
	_root.add_child(_streak_badge)

	_target_pill = PaperTag.new()
	_target_pill.seed_value = 17
	_target_pill.tape = true
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 8)
	_target_pill.add_child(th)
	_heading = UIWidgets.HeadingArrow.new()
	th.add_child(_heading)
	_ring_icon = RingIcon.new()
	th.add_child(_ring_icon)
	_target_label = UIKit.label("", UIKit.display_font(), 24, INK)
	th.add_child(_target_label)
	_root.add_child(_target_pill)

	_danger = UIKit.label("", UIKit.display_font(), 34, Color("#ff5a4a"))
	_danger.add_theme_color_override("font_outline_color", Color.WHITE)
	_danger.add_theme_constant_override("outline_size", 10)
	_danger.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger.visible = false
	_root.add_child(_danger)

	_vario = PaperVario.new()
	_root.add_child(_vario)

	_banner = UIKit.label("", UIKit.display_font(), 56, Color.WHITE)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.add_theme_color_override("font_outline_color", Color(0.25, 0.15, 0.05, 0.75))
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	_root.add_child(_banner)

	_tip_tag = PaperTag.new()
	_tip_tag.seed_value = 29
	_tip_label = UIKit.label("", UIKit.display_font(), 25, INK)
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_tag.add_child(_tip_label)
	_tip_tag.modulate.a = 0.0
	_root.add_child(_tip_tag)

	_float_root = Control.new()
	_float_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_float_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_float_root)

	_edge = UIWidgets.EdgeArrow.new()
	_edge.visible = false
	_root.add_child(_edge)

	# Collected things fly over everything else.
	_fly = FlyLayer.new()
	_fly.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_fly)

	get_viewport().size_changed.connect(_layout)
	_layout()
	visible = false


func _layout() -> void:
	var s := Settings.viewport_size()
	var m := Settings.safe_margins()
	var portrait := s.y > s.x
	_tl.position = Vector2(m.x + 8, m.y + 8)
	var right_pad := 74.0 if Settings.touch_ui else 8.0
	_tr.reset_size()
	_tr.position = Vector2(s.x - m.z - right_pad - _tr.get_combined_minimum_size().x, m.y + 8)
	_target_pill.reset_size()
	var tw := _target_pill.get_combined_minimum_size().x
	var ty := m.y + 8 + (70.0 if portrait else 0.0)
	_target_pill.position = Vector2((s.x - tw) * 0.5, ty)
	_place_score()
	_vario.position = Vector2(m.x + 10, s.y * 0.5 - _vario.custom_minimum_size.y * 0.5)
	_vario.size = _vario.custom_minimum_size
	_banner.size = Vector2(s.x - 80.0, 80)
	_place_tip()


func reset() -> void:
	for f in _floaters:
		(f.label as Label).queue_free()
	_floaters.clear()
	_banner_queue.clear()
	if _banner_tween:
		_banner_tween.kill()
	_banner.modulate.a = 0.0
	_tip_queue.clear()
	if _tip_tween:
		_tip_tween.kill()
	_tip_tag.modulate.a = 0.0
	_edge.visible = false
	_fx.clear()
	_fly.clear()
	_score = 0
	_score_shown = 0.0
	_score_label.text = "0"
	_stars_flying = 0
	set_streak(0)


## Per-frame update while flying.
func update_flight(plane: PaperPlane, level: LevelRuntime, cam: Camera3D, time: float, delta: float) -> void:
	_fps.visible = Settings.show_fps
	if _fps.visible:
		_fps.text = "%d fps" % Engine.get_frames_per_second()
		_fps.position = _tl.position + Vector2(8, _tl.size.y + 6)
	var p := plane.get_global_transform_interpolated().origin
	_height.text = "%d m" % maxi(0, roundi(plane.agl))
	_speed.text = "%d km/h" % roundi(plane.state.v * 3.6)
	# The speed turns warm when the plane is getting slow.
	_speed.add_theme_color_override("font_color", Color("#c8423b") if plane.state.v < 6.0 else PENCIL)
	_gusts.set_value(plane.gusts)
	_stars.text = "★ %d/%d" % [maxi(0, level.stars_collected - _stars_flying), level.stars_total()]
	_timer.text = "%.1f s" % time
	_vario.set_vs(plane.state.vy)
	(_stars.get_parent() as Control).visible = not free_mode
	(_timer.get_parent() as Control).visible = not free_mode
	_score_tag.visible = _score_on()
	_heading.visible = not free_mode
	_ring_icon.visible = false
	if free_mode:
		_target_label.text = "Free flight" if Settings.is_mobile else "Free flight  ·  %s for a photo" % OS.get_keycode_string(KEY_F2)
		_layout_target_pill()
		_edge.visible = false
	else:
		var tgt := level.current_target()
		var tpos: Vector3 = tgt.position
		_ring_icon.visible = not tgt.is_pad
		var dist := Vector2(tpos.x - p.x, tpos.z - p.z).length()
		var dy := tpos.y - p.y
		var vert := "%d m %s" % [absi(roundi(dy)), "above" if dy >= 0.0 else "below"]
		_target_label.text = "%s  ·  %d m  ·  %s" % [tgt.label, roundi(dist), vert]
		var yaw := plane.state.yaw
		var fwd := Vector2(-sin(yaw), -cos(yaw))
		var right := Vector2(cos(yaw), -sin(yaw))
		var to := Vector2(tpos.x - p.x, tpos.z - p.z).normalized()
		_heading.set_angle(atan2(to.dot(right), to.dot(fwd)))
		_layout_target_pill()
		if plane.mode == PaperPlane.Mode.FLYING:
			_update_edge_arrow(cam, tpos)
		else:
			_edge.visible = false
	_danger.text = level.danger_text()
	_danger.visible = _danger.text != ""
	if _danger.visible:
		_danger.size.x = Settings.viewport_size().x
		_danger.position = Vector2(0, _target_pill.position.y + _target_pill.size.y + 8.0)
		_danger.modulate.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.012)
	_update_floaters(cam, delta)
	# Speed lines: gently from 43 km/h, strongest at the plane's top speed.
	_fx.speed = clampf((plane.state.v - 12.0) / 8.0, 0.0, 1.0) if plane.mode == PaperPlane.Mode.FLYING else 0.0
	# They rush out from wherever the plane is heading.
	var ahead := plane.state.pos + plane.velocity().normalized() * 60.0
	if not cam.is_position_behind(ahead):
		_fx.heading = cam.unproject_position(ahead)


func _layout_target_pill() -> void:
	var s := Settings.viewport_size()
	_target_pill.reset_size()
	var tw := _target_pill.get_combined_minimum_size().x
	_target_pill.position.x = (s.x - tw) * 0.5
	_place_score()


## The score tag hangs under the right-hand tags, right-aligned with them (and drops below the
## target tag if the two would touch, on a narrow screen), with the streak badge on its corner.
func _place_score() -> void:
	if _score_tag == null:
		return
	_score_tag.reset_size()
	var sz := _score_tag.get_combined_minimum_size()
	var right := _tr.position.x + _tr.get_combined_minimum_size().x
	var y := _tr.position.y + _tr.get_combined_minimum_size().y + 2.0
	var r := Rect2(Vector2(right - sz.x, y), sz)
	var pill := Rect2(_target_pill.position, _target_pill.get_combined_minimum_size())
	if r.grow(4.0).intersects(pill):
		r.position.y = pill.end.y + 4.0
	_score_tag.position = r.position
	_score_tag.pivot_offset = sz * 0.5
	_streak_badge.reset_size()
	_streak_badge.position = r.position + Vector2(-_streak_badge.size.x - 2.0, (sz.y - _streak_badge.size.y) * 0.5)
	_streak_badge.pivot_offset = _streak_badge.size * 0.5


func _score_on() -> bool:
	return show_score and not free_mode


func _process(delta: float) -> void:
	# The score counts up to the points that have landed, quickly when there is a lot to go.
	if _score_shown < _score:
		var real := delta / maxf(Engine.time_scale, 0.05)
		_score_shown = minf(float(_score), _score_shown + maxf((_score - _score_shown) * 9.0, 60.0) * real)
		var before := _score_label.text
		_score_label.text = _thousands(roundi(_score_shown))
		if _score_label.text.length() != before.length():
			_place_score()


static func _thousands(n: int) -> String:
	var t := str(n)
	var out := ""
	while t.length() > 3:
		out = "," + t.substr(t.length() - 3) + out
		t = t.substr(0, t.length() - 3)
	return t + out


# --- Collecting -----------------------------------------------------------------------------

## Something collected at world_pos flies up to its counter: "ring" (the ring into the target
## tag), "star" (into the star tag), "roll" and "bonus" (points), "landing" (a burst of
## sparkles). Its points fly into the score tag; without a score (lessons) they float instead.
func collect(world_pos: Vector3, cam: Camera3D, kind: String, points: int, color := UIKit.GOLD) -> void:
	var from := _from_screen(world_pos, cam)
	var label := ("Close one! +%d" if kind == "close" else "+%d") % points
	match kind:
		"ring":
			_fly.add({"kind": "ring", "from": from, "target": _ring_icon if _ring_icon.visible else _target_pill,
				"color": UIKit.PATH, "size": 10.0, "dur": 0.55, "arrive": func():
					_bump(_target_pill, 1.08)
					_bump(_ring_icon, 1.45)})
		"star":
			_stars_flying += 1
			var star_tag := _stars.get_parent() as Control
			_fly.add({"kind": "star", "from": from, "target": star_tag, "color": UIKit.GOLD, "size": 17.0, "dur": 0.65,
				"arrive": func():
					_stars_flying = maxi(0, _stars_flying - 1)
					_bump(star_tag, 1.25)})
		"bonus":
			for k in 5:
				_fly.add({"kind": "spark", "from": from + Vector2(randf_range(-40, 40), randf_range(-26, 26)),
					"target": _score_tag, "color": color, "size": 17.0, "delay": 0.05 * k})
		"landing":
			if not _score_on():
				return
			# The landing's points split over a burst of sparkles from the landing spot.
			var n := 10
			for k in n:
				var share := points / n + (1 if k < points % n else 0)
				var a := TAU * k / n + randf_range(-0.3, 0.3)
				_fly.add({"kind": "spark", "from": from, "burst": Vector2(cos(a), sin(a) * 0.7) * randf_range(50.0, 90.0),
					"target": _score_tag, "color": color if k % 2 == 0 else UIKit.GOLD, "size": randf_range(16.0, 22.0),
					"delay": 0.05 * k, "dur": 0.85, "arrive": func(): _add_points(share)})
			return
	if not _score_on():
		float_text(world_pos, label, color if kind == "bonus" else UIKit.GOLD)
		return
	var big := kind == "bonus"
	# The points start off to the side of a ring or a star, never on top of what's coming next.
	var off: Vector2 = {"ring": Vector2(78, 26), "star": Vector2(64, -30), "close": Vector2(0, -20)}.get(kind, Vector2.ZERO)
	_fly.add({"kind": "text", "text": label, "from": from + off,
		"target": _score_tag, "color": color if big else UIKit.GOLD, "size": 38.0 if big else (28.0 if kind == "close" else 22.0), "dur": 0.9 if kind == "close" else 0.55,
		"delay": 0.08 if kind in ["ring", "star"] else 0.0, "arrive": func(): _add_points(points)})


## The ring streak, shown as a little badge on the score tag's corner from three in a row.
func set_streak(n: int) -> void:
	if n < 3 or not _score_on():
		_streak_badge.visible = false
		return
	_streak_badge.text = "×%d" % n
	_streak_badge.visible = true
	_place_score()
	_streak_badge.rotation = -0.12
	_bump(_streak_badge, 1.5)


func _add_points(n: int) -> void:
	_score += n
	_bump(_score_tag, 1.18)
	# A soft tick that climbs while points keep pouring in.
	var now := Time.get_ticks_msec()
	_tick_pitch = minf(_tick_pitch + 0.06, 1.6) if now - _last_tick_ms < 260 else 1.0
	_last_tick_ms = now
	Audio.play("tick", -9.0, _tick_pitch)


func _bump(c: Control, amount: float) -> void:
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * amount, 0.07).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Where a flyer starts: the thing's place on screen, kept on screen (from the bottom middle when
## it is behind the camera).
func _from_screen(world_pos: Vector3, cam: Camera3D) -> Vector2:
	var s := Settings.viewport_size()
	if cam == null or cam.is_position_behind(world_pos):
		return Vector2(s.x * 0.5, s.y * 0.75)
	var p := cam.unproject_position(world_pos)
	return Vector2(clampf(p.x, 40.0, s.x - 40.0), clampf(p.y, 60.0, s.y - 40.0))


func _update_edge_arrow(cam: Camera3D, target: Vector3) -> void:
	if cam == null:
		_edge.visible = false
		return
	var s := Settings.viewport_size()
	var behind := cam.is_position_behind(target)
	var sp := cam.unproject_position(target)
	var margin := 46.0
	var inside := not behind and sp.x > margin and sp.x < s.x - margin and sp.y > margin and sp.y < s.y - margin
	if inside:
		_edge.visible = false
		return
	var c := s * 0.5
	var dir := sp - c
	if behind:
		dir = -dir
		if dir.length() < 1.0:
			dir = Vector2(0, 1)
	var half := c - Vector2(margin + 8, margin + 8)
	var k := minf(absf(half.x / maxf(absf(dir.x), 0.001)), absf(half.y / maxf(absf(dir.y), 0.001)))
	var pos := c + dir * k
	_edge.visible = true
	_edge.position = pos - _edge.size * 0.5
	_edge.angle = dir.angle()
	_edge.queue_redraw()


func banner(text: String, color := Color.WHITE, duration := 1.6) -> void:
	if _banner_tween and _banner_tween.is_running():
		if _banner.text == text:
			return
		if _banner_queue.size() < 3:
			_banner_queue.append([text, color, duration])
		return
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	# In the air: small and high, above where the plane is heading. After a landing or a crash
	# it can be big.
	var flying := Game.state == Game.State.FLYING
	var s := Settings.viewport_size()
	var under := _target_pill.position.y + _target_pill.size.y
	if _score_tag.visible and Settings.portrait:
		under = maxf(under, _score_tag.position.y + _score_tag.size.y)
	if _danger.visible:
		under = maxf(under, _danger.position.y + 44.0)
	_banner.position.y = under + 4.0 if flying else s.y * (0.24 if Settings.portrait else 0.22)
	_banner.size.y = 0.0
	var base := (36 if Settings.portrait else 40) if flying else (46 if Settings.portrait else 56)
	_banner.add_theme_font_size_override("font_size", base if text.length() <= 26 else int(base * 0.68))
	_banner.modulate.a = 0.0
	_banner.scale = Vector2(0.9, 0.9)
	_banner.pivot_offset = _banner.size * 0.5
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.18)
	_banner_tween.tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.chain().tween_interval(duration)
	_banner_tween.chain().tween_property(_banner, "modulate:a", 0.0, 0.35)
	_banner_tween.chain().tween_callback(_next_banner)


## Shows a banner straight away, dropping whatever is showing or waiting (e.g. the landing result).
func banner_now(text: String, color := Color.WHITE, duration := 1.6) -> void:
	_banner_queue.clear()
	if _banner_tween:
		_banner_tween.kill()
	banner(text, color, duration)


## A flying tip on a small paper note near the bottom of the screen.
func tip(text: String, duration := 3.0) -> void:
	if _tip_tween and _tip_tween.is_running():
		if _tip_label.text != text and _tip_queue.size() < 2:
			_tip_queue.append([text, duration])
		return
	_tip_label.text = text
	_place_tip()
	_tip_tag.modulate.a = 0.0
	var y := _tip_tag.position.y
	_tip_tag.position.y = y + 18.0
	_tip_tween = create_tween()
	_tip_tween.set_parallel(true)
	_tip_tween.tween_property(_tip_tag, "modulate:a", 1.0, 0.2)
	_tip_tween.tween_property(_tip_tag, "position:y", y, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tip_tween.chain().tween_interval(duration)
	_tip_tween.chain().tween_property(_tip_tag, "modulate:a", 0.0, 0.3)
	_tip_tween.chain().tween_callback(func():
		if not _tip_queue.is_empty():
			var t: Array = _tip_queue.pop_front()
			tip.call_deferred(t[0], t[1]))


## Shows a tip straight away, dropping whatever tip is showing or waiting.
func tip_now(text: String, duration := 3.0) -> void:
	drop_tips()
	tip(text, duration)


func drop_tips() -> void:
	_tip_queue.clear()
	if _tip_tween:
		_tip_tween.kill()
	_tip_tag.modulate.a = 0.0


## Bottom middle; above the thumbs on an upright phone. Long tips wrap onto two lines.
func _place_tip() -> void:
	var s := Settings.viewport_size()
	var m := Settings.safe_margins()
	var room := s.x - m.x - m.z - (40.0 if Settings.portrait else 360.0)
	var font := _tip_label.get_theme_font("font")
	var w := font.get_string_size(_tip_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if w > room else TextServer.AUTOWRAP_OFF
	_tip_label.custom_minimum_size = Vector2(room if w > room else 0.0, 72.0 if w > room else 0.0)
	_tip_tag.reset_size()
	var sz := _tip_tag.get_combined_minimum_size()
	_tip_tag.position = Vector2((s.x - sz.x) * 0.5, s.y * 0.74 - sz.y if Settings.portrait else s.y - m.w - 22.0 - sz.y)


func _next_banner() -> void:
	if _banner_queue.is_empty():
		return
	var b: Array = _banner_queue.pop_front()
	banner(b[0], b[1], b[2])


func float_text(world_pos: Vector3, text: String, color := UIKit.GOLD, size := 40) -> void:
	var l := UIKit.label(text, UIKit.display_font(), size, color)
	l.add_theme_color_override("font_outline_color", Color(0.25, 0.15, 0.05, 0.7))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_root.add_child(l)
	_floaters.append({"label": l, "pos": world_pos, "t": 0.0})


func _update_floaters(cam: Camera3D, delta: float) -> void:
	for i in range(_floaters.size() - 1, -1, -1):
		var f: Dictionary = _floaters[i]
		f.t += delta
		var l: Label = f.label
		if f.t > 1.3 or cam == null:
			l.queue_free()
			_floaters.remove_at(i)
			continue
		var wp: Vector3 = f.pos + Vector3(0, 0.5 + f.t * 1.2, 0)
		if cam.is_position_behind(wp):
			l.visible = false
			continue
		l.visible = true
		var sp := cam.unproject_position(wp)
		l.position = sp - l.size * 0.5
		l.modulate.a = 1.0 - smoothstep(0.8, 1.3, f.t)


# --- Juice ----------------------------------------------------------------------------------

## A ring of light bursting out from a ring the plane just flew through.
func pop(world_pos: Vector3, cam: Camera3D, color: Color, big := false) -> void:
	if cam == null or cam.is_position_behind(world_pos):
		return
	_fx.add_pop(cam.unproject_position(world_pos), color, big)


## Paper confetti raining down from the top of the screen (a bullseye).
func confetti(count := 150) -> void:
	_fx.add_confetti(Settings.viewport_size(), count)


# --- Paper pieces ---------------------------------------------------------------------------

## A torn scrap of paper (optionally taped on) holding a child, like a sticky note on the screen.
class PaperTag extends PanelContainer:
	var tape := false
	var seed_value := 1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 7
		add_theme_stylebox_override("panel", sb)
		resized.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_colored_polygon(MenuUI.torn_rect(Rect2(r.position + Vector2(2, 3), r.size), 1.6, seed_value, 10.0), Color(0.15, 0.08, 0.02, 0.22))
		draw_colored_polygon(MenuUI.torn_rect(r, 1.6, seed_value, 10.0), Color("#fbf8ef"))
		if tape:
			var tw := minf(46.0, size.x * 0.4)
			var tr := Rect2(Vector2(size.x * 0.5 - tw * 0.5, -6), Vector2(tw, 13))
			draw_set_transform(tr.get_center(), -0.05, Vector2.ONE)
			draw_rect(Rect2(-tr.size * 0.5, tr.size), Color(0.96, 0.66, 0.72, 0.75))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Three hand-drawn wind swirls: inked when the gust is ready, pencil outline when used, the
## refilling one drawn part-way.
class GustDoodles extends Control:
	var value := 3.0

	func _init() -> void:
		custom_minimum_size = Vector2(96, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_value(v: float) -> void:
		if absf(v - value) > 0.01:
			value = v
			queue_redraw()

	func _draw() -> void:
		for i in 3:
			var c := Vector2(16 + i * 32, size.y * 0.5)
			var f := clampf(value - i, 0.0, 1.0)
			var col := Color("#2f6f8f") if f >= 1.0 else Color(0.42, 0.4, 0.36, 0.45)
			_swirl(c, col, 1.0, 2.6 if f >= 1.0 else 1.6)
			if f > 0.0 and f < 1.0:
				_swirl(c, Color("#2f6f8f"), f, 2.6)

	## A spiral of wind ending in a little tail; `amount` draws only part of it.
	func _swirl(c: Vector2, col: Color, amount: float, w: float) -> void:
		var pts := PackedVector2Array()
		var n := int(18 * amount) + 2
		for k in n:
			var t := float(k) / 18.0
			var a := -PI * 0.5 + t * TAU * 1.1
			var r := 3.0 + t * 8.5
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		if pts.size() > 1:
			draw_polyline(pts, col, w, true)


## The climb / sink gauge on a paper strip: green when climbing, blue when sinking.
class PaperVario extends Control:
	var vs := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(34, 190)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_vs(v: float) -> void:
		vs = v
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_colored_polygon(MenuUI.torn_rect(Rect2(r.position + Vector2(2, 3), r.size), 1.4, 23, 10.0), Color(0.15, 0.08, 0.02, 0.2))
		draw_colored_polygon(MenuUI.torn_rect(r, 1.4, 23, 10.0), Color("#fbf8ef"))
		var mid := size.y * 0.5
		var h := size.y * 0.5 - 10.0
		for k in range(-4, 5):
			var y := mid - k * h / 4.0
			var w := 10.0 if k == 0 else 5.0
			draw_line(Vector2(size.x * 0.5 - w, y), Vector2(size.x * 0.5 + w, y), Color(0.42, 0.4, 0.36, 0.6), 1.5, true)
		var f := clampf(vs / 4.0, -1.0, 1.0)
		var col := Color("#3a9a52") if f >= 0.0 else Color("#3b78b8")
		var y1 := mid - f * h
		draw_rect(Rect2(size.x * 0.5 - 5, minf(mid, y1), 10, absf(y1 - mid)), Color(col, 0.75))
		var tip := Vector2(size.x * 0.5, y1)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-9, 0), tip + Vector2(9, 0), tip + Vector2(0, -7.0 * signf(f + 0.0001))]), col)


## Screen effects under the tags: speed lines at high speed, ring pops, confetti.
class FxLayer extends Control:
	var speed := 0.0
	## Where the plane is heading, on the screen: the speed lines spread out from there.
	var heading := Vector2.ZERO
	var _t := 0.0
	var _centre := Vector2.ZERO
	## Speed lines in flight: {a: angle, r: distance out (1 = the screen's edge), k: pace, w, l, t}.
	var _streaks: Array = []
	var _due := 0.0
	static var _needle: ImageTexture
	var _pops: Array = []
	var _confetti: Array = []
	var _rng := RandomNumberGenerator.new()
	var _was_active := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func clear() -> void:
		_pops.clear()
		_confetti.clear()
		_streaks.clear()
		speed = 0.0
		queue_redraw()

	func add_pop(at: Vector2, col: Color, big: bool) -> void:
		_pops.append({"at": at, "t": 0.0, "col": col, "big": big})

	func add_confetti(s: Vector2, count := 150) -> void:
		var cols := [Color("#e8546a"), Color("#f2c14e"), Color("#6fb4e8"), Color("#7fd08c"), Color("#c38be8"), Color("#ff9a33")]
		# Starts already on screen (the top third) so it shows straight away, even in slow motion.
		for i in count:
			_confetti.append({"p": Vector2(_rng.randf_range(0, s.x), _rng.randf_range(-s.y * 0.15, s.y * 0.35)),
				"v": Vector2(_rng.randf_range(-40, 40), _rng.randf_range(160, 320)), "a": _rng.randf() * TAU,
				"w": _rng.randf_range(-6.0, 6.0), "col": cols[i % cols.size()], "s": _rng.randf_range(6.0, 11.0)})

	## A needle of light: pointed at both ends, brightest toward its leading tip, feathered edges.
	static func _needle_tex() -> ImageTexture:
		if _needle == null:
			var w := 128
			var h := 24
			var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
			for x in w:
				var u := (x + 0.5) / w
				var along := pow(u, 1.4) * smoothstep(1.0, 0.86, u) * 1.15
				var half := 0.25 + 0.75 * pow(u, 0.7) * sqrt(clampf((1.0 - u) * 5.0, 0.0, 1.0))
				for y in h:
					var v := absf((y + 0.5) / h * 2.0 - 1.0) / half
					img.set_pixel(x, y, Color(1, 1, 1, clampf(along * exp(-v * v * 3.2) * smoothstep(1.0, 0.75, absf((y + 0.5) / h * 2.0 - 1.0)), 0.0, 1.0)))
			img.generate_mipmaps()
			_needle = ImageTexture.create_from_image(img)
		return _needle

	func _step_streaks(delta: float) -> void:
		var mid := size * 0.5
		# Never far off the middle, and never jumping.
		var want := mid + (heading - mid).limit_length(size.y * 0.22) if heading != Vector2.ZERO else mid
		_centre = want if _streaks.is_empty() else _centre.lerp(want, 1.0 - exp(-4.0 * delta))
		if speed > 0.01:
			_due += delta * lerpf(7.0, 58.0, speed)
			while _due >= 1.0:
				_due -= 1.0
				_streaks.append({"a": _rng.randf() * TAU, "r": _rng.randf_range(0.42, 0.75), "k": _rng.randf_range(0.85, 1.3),
					"w": _rng.randf_range(0.6, 1.5), "l": _rng.randf_range(0.7, 1.4), "t": 0.0})
		for i in range(_streaks.size() - 1, -1, -1):
			var st: Dictionary = _streaks[i]
			st.t += delta
			# Faster and faster toward the edge, the way near things rush past.
			st.r *= exp(minf(delta, 0.05) * st.k * (0.75 + 1.0 * speed))
			if st.r > 1.6 or st.t > 1.4:
				_streaks.remove_at(i)

	func _draw_streaks() -> void:
		var reach := size * 0.5
		var unit := size.y / 720.0
		var tex := _needle_tex()
		var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		for st in _streaks:
			# Spread over the screen's own shape, so they frame the view on any screen.
			var out := Vector2(cos(st.a), sin(st.a)) * reach
			var dir := out.normalized()
			var side := dir.orthogonal()
			var r0: float = st.r
			var near: Vector2 = _centre + out * r0
			var far: Vector2 = near + dir * (90.0 + 230.0 * speed) * st.l * r0 * unit
			var half: float = (3.2 + 5.0 * r0) * st.w * unit
			var alpha: float = smoothstep(0.0, 0.1, st.t) * lerpf(0.4, 0.95, speed) * smoothstep(0.0, 0.2, speed + 0.05)
			alpha *= smoothstep(0.4, 0.62, r0)
			# A faint cool shade round it keeps it visible against a bright sky.
			for layer in 2:
				var h: float = half * (1.9 if layer == 0 else 1.0)
				var col := Color(0.35, 0.42, 0.6, alpha * 0.22) if layer == 0 else Color(1.0, 0.995, 0.97, alpha)
				draw_colored_polygon(PackedVector2Array([near - side * h * 0.45, far - side * h, far + side * h, near + side * h * 0.45]), col, uvs, tex)

	func _process(delta: float) -> void:
		_t += delta
		_step_streaks(delta)
		for i in range(_pops.size() - 1, -1, -1):
			_pops[i].t += delta
			if _pops[i].t > 0.32:
				_pops.remove_at(i)
		var h := size.y
		for i in range(_confetti.size() - 1, -1, -1):
			var c: Dictionary = _confetti[i]
			c.p += c.v * delta + Vector2(sin(_t * 3.0 + c.a) * 30.0 * delta, 0)
			c.a += c.w * delta
			if c.p.y > h + 20.0:
				_confetti.remove_at(i)
		# Redraw while anything is showing, plus one last frame to clear it.
		var active := not _streaks.is_empty() or not _pops.is_empty() or not _confetti.is_empty()
		if active or _was_active:
			queue_redraw()
		_was_active = active

	func _draw() -> void:
		_draw_streaks()
		for p in _pops:
			var t: float = p.t / 0.32
			var r: float = lerpf(18.0, 92.0 if p.big else 62.0, 1.0 - pow(1.0 - t, 3.0))
			draw_arc(p.at, r, 0, TAU, 40, Color(p.col, (1.0 - t) * 0.7), lerpf(5.0, 1.0, t), true)
		for cf in _confetti:
			draw_set_transform(cf.p, cf.a, Vector2(1.0, absf(sin(cf.a * 2.0)) * 0.8 + 0.2))
			draw_rect(Rect2(-cf.s * 0.5, -cf.s * 0.3, cf.s, cf.s * 0.6), cf.col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The pink ring in the ring counter (the target tag, while the next target is a ring).
class RingIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(26, 28)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5 + Vector2(0, 1)
		draw_arc(c + Vector2(1, 1.5), 9.0, 0, TAU, 28, Color(0.25, 0.1, 0.15, 0.22), 6.5, true)
		draw_arc(c, 9.0, 0, TAU, 28, UIKit.PATH, 5.0, true)
		draw_arc(c, 9.6, -2.5, -1.2, 8, Color(1, 1, 1, 0.8), 1.6, true)


## The score tag's little gold sparkle.
class SparkleIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(24, 28)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		FlyLayer.draw_sparkle(self, size * 0.5 + Vector2(0, 1), 11.0, UIKit.GOLD, Color("#c98a12"))
		FlyLayer.draw_sparkle(self, size * 0.5 + Vector2(8, -8), 4.0, UIKit.GOLD, Color("#c98a12"))


## Things collected in flight on their way up to their counters: each pops up where it was
## collected, hangs there a moment, then swoops on a curve into its tag (shrinking, with a
## sparkly trail) and bursts into little sparks as it lands.
class FlyLayer extends Control:
	const HOLD := 0.16
	var _items: Array = []
	var _bursts: Array = []
	var _was_active := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func clear() -> void:
		_items.clear()
		_bursts.clear()
		queue_redraw()

	## item: {kind: ring|star|spark|text, from, target (Control), color, size, text?, delay?,
	## dur?, burst? (a first outward hop, for sparkles), arrive? (Callable)}
	func add(item: Dictionary) -> void:
		item.t = -float(item.get("delay", 0.0))
		item.dur = float(item.get("dur", 0.7))
		item.side = 1.0 if randf() < 0.5 else -1.0
		item.spin = randf_range(-1.0, 1.0)
		item.trail = PackedVector2Array()
		item.pos = item.from
		item.scale = 0.0
		_items.append(item)

	func _process(delta: float) -> void:
		# Real time, so the slow-motion bullseye moment doesn't hold the points back.
		var dt := delta / maxf(Engine.time_scale, 0.05)
		for i in range(_items.size() - 1, -1, -1):
			var it: Dictionary = _items[i]
			it.t += dt
			if it.t < 0.0:
				continue
			var k: float = it.t / it.dur
			var target: Control = it.target
			var to: Vector2 = target.get_global_rect().get_center() if is_instance_valid(target) and target.is_visible_in_tree() else it.from + Vector2(0, -60)
			var start: Vector2 = it.from + it.get("burst", Vector2.ZERO)
			if k < HOLD:
				# Pop up (a little overshoot) and drift up, or hop out of the burst.
				var h := k / HOLD
				it.scale = _back(h) * 1.15
				it.pos = (it.from as Vector2).lerp(start, 1.0 - pow(1.0 - h, 3.0)) + Vector2(0, -14.0 * h)
			else:
				var u := clampf((k - HOLD) / (1.0 - HOLD), 0.0, 1.0)
				var e := u * u * (3.0 - 2.0 * u)
				e = lerpf(e, u * u, 0.5)
				var a: Vector2 = start + Vector2(0, -14.0)
				# A curve that leans to one side and up, so flyers fan out rather than stack.
				var mid: Vector2 = (a + to) * 0.5
				var ctrl: Vector2 = mid + (to - a).orthogonal().normalized() * (it.side * minf(140.0, (to - a).length() * 0.3)) + Vector2(0, -40)
				it.pos = a.lerp(ctrl, e).lerp(ctrl.lerp(to, e), e)
				it.scale = lerpf(1.15, 0.5, e)
				var tr: PackedVector2Array = it.trail
				tr.append(it.pos)
				if tr.size() > 9:
					tr.remove_at(0)
				it.trail = tr
			if k >= 1.0:
				_burst(to, it.color)
				if it.has("arrive"):
					(it.arrive as Callable).call()
				_items.remove_at(i)
		for i in range(_bursts.size() - 1, -1, -1):
			_bursts[i].t += dt
			if _bursts[i].t > 0.35:
				_bursts.remove_at(i)
		var active := not _items.is_empty() or not _bursts.is_empty()
		if active or _was_active:
			queue_redraw()
		_was_active = active

	func _burst(at: Vector2, col: Color) -> void:
		_bursts.append({"at": at, "t": 0.0, "col": col, "a": randf() * TAU})

	static func _back(x: float) -> float:
		var c := 2.2
		var y := x - 1.0
		return 1.0 + (c + 1.0) * y * y * y + c * y * y

	func _draw() -> void:
		for b in _bursts:
			var t: float = b.t / 0.35
			var r := lerpf(10.0, 34.0, 1.0 - pow(1.0 - t, 2.0))
			for k in 6:
				var a: float = b.a + TAU * k / 6.0
				var d := Vector2(cos(a), sin(a))
				draw_line(b.at + d * r * 0.55, b.at + d * r, Color(b.col, 1.0 - t), lerpf(3.5, 1.0, t), true)
			draw_circle(b.at, lerpf(14.0, 4.0, t), Color(1, 1, 1, (1.0 - t) * 0.5))
		for it in _items:
			if it.t < 0.0:
				continue
			var col: Color = it.color
			var tr: PackedVector2Array = it.trail
			for j in tr.size():
				var f := float(j + 1) / tr.size()
				draw_circle(tr[j], 1.5 + 4.0 * f * it.scale, Color(col.lightened(0.35), 0.45 * f))
			var p: Vector2 = it.pos
			var s: float = it.scale
			var sz: float = it.size * s
			match it.kind:
				"ring":
					draw_arc(p, sz, 0, TAU, 32, Color(0.25, 0.1, 0.15, 0.25), sz * 0.5 + 3.0, true)
					draw_arc(p, sz, 0, TAU, 32, col, sz * 0.45, true)
					draw_arc(p, sz * 1.05, -2.4, -1.2, 10, Color(1, 1, 1, 0.75), sz * 0.14, true)
				"star":
					draw_set_transform(p, it.t * 5.0 * it.spin, Vector2.ONE)
					draw_circle(Vector2.ZERO, sz * 1.3, Color(1.0, 0.9, 0.5, 0.25))
					UIKit.draw_star(self, Vector2.ZERO, sz, col, Color("#c98a12"))
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				"spark":
					draw_set_transform(p, it.t * 4.0 * it.spin, Vector2.ONE)
					draw_sparkle(self, Vector2.ZERO, sz, col, col.darkened(0.3))
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				"text":
					var font := UIKit.display_font()
					var fs := int(it.size)
					var w := font.get_string_size(it.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
					draw_set_transform(p, 0.0, Vector2.ONE * s)
					var o := Vector2(-w.x * 0.5, fs * 0.35)
					draw_string_outline(font, o, it.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 9, Color(0.3, 0.16, 0.05, 0.75))
					draw_string(font, o, it.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	## A four-pointed twinkle with a white heart.
	static func draw_sparkle(ci: CanvasItem, c: Vector2, r: float, fill: Color, edge: Color) -> void:
		var pts := PackedVector2Array()
		for i in 8:
			var a := -PI * 0.5 + i * PI / 4.0
			var rr := r if i % 2 == 0 else r * 0.32
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		ci.draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		ci.draw_polyline(pts, edge, maxf(1.2, r * 0.12), true)
		ci.draw_circle(c, r * 0.22, Color(1, 1, 1, 0.9))
