extends CanvasLayer
## The Hangar: pick the plane's design, paper, trail and wing sticker from picture cards. In the
## big preview the plane circles slowly, so it shows from every side, with its real trail.
## Items unlock with ribbons earned across all flights.

signal closed

var _done: Button
var _clouds: Array = []

const KINDS := [["shape", "Plane"], ["paper", "Paper"], ["trail", "Trail"], ["sticker", "Sticker"]]

var _sheet: NotebookSheet
var _ribbons_label: Label
var _preview_box: SubViewportContainer
var _viewport: SubViewport
var _preview_plane: MeshInstance3D
var _flyer: Node3D
var _trail: PlaneTrail
var _body: BoxContainer
var _options: VBoxContainer
var _buttons := {}  # kind -> {id: HangarCard}
var _tabs := {}  # kind -> Button
var _pages := {}  # kind -> GridContainer
var _page := "shape"
var _t := 0.0


func _ready() -> void:
	layer = 12
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.15, 0.08, 0.02, 0.3)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	_sheet = NotebookSheet.new()
	_sheet.tilt_degrees = -0.8
	root.add_child(_sheet)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_sheet.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := UIKit.label("Hangar", UIKit.display_font(), 54, UIKit.INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_ribbons_label = UIKit.label("", UIKit.ui_font(), 22, UIKit.INK_DARK)
	head.add_child(_ribbons_label)
	_body = HBoxContainer.new()
	_body.add_theme_constant_override("separation", 18)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_body)
	_build_preview()
	_body.add_child(_preview_box)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScroll.attach(scroll)
	_options = VBoxContainer.new()
	_options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_options.add_theme_constant_override("separation", 12)
	_body.add_child(_options)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	_options.add_child(tabs)
	_options.add_child(scroll)
	# (A little room round the cards, so the ring round the chosen one isn't cut off.)
	var page_box := MarginContainer.new()
	page_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "right", "bottom"]:
		page_box.add_theme_constant_override("margin_" + side, 6)
	scroll.add_child(page_box)
	var tab_group := ButtonGroup.new()
	for k in KINDS:
		var kind: String = k[0]
		var tab := _chip(k[1], tab_group)
		tab.add_theme_font_override("font", UIKit.display_font())
		tab.add_theme_font_size_override("font_size", 26)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(func(): _show_page(kind))
		tabs.add_child(tab)
		_tabs[kind] = tab
		var grid := GridContainer.new()
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		page_box.add_child(grid)
		_pages[kind] = grid
		var group := ButtonGroup.new()
		_buttons[kind] = {}
		for it in Cosmetics.items(kind):
			var b := HangarCard.make(kind, it, group)
			var id: String = it.id
			b.pressed.connect(func(): _select(kind, id))
			grid.add_child(b)
			_buttons[kind][it.id] = b
	_show_page("shape")
	var row := HBoxContainer.new()
	v.add_child(row)
	var hint := UIKit.label("Earn ribbons to unlock more. Looks only, the flight stays the same.", UIKit.body_font(), 16, UIKit.PENCIL)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# One line, cut with "..." if short of room. A wrapping label measured before the page is laid
	# out reports one word per line, which made the whole page taller than the screen.
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.custom_minimum_size.x = 120
	row.add_child(hint)
	var done := UIKit.paper_button("Done", true, 28)
	_done = done
	done.pressed.connect(func():
		close()
		closed.emit())
	row.add_child(done)
	get_viewport().size_changed.connect(_layout)
	visible = false


func _show_page(kind: String) -> void:
	_page = kind
	for k in _pages:
		(_pages[k] as Control).visible = k == kind
		(_tabs[k] as Button).set_pressed_no_signal(k == kind)


func _chip(text: String, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = group
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", UIKit.ui_font())
	b.add_theme_font_size_override("font_size", 19)
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(16)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		sb.set_border_width_all(2)
		sb.border_color = Color(UIKit.INK, 0.6)
		sb.bg_color = Color(1, 1, 1, 0.5)
		match st:
			"hover": sb.bg_color = Color(UIKit.INK, 0.12)
			"pressed", "hover_pressed":
				sb.bg_color = UIKit.INK
				sb.border_color = UIKit.INK
			"disabled":
				sb.bg_color = Color(0.85, 0.83, 0.8, 0.4)
				sb.border_color = Color(UIKit.PENCIL, 0.25)
			"focus":
				sb.draw_center = false
				sb.border_color = UIKit.GOLD_DEEP
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", UIKit.INK_DARK)
	b.add_theme_color_override("font_pressed_color", UIKit.PAPER)
	b.add_theme_color_override("font_hover_pressed_color", UIKit.PAPER)
	b.add_theme_color_override("font_disabled_color", Color(UIKit.PENCIL, 0.6))
	return b


func _build_preview() -> void:
	_preview_box = SubViewportContainer.new()
	_preview_box.stretch = true
	_preview_box.custom_minimum_size = Vector2(380, 250)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_preview_box.add_child(_viewport)
	var env := Environment.new()
	# A golden-hour sky over distant hills (soft and hazy, so every trail still shows clearly).
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#2f6fb8")
	sky_mat.sky_horizon_color = Color("#8fbbe0")
	sky_mat.ground_horizon_color = Color("#8fbbe0")
	sky_mat.ground_bottom_color = Color("#5f8f4a")
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#8fb4d6")
	env.fog_depth_begin = 45.0
	env.fog_depth_end = 220.0
	# Haze on the hills only: the sky keeps its blue.
	env.fog_sky_affect = 0.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cfe0f2")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffd3a1")
	sun.light_energy = 1.15
	sun.rotation = Vector3(-0.9, 0.6, 0)
	_viewport.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 34.0
	# Close to the plane and level with it, so it flies against the sky with the hills below.
	var cam_pos := Vector3(0, -0.1, 3.05)
	cam.transform = Transform3D(Basis.looking_at(Vector3(0, 0.08, 0) - cam_pos, Vector3.UP), cam_pos)
	_viewport.add_child(cam)
	_build_scenery()
	# The plane circles slowly; the trail follows it exactly as in a flight.
	_flyer = Node3D.new()
	_flyer.name = "Flyer"
	_viewport.add_child(_flyer)
	_preview_plane = MeshInstance3D.new()
	_preview_plane.mesh = PaperPlaneMesh.get_mesh()
	_flyer.add_child(_preview_plane)
	_trail = PlaneTrail.new()
	_trail.source = _flyer
	_viewport.add_child(_trail)


func open() -> void:
	visible = true
	_trail.clear()
	_trail.active = true
	_refresh()
	_layout()
	if not get_tree().process_frame.is_connected(_layout):
		get_tree().process_frame.connect(_layout, CONNECT_ONE_SHOT)
	_show_page("shape")
	# Controllers: start on the selected plane design.
	var sel: Button = _buttons.get("shape", {}).get(Game.cosmetics.get("shape", "dart"))
	(sel if sel else _done).grab_focus()


func close() -> void:
	visible = false
	_trail.active = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		close()
		closed.emit()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	var ribbons := Game.total_ribbons()
	_ribbons_label.text = ("Test mode: all unlocked" if Game.unlock_all else "Ribbons earned: %d" % ribbons)
	for kind in _buttons:
		for id in _buttons[kind]:
			var b: HangarCard = _buttons[kind][id]
			var req := Cosmetics.requirement(kind, id)
			var unlocked := Cosmetics.is_unlocked(kind, id, ribbons)
			b.disabled = not unlocked
			b.locked = not unlocked
			b.need = req
			b.paper = Game.cosmetics.paper
			b.set_pressed_no_signal(Game.cosmetics.get(kind, "") == id)
			b.queue_redraw()
	Cosmetics.apply(_preview_plane, Game.cosmetics.paper, Game.cosmetics.sticker, Game.cosmetics.shape)
	if _trail.style != Game.cosmetics.trail:
		_trail.set_style(Game.cosmetics.trail)
		_trail.clear()


func _select(kind: String, id: String) -> void:
	Game.set_cosmetic(kind, id)
	_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	# A slow, tight circle in front of the camera, leaning into the turn, so every side shows.
	var a := _t * 0.8
	var dir := Vector3(-sin(a), 0.08 * cos(a * 2.0), cos(a)).normalized()
	# (The whole circle is tipped towards the camera, to look down on the wings.)
	var tip := Basis(Vector3.RIGHT, 0.55)
	_flyer.position = tip * Vector3(cos(a) * 0.26, 0.05 * sin(a * 2.0), sin(a) * 0.26) + Vector3(0, 0.1, 0)
	_flyer.basis = tip * Basis.looking_at(dir, Vector3.UP) * Basis(Vector3(0, 0, 1), -0.34 + 0.06 * sin(_t * 1.3))
	for c in _clouds:
		c.position.x += delta * 2.0
		if c.position.x > 70.0:
			c.position.x = -70.0


## The view behind the preview plane: rolling hills with a few trees and cottages, and soft
## clouds drifting across the sky.
func _build_scenery() -> void:
	var b := MeshBuilder.new()
	var grass := Mats.get_mat("solid")
	var greens := [Color("#5f9a4a"), Color("#4c8740"), Color("#72a852"), Color("#477a3a")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	# Three rows of low hills well behind the plane, lighter (hazier) the further they are, with
	# trees and little cottages on the nearest ones.
	for row in 3:
		var z := -55.0 - row * 30.0
		var base := -12.0 + row * 2.0
		var x := -90.0 - row * 20.0
		while x < 90.0 + row * 20.0:
			var w := rng.randf_range(26.0, 40.0) * (1.0 + row * 0.3)
			var h := rng.randf_range(6.0, 9.0) + row * 2.5
			b.sphere(grass, Vector3(x, base, z), Vector3(w * 0.6, h, 14.0), 5, 12, Color(greens[rng.randi() % greens.size()]).lerp(Color("#d9e6cf"), row * 0.28))
			if row == 0:
				var top := base + h
				for k in 3:
					var tx := x + rng.randf_range(-w * 0.22, w * 0.22)
					var ty := top - 0.8 - absf(tx - x) * absf(tx - x) * h / (w * w * 0.36) * 0.9
					var tz := z + 6.0
					if rng.randf() < 0.3:
						var hc := Color(["#f2d58f", "#e9b7a1", "#cfe3e8"][rng.randi() % 3])
						b.box(grass, Transform3D(Basis(), Vector3(tx, ty + 1.0, tz)), Vector3(3.0, 2.0, 2.4), hc)
						b.cylinder(grass, Transform3D(Basis(), Vector3(tx, ty + 2.0, tz)), 2.3, 0.05, 1.5, 4, Color("#c8423b"))
					else:
						b.cylinder(grass, Transform3D(Basis(), Vector3(tx, ty, tz)), 0.2, 0.2, 1.6, 5, Color("#7a5a40"))
						b.sphere(grass, Vector3(tx, ty + 2.3, tz), Vector3(1.4, 1.7, 1.4), 4, 8, Color(["#e0a43a", "#6f9e4c", "#c8603a"][rng.randi() % 3]))
			x += w * 0.8
	var hills := b.build_instance("Hills", false)
	_viewport.add_child(hills)
	# Clouds: soft billboards drifting slowly.
	var tex := TexGen.get_tex("cloud")
	_clouds = []
	for i in 5:
		var q := QuadMesh.new()
		var w := rng.randf_range(30.0, 55.0)
		q.size = Vector2(w, w * 0.42)
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.albedo_color = Color(1, 0.97, 0.93, 0.85)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.disable_fog = true
		q.material = m
		var c := MeshInstance3D.new()
		c.mesh = q
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.position = Vector3(rng.randf_range(-60.0, 60.0), rng.randf_range(14.0, 26.0), -120.0 - i * 10.0)
		_viewport.add_child(c)
		_clouds.append(c)


func _layout() -> void:
	var s := Settings.viewport_size()
	var portrait := s.y > s.x
	var want_vertical := portrait
	if (_body is HBoxContainer and want_vertical) or (_body is VBoxContainer and not want_vertical):
		var parent := _body.get_parent()
		var idx := _body.get_index()
		var nb: BoxContainer = VBoxContainer.new() if want_vertical else HBoxContainer.new()
		nb.add_theme_constant_override("separation", 18)
		nb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		for c in _body.get_children():
			_body.remove_child(c)
			nb.add_child(c)
		parent.remove_child(_body)
		_body.queue_free()
		parent.add_child(nb)
		parent.move_child(nb, idx)
		_body = nb
	_preview_box.custom_minimum_size = Vector2(0, 330) if portrait else Vector2(430, 250)
	var w := minf(s.x - 24.0, 1080.0)
	var h := minf(s.y - 24.0, 660.0 if not portrait else 1180.0)
	# Shrink to the wanted size even if an earlier measurement made the page grow.
	_sheet.reset_size()
	_sheet.size = Vector2(w, h)
	_sheet.position = (s - _sheet.size) * 0.5
