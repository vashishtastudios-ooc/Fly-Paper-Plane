class_name PlaneWind
extends Node3D
## The air the paper plane flies through, made visible: a pair of soft strokes that part at the nose and
## wrap back round the wings (from about 36 km/h, longer and brighter with speed), and a pair of
## crescents off the nose for the throw, a gust or a hard dive. Only for show. Sits in the plane's
## Visual, so the flow banks with the wings.

const SHADER := preload("res://shaders/plane_wind.gdshader")
const START := 9.6
const FULL := 16.0
const PUFF_TIME := 0.55
## Streamline length in metres: how far one wisp travels.
const RUN := 2.45

var _wisps: MeshInstance3D
var _puff: MeshInstance3D
var _wm: ShaderMaterial
var _pm: ShaderMaterial
var _strength := 0.0
var _flow := 0.0
var _puff_t := 1.0
var _dive_armed := true
var _bend := Vector2.ZERO


func _ready() -> void:
	_wm = ShaderMaterial.new()
	_wm.shader = SHADER
	_pm = ShaderMaterial.new()
	_pm.shader = SHADER
	_pm.set_shader_parameter("is_puff", true)
	_wisps = _instance("Wisps", _wisp_mesh(), _wm)
	_puff = _instance("Puff", _puff_mesh(), _pm)


func _instance(n: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


## Call every frame with the plane's speed, pitch and bank (the turn's, and the model's own lean);
## `on` is false when it isn't flying.
func update(v: float, pitch: float, turn: float, lean: float, on: bool, dt: float) -> void:
	var want := clampf((v - START) / (FULL - START), 0.0, 1.0) if on else 0.0
	_strength = lerpf(_strength, want, 1.0 - exp(-(5.0 if on else 14.0) * dt))
	_wisps.visible = _strength > 0.01
	if _wisps.visible:
		_flow = fposmod(_flow + v * dt / RUN * 0.26, 1.0)
		_wm.set_shader_parameter("strength", _strength)
		_wm.set_shader_parameter("flow", _flow)
		# The air curves with the turn (and with the climb), whichever way up the plane is.
		_bend = _bend.lerp(Vector2(turn * 0.2, -pitch * 0.16), 1.0 - exp(-5.0 * dt))
		_wm.set_shader_parameter("bend", _bend.rotated(-lean))
	# A dive that gets really fast punches through the air once; it is ready again after easing off.
	if on and _dive_armed and v > 13.0 and pitch < -0.3:
		_dive_armed = false
		puff(0.8)
	elif v < 11.5 or pitch > -0.1:
		_dive_armed = true
	if _puff_t < 1.0:
		# (A slow frame, as at the throw, shouldn't skip it.)
		_puff_t = minf(1.0, _puff_t + minf(dt, 0.034) / PUFF_TIME)
		_pm.set_shader_parameter("puff_t", _puff_t)
	_puff.visible = _puff_t < 1.0 and on


func puff(power := 1.0) -> void:
	_puff_t = 0.0
	_pm.set_shader_parameter("puff_t", 0.0)
	_pm.set_shader_parameter("puff_power", power)


func clear() -> void:
	_strength = 0.0
	_puff_t = 1.0
	_dive_armed = true
	_wisps.visible = false
	_puff.visible = false


## For the loading screen's warm-up.
func warm(on: bool) -> void:
	clear()
	_wisps.visible = on
	_puff.visible = on


## Where the air on one side's streamline is, u = 0 (ahead of the nose) .. 1 (behind the tail).
## Seen from behind it rises off the nose, sweeps out over the wing and curls down round the
## wingtip: one smooth spiral, wide enough to clear every plane design.
static func _stream(u: float, side: float) -> Vector3:
	var out := smoothstep(0.1, 1.0, u)
	var r := 0.045 + 0.68 * out
	var turn := deg_to_rad(lerpf(82.0, -24.0, smoothstep(0.2, 1.0, u)))
	return Vector3(side * cos(turn) * r, 0.02 + sin(turn) * r * 0.72, lerpf(-1.3, 1.15, u))


static func _wisp_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 56
	# Just two, a matching pair: they part at the nose and one wraps round each wing.
	for side in [-1.0, 1.0]:
		var half_w := 0.05
		for j in seg:
			var q := []
			for jj in [j, j + 1]:
				var u: float = float(jj) / seg
				var p := _stream(u, side)
				var d := (_stream(minf(u + 0.01, 1.0), side) - _stream(maxf(u - 0.01, 0.0), side)).normalized()
				q.append([p, d, u])
			for c in [[0, 0.0], [1, 0.0], [1, 1.0], [0, 0.0], [1, 1.0], [0, 1.0]]:
				var e: Array = q[c[0]]
				st.set_normal(e[1])
				st.set_uv(Vector2(e[2], c[1]))
				st.set_uv2(Vector2(0.0, half_w))
				st.add_vertex(e[0])
	return st.commit()


## A shell opening backward from the nose like an umbrella.
static func _puff_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 12
	var segs := 64
	var at := func(a: int, b: int) -> Array:
		var t := float(a) / rings
		var ang := TAU * b / segs
		return [Vector3(cos(ang) * t * 0.5, sin(ang) * t * 0.42, t * t * 0.55), Vector2(float(b) / segs, t)]
	for a in rings:
		for b in segs:
			for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var v: Array = at.call(a + c[0], b + c[1])
				st.set_normal(Vector3.BACK)
				st.set_uv(v[1])
				st.add_vertex(v[0])
	return st.commit()
