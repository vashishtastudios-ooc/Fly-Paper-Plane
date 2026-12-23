extends RefCounted
## Draws the tiling wallpapers for the rooms the plane flies through. Nearly white, so each room
## tints its own paper: "stripe", "flower", "dots", "star", "leaf", "diamond" and "check" (tiles).

const S := 256
const BASE := Color(0.98, 0.975, 0.96)


static func make(pattern: String) -> Image:
	var img := Image.create(S, S, false, Image.FORMAT_RGB8)
	img.fill(BASE)
	match pattern:
		"stripe":
			for k in 4:
				img.fill_rect(Rect2i(k * 64, 0, 32, S), Color(0.88, 0.875, 0.86))
				for x in [k * 64 - 1, k * 64 + 31]:
					img.fill_rect(Rect2i(posmod(x, S), 0, 2, S), Color(0.76, 0.72, 0.62))
		"flower":
			for k in 8:
				var c := Vector2(32 + (k % 4) * 64, 32 + int(k / 4.0) * 128 + 64 * (k % 2))
				var green := Color(0.66, 0.82, 0.58)
				for s in [-1.0, 1.0]:
					_oval(img, c + Vector2(s * 13, 13), Vector2(9, 4), s * 0.7, green)
				var petal := Color(1.0, 0.66, 0.68) if k % 3 != 1 else Color(0.72, 0.76, 1.0)
				for p in 5:
					var a := TAU * p / 5.0 - PI * 0.5
					_oval(img, c + Vector2.from_angle(a) * 7.5, Vector2(6.5, 5), a, petal)
				_oval(img, c, Vector2(4, 4), 0.0, Color(1.0, 0.88, 0.45))
		"dots":
			var cols := [Color(1.0, 0.62, 0.62), Color(1.0, 0.85, 0.45), Color(0.6, 0.82, 1.0), Color(0.66, 0.9, 0.66)]
			for k in 16:
				var row := int(k / 4.0)
				_oval(img, Vector2((k % 4) * 64 + 32 * (row % 2) + 16, row * 64 + 32), Vector2(9, 9), 0.0, cols[(k + row) % 4])
		"star":
			for k in 8:
				var c := Vector2(32 + (k % 4) * 64, 32 + int(k / 4.0) * 128 + 64 * (k % 2))
				_star(img, c, 13.0 if k % 2 == 0 else 9.0, Color(1.0, 0.88, 0.5))
				_oval(img, c + Vector2(30, 24), Vector2(2.5, 2.5), 0.0, Color(1, 1, 1))
		"leaf":
			for k in 8:
				var c := Vector2(32 + (k % 4) * 64, 32 + int(k / 4.0) * 128 + 64 * (k % 2))
				var green := Color(0.7, 0.84, 0.66) if k % 2 == 0 else Color(0.78, 0.84, 0.62)
				for y in 40:
					_put(img, int(c.x + sin(y * 0.12) * 2.0), int(c.y - 20 + y), green * 0.9)
				for p in 3:
					for s in [-1.0, 1.0]:
						_oval(img, c + Vector2(s * 8, -9 + p * 12), Vector2(8.5, 3.8), s * -0.6, green)
				_oval(img, c + Vector2(0, -23), Vector2(3.8, 7), 0.0, green)
		"diamond":
			for x in S:
				for k in 4:
					for w in 3:
						_put(img, x, x + k * 64 + w, Color(0.84, 0.8, 0.7))
						_put(img, x, -x + k * 64 + w, Color(0.84, 0.8, 0.7))
			for k in 32:
				var row := int(k / 4.0)
				var c := Vector2((k % 4) * 64 + 32 * (row % 2) + 32, row * 32)
				for p in 4:
					_oval(img, c + Vector2.from_angle(PI * 0.5 * p) * 5.0, Vector2(5, 2.8), PI * 0.5 * p, Color(0.88, 0.78, 0.55))
		"check":
			for k in 4:
				img.fill_rect(Rect2i(k * 64, 0, 3, S), Color(0.84, 0.86, 0.86))
				img.fill_rect(Rect2i(0, k * 64, S, 3), Color(0.84, 0.86, 0.86))
			for k in 16:
				var cell := Vector2((k % 4) * 64 + 33, int(k / 4.0) * 64 + 33)
				if (k + int(k / 4.0)) % 2 == 0:
					for p in 4:
						_oval(img, cell + Vector2.from_angle(PI * 0.5 * p) * 10.0, Vector2(9, 4.5), PI * 0.5 * p, Color(0.5, 0.68, 0.9))
					_oval(img, cell, Vector2(4, 4), 0.0, Color(1.0, 0.82, 0.45))
	return img


static func _put(img: Image, x: int, y: int, c: Color, a := 1.0) -> void:
	x = posmod(x, S)
	y = posmod(y, S)
	img.set_pixel(x, y, c if a >= 1.0 else img.get_pixel(x, y).lerp(c, a))


## A soft-edged oval with half axes r, turned by `ang`.
static func _oval(img: Image, c: Vector2, r: Vector2, ang: float, col: Color) -> void:
	var m := int(maxf(r.x, r.y)) + 2
	for dy in range(-m, m + 1):
		for dx in range(-m, m + 1):
			var p := Vector2(dx, dy).rotated(-ang)
			var d := (Vector2(p.x / r.x, p.y / r.y).length() - 1.0) * minf(r.x, r.y)
			if d < 0.5:
				_put(img, int(c.x) + dx, int(c.y) + dy, col, clampf(0.5 - d, 0.0, 1.0))


static func _star(img: Image, c: Vector2, r: float, col: Color) -> void:
	var m := int(r) + 2
	for dy in range(-m, m + 1):
		for dx in range(-m, m + 1):
			var p := Vector2(dx, dy)
			var a := absf(fposmod(p.angle() + PI * 0.5 + PI / 5.0, TAU / 5.0) - PI / 5.0) / (PI / 5.0)
			var edge := r * lerpf(1.0, 0.5, pow(a, 0.8))
			var d := p.length() - edge
			if d < 0.5:
				_put(img, int(c.x) + dx, int(c.y) + dy, col, clampf(0.5 - d, 0.0, 1.0))
