extends "res://scenes/ambient/pedestrian.gd"
## Someone at the rooftop party (City flight 4), cheering the plane in: both arms up, bouncing a
## little. `outfit` adds a hat and an apron: "artist", "baker", "gardener" or "" (the dancer).

@export var outfit := ""


func _ready() -> void:
	super()
	var b := MeshBuilder.new()
	var m := Mats.get_mat("solid")
	match outfit:
		"baker":
			b.cylinder(m, Transform3D(Basis(), Vector3(0, 1.74, 0)), 0.15, 0.17, 0.16, 12, Color("#fdfaf2"))
			b.sphere(m, Vector3(0, 1.95, 0), Vector3(0.22, 0.13, 0.22), 4, 10, Color("#fdfaf2"))
			b.box(m, Transform3D(Basis(), Vector3(0, 1.0, -0.19)), Vector3(0.28, 0.62, 0.02), Color("#fdfaf2"))
		"artist":
			b.sphere(m, Vector3(0.04, 1.8, 0), Vector3(0.21, 0.07, 0.21), 4, 10, Color("#2f3a56"))
			b.sphere(m, Vector3(0.04, 1.88, 0), Vector3(0.025, 0.035, 0.025), 3, 5, Color("#2f3a56"))
			for k in 4:
				b.sphere(m, Vector3(-0.1 + k * 0.07, 1.0 + (k % 3) * 0.13, -0.185), Vector3(0.035, 0.035, 0.01), 3, 6, [Color("#e8546a"), Color("#2f8fd6"), Color("#f2c14e"), Color("#3fae7a")][k])
		"gardener":
			b.cylinder(m, Transform3D(Basis(), Vector3(0, 1.75, 0)), 0.34, 0.32, 0.025, 14, Color("#e8c878"))
			b.sphere(m, Vector3(0, 1.79, 0), Vector3(0.18, 0.13, 0.18), 4, 10, Color("#e8c878"))
			b.box(m, Transform3D(Basis(), Vector3(0, 0.95, -0.19)), Vector3(0.28, 0.55, 0.02), Color("#4f8a45"))
	if not b.is_empty():
		_body.add_child(b.build_instance("Outfit"))


func _process(delta: float) -> void:
	_t += delta
	var k := _t * 5.0 + phase * 9.0
	_body.position.y = absf(sin(k)) * 0.09
	_arms[0].rotation = Vector3(PI, 0, -0.45 + sin(k * 1.3) * 0.25)
	_arms[1].rotation = Vector3(PI, 0, 0.45 - sin(k * 1.3 + 0.8) * 0.25)
