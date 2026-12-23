extends Node
## SFX, wind and birdsong are synthesized into small AudioStreamWAVs on worker threads at startup.
## Background music is one looping Ogg per place, in res://music/.

const RATE := 22050
const MUSIC_RATE := 16000
const SFX_POOL := 10
const MUSIC_DIR := "res://music/%s.ogg"
## Every music track, and the synthesized one that stands in while it has no file.
const MUSIC := {"menu": "day", "linden": "day", "harbour": "day", "city": "city", "night": "night", "snow": "city", "factory": "city"}
## Tracks that share another track's file until they have their own.
const MUSIC_ALIAS := {"snow": "city", "factory": "city"}

var _streams := {}           # name -> AudioStreamWAV (or Array of variants)
var _pool: Array[AudioStreamPlayer] = []
var _pool_next := 0
var _music: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _birds: AudioStreamPlayer
var _bird_timer := 2.0
var _wind_target_db := -60.0
var _wind_target_pitch := 1.0
## The music track wanted (a key of MUSIC; "" = none). Tracks crossfade when it changes.
var _music_wanted := ""
var _music_playing := ""
var _music_tween: Tween
var birds_enabled := true
var _tasks: Array[int] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	Settings.apply_volumes()
	for i in SFX_POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.volume_db = -6.0
	add_child(_music)
	_wind = AudioStreamPlayer.new()
	_wind.bus = "Ambience"
	_wind.volume_db = -60.0
	add_child(_wind)
	_birds = AudioStreamPlayer.new()
	_birds.bus = "Ambience"
	_birds.volume_db = -14.0
	add_child(_birds)
	_tasks.append(WorkerThreadPool.add_task(_synth_sfx, false, "synth sfx"))
	var stand_ins := {}   # synthesized track -> the tracks it stands in for
	for track in MUSIC:
		var file: String = track if ResourceLoader.exists(MUSIC_DIR % track) else MUSIC_ALIAS.get(track, track)
		if ResourceLoader.exists(MUSIC_DIR % file):
			var ogg: AudioStreamOggVorbis = load(MUSIC_DIR % file)
			ogg.loop = true
			_streams["music_" + track] = ogg
		else:
			stand_ins.get_or_add(MUSIC[track], []).append(track)
	if not stand_ins.is_empty():
		_tasks.append(WorkerThreadPool.add_task(_synth_music.bind(stand_ins), false, "synth music"))


func _exit_tree() -> void:
	# Let the synth threads finish before the autoload is freed (e.g. quitting on the loading screen).
	for t in _tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	_tasks.clear()


func _make_buses() -> void:
	for bus_name in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	# A gentle reverb on SFX makes the chimes feel airy.
	var sfx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.45
		rv.wet = 0.12
		rv.dry = 1.0
		AudioServer.add_bus_effect(sfx, rv)


func _process(delta: float) -> void:
	var k := 1.0 - exp(-4.0 * delta)
	_wind.volume_db = lerpf(_wind.volume_db, _wind_target_db, k)
	_wind.pitch_scale = lerpf(_wind.pitch_scale, _wind_target_pitch, k)
	if birds_enabled and _streams.has("birds"):
		_bird_timer -= delta
		if _bird_timer <= 0.0:
			_bird_timer = randf_range(1.5, 4.5)
			var variants: Array = _streams["birds"]
			_birds.stream = variants[randi() % variants.size()]
			_birds.pitch_scale = randf_range(0.9, 1.15)
			_birds.volume_db = randf_range(-18.0, -11.0)
			_birds.play()


## Plays a one-shot sound effect by name.
func play(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	if not _streams.has(sound):
		return
	var p := _pool[_pool_next]
	_pool_next = (_pool_next + 1) % _pool.size()
	p.stream = _streams[sound]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


## A sound by name, for players of its own (null until it has been made).
func stream(sound: String) -> AudioStream:
	return _streams.get(sound) as AudioStream


## Wind follows the plane speed. Pass active=false to fade it out.
func set_wind(speed: float, active: bool) -> void:
	if not active:
		_wind_target_db = -50.0
		_wind_target_pitch = 0.8
		return
	var t := clampf((speed - 3.0) / 18.0, 0.0, 1.0)
	_wind_target_db = lerpf(-24.0, -5.0, t)
	_wind_target_pitch = lerpf(0.7, 1.65, t)


func play_music(track := "menu") -> void:
	_music_wanted = track
	var key := "music_" + track
	if not _streams.has(key):
		# Not synthesized yet: keep what's playing; it starts when ready (_on_synth_done).
		return
	if _music_playing == track and _music.playing:
		return
	if _music_tween:
		_music_tween.kill()
	if not _music.playing:
		_start_track(track)
		return
	# Crossfade: fade the old track out, then the new one in.
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", -40.0, 0.7)
	_music_tween.tween_callback(_start_track.bind(track))


func _start_track(track: String) -> void:
	_music.stream = _streams["music_" + track]
	_music.volume_db = -40.0
	_music.play()
	_music_playing = track
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", -6.0, 0.9)


func stop_music() -> void:
	_music_wanted = ""
	_music_playing = ""
	_music.stop()


func _on_synth_done(result: Dictionary) -> void:
	for k in result:
		_streams[k] = result[k]
	if result.has("wind") and not _wind.playing:
		_wind.stream = result["wind"]
		_wind.play()
	if _music_wanted != "" and result.has("music_" + _music_wanted):
		play_music(_music_wanted)


# --- Synthesis (runs on worker threads) -------------------------------------

func _synth_sfx() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var out := {}
	out["throw"] = _wav(_whoosh(rng, 0.55, 0.05, 0.45, 0.9))
	out["gust"] = _wav(_whoosh(rng, 0.7, 0.08, 0.6, 0.8))
	out["updraft"] = _wav(_whoosh(rng, 1.1, 0.03, 0.22, 0.6))
	out["star"] = _wav(_mix([_bell([1318.5, 1975.5], 0.7, 5.0, 0.35), _delay(_bell([1975.5, 2637.0], 0.6, 6.0, 0.25), 0.07)]))
	out["ring"] = _wav(_mix([
		_bell([784.0, 1568.0], 0.5, 6.0, 0.3),
		_delay(_bell([987.8, 1975.5], 0.5, 6.0, 0.28), 0.07),
		_delay(_bell([1174.7, 2349.3], 0.6, 5.0, 0.28), 0.14),
	]))
	out["bonus"] = _wav(_mix([
		_bell([784.0], 0.9, 3.0, 0.3), _delay(_bell([987.8], 0.9, 3.0, 0.3), 0.08),
		_delay(_bell([1174.7], 0.9, 3.0, 0.3), 0.16), _delay(_bell([1568.0, 3136.0], 1.2, 2.5, 0.32), 0.24),
	]))
	out["stall"] = _wav(_mix([_beep(523.0, 0.1), _delay(_beep(523.0, 0.1), 0.17)]))
	out["rising"] = _wav(_rising())
	out["crumple"] = _wav(_crumple(rng))
	out["splash"] = _wav(_splash(rng))
	out["land"] = _wav(_chord([392.0, 493.9, 587.3, 784.0], 2.2))
	out["click"] = _wav(_bell([1760.0], 0.08, 40.0, 0.18))
	out["tick"] = _wav(_mix([_bell([2093.0, 4186.0], 0.14, 28.0, 0.16), _delay(_bell([3136.0], 0.1, 34.0, 0.08), 0.03)]))
	out["roll"] = _wav(_whoosh(rng, 0.45, 0.1, 0.5, 0.55))
	out["ruffle"] = _wav(_ruffle(rng))
	out["wind"] = _wav(_wind_loop(rng), true)
	out["swish"] = _wav(_whoosh(rng, 0.38, 0.12, 0.7, 1.0))
	# The Toy Factory's machines (played in 3D by MachineSounds).
	out["slam"] = _wav(_slam(rng))
	out["clang"] = _wav(_mix([_bell([186.0, 431.0, 742.0, 1187.0, 1733.0], 0.8, 7.0, 0.3), _thud(rng, 150.0, 70.0, 0.25, 0.5)]))
	out["thud"] = _wav(_thud(rng, 120.0, 48.0, 0.4, 0.9))
	out["tock"] = _wav(_mix([_bell([620.0, 1490.0, 2310.0], 0.12, 42.0, 0.5), _thud(rng, 260.0, 150.0, 0.08, 0.35)]))
	out["servo"] = _wav(_servo())
	out["hum"] = _wav(_hum(), true)
	out["belt"] = _wav(_belt_loop(rng), true)
	out["fan"] = _wav(_fan_loop(rng), true)
	var birds := []
	for i in 4:
		birds.append(_wav(_bird(rng)))
	out["birds"] = birds
	call_deferred("_on_synth_done", out)


func _synth_music(stand_ins: Dictionary) -> void:
	for synth in stand_ins:
		var w := _wav(_music_loop(MUSIC_TRACKS[synth]), true, MUSIC_RATE)
		var done := {}
		for track in stand_ins[synth]:
			done["music_" + track] = w
		call_deferred("_on_synth_done", done)


## The three tracks: tempo, two 4-chord sections (A then B, each played twice), the melody scale,
## voices and feel. Chords: [3 pad notes, bass].
const MUSIC_TRACKS := {
	# Warm and easy (the menu, Linden Lane, Seaside Harbour): G, Em, C, D / C, G, Am, D.
	"day": {"bpm": 84.0, "seed": 20261013, "swing": 0.0, "rest": 0.32, "pad": 0.075, "mel": 0.09, "bell": 0.0, "walk": false,
		"a": [[196.0, 246.9, 293.7, 98.0], [164.8, 196.0, 246.9, 82.4], [196.0, 261.6, 329.6, 65.4], [220.0, 293.7, 370.0, 73.4]],
		"b": [[196.0, 261.6, 329.6, 65.4], [196.0, 246.9, 293.7, 98.0], [220.0, 261.6, 329.6, 55.0], [220.0, 293.7, 370.0, 73.4]],
		"scale": [392.0, 440.0, 493.9, 587.3, 659.3, 784.0]},
	# Bouncy and a little jazzy (City Rooftops): Cmaj7, Am7, Dm7, G7 / Fmaj7, Em7, Dm7, G7, walking bass.
	"city": {"bpm": 100.0, "seed": 777, "swing": 0.18, "rest": 0.38, "pad": 0.06, "mel": 0.085, "bell": 0.0, "walk": true,
		"a": [[246.9, 329.6, 392.0, 65.4], [261.6, 329.6, 392.0, 55.0], [261.6, 349.2, 440.0, 73.4], [246.9, 349.2, 392.0, 98.0]],
		"b": [[261.6, 329.6, 440.0, 87.3], [246.9, 293.7, 392.0, 82.4], [261.6, 349.2, 440.0, 73.4], [246.9, 349.2, 392.0, 98.0]],
		"scale": [523.3, 587.3, 659.3, 784.0, 880.0, 1046.5]},
	# Slow, soft and starry (Lantern Night, Night Lights): Am, F, C, G / Dm, Am, F, E, bell-like melody.
	"night": {"bpm": 64.0, "seed": 4242, "swing": 0.0, "rest": 0.5, "pad": 0.07, "mel": 0.0, "bell": 0.075, "walk": false,
		"a": [[220.0, 261.6, 329.6, 55.0], [174.6, 220.0, 261.6, 87.3], [196.0, 261.6, 329.6, 65.4], [196.0, 246.9, 293.7, 98.0]],
		"b": [[220.0, 293.7, 349.2, 73.4], [220.0, 261.6, 329.6, 55.0], [174.6, 220.0, 261.6, 87.3], [207.7, 246.9, 329.6, 82.4]],
		"scale": [440.0, 523.3, 587.3, 659.3, 784.0, 880.0]},
}


func _wav(samples: PackedFloat32Array, loop := false, rate := RATE) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


func _buf(seconds: float, rate := RATE) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * rate))
	return b


func _mix(parts: Array) -> PackedFloat32Array:
	var n := 0
	for p in parts:
		n = maxi(n, p.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for p in parts:
		for i in p.size():
			out[i] += p[i]
	return out


func _delay(s: PackedFloat32Array, seconds: float) -> PackedFloat32Array:
	var pad := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(s.size() + pad)
	for i in s.size():
		out[i + pad] = s[i]
	return out


func _whoosh(rng: RandomNumberGenerator, dur: float, a0: float, a1: float, amp: float) -> PackedFloat32Array:
	var out := _buf(dur)
	var n := out.size()
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / n
		var a := lerpf(a0, a1, sin(t * PI))
		lp += (rng.randf_range(-1.0, 1.0) - lp) * a
		lp2 += (lp - lp2) * a * 0.35
		var env := pow(sin(PI * pow(t, 0.7)), 1.6)
		out[i] = (lp - lp2 * 0.7) * env * amp * 2.2
	return out


## Paper shivering in the wind: soft noise fluttering quickly, then slower and fading.
func _ruffle(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _buf(0.95)
	var n := out.size()
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.32
		lp2 += (lp - lp2) * 0.07
		ph += TAU * lerpf(21.0, 9.0, t) * 0.95 / n
		var beat := pow(0.5 + 0.5 * sin(ph), 1.8)
		out[i] = (lp - lp2) * (0.2 + 0.8 * beat) * smoothstep(0.0, 0.1, t) * pow(1.0 - t, 1.7) * 0.75
	return out


func _bell(freqs: Array, dur: float, decay: float, amp: float) -> PackedFloat32Array:
	var out := _buf(dur)
	for i in out.size():
		var t := float(i) / RATE
		var env := minf(1.0, t * 300.0) * exp(-decay * t)
		var v := 0.0
		for j in freqs.size():
			v += sin(TAU * freqs[j] * t) / (1.0 + j * 1.5)
		out[i] = v * env * amp
	return out


func _beep(f: float, dur: float) -> PackedFloat32Array:
	var out := _buf(dur)
	var n := out.size()
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t * 200.0) * minf(1.0, (dur - t) * 120.0)
		var ph := TAU * f * t
		out[i] = (sin(ph) + 0.33 * sin(3.0 * ph) + 0.2 * sin(5.0 * ph)) * env * 0.22
	return out


func _rising() -> PackedFloat32Array:
	var dur := 1.1
	var out := _buf(dur)
	var ph1 := 0.0
	var ph2 := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var f := lerpf(440.0, 660.0, smoothstep(0.0, 0.8, t))
		ph1 += TAU * f / RATE
		ph2 += TAU * f * 1.5 / RATE
		var env := smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.6, dur, t))
		var trem := 0.8 + 0.2 * sin(TAU * 7.0 * t)
		out[i] = (sin(ph1) * 0.6 + sin(ph2) * 0.25) * env * trem * 0.28
	return out


func _crumple(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var dur := 0.75
	var out := _buf(dur)
	var lp := 0.0
	var burst := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var density := 0.012 * (1.0 - t / dur) + 0.002
		if rng.randf() < density:
			burst = rng.randf_range(0.4, 1.0)
		burst *= 0.993
		var x := rng.randf_range(-1.0, 1.0)
		lp += (x - lp) * 0.25
		out[i] = (x - lp) * burst * 0.75 * (1.0 - t / dur)
	return out


func _splash(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var dur := 1.2
	var out := _buf(dur)
	var lp := 0.0
	var bub_f := 0.0
	var bub_t := 1.0
	var ph := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var a := lerpf(0.6, 0.08, minf(1.0, t * 2.0))
		lp += (rng.randf_range(-1.0, 1.0) - lp) * a
		var env := minf(1.0, t * 80.0) * exp(-3.5 * t)
		var v := lp * env * 0.9
		if t > 0.15 and rng.randf() < 0.0009:
			bub_f = rng.randf_range(500.0, 1100.0)
			bub_t = 0.0
		if bub_t < 0.08:
			ph += TAU * bub_f * (1.0 + bub_t * 8.0) / RATE
			v += sin(ph) * (1.0 - bub_t / 0.08) * 0.15
			bub_t += 1.0 / RATE
		out[i] = v
	return out


## A falling low note with a puff of noise: something heavy coming down.
func _thud(rng: RandomNumberGenerator, f0: float, f1: float, dur: float, amp: float) -> PackedFloat32Array:
	var out := _buf(dur)
	var ph := 0.0
	var lp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var k := t / dur
		ph += TAU * lerpf(f0, f1, sqrt(k)) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.2
		out[i] = (sin(ph) * exp(-5.0 * k) + lp * exp(-14.0 * k) * 0.9) * minf(1.0, t * 500.0) * (1.0 - k) * amp
	return out


## A stamping press: a deep boom, a metal ring and a hiss of steam.
func _slam(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var steam := _buf(0.7)
	var lp := 0.0
	for i in steam.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lp += (x - lp) * 0.35
		steam[i] = (x - lp) * 0.2 * smoothstep(0.0, 0.06, t) * exp(-6.0 * t)
	return _mix([_thud(rng, 110.0, 36.0, 0.55, 1.0), _bell([143.0, 337.0, 561.0, 913.0], 0.6, 9.0, 0.2), _delay(steam, 0.12)])


## A robot arm's motor: a little rising and falling whine.
func _servo() -> PackedFloat32Array:
	var out := _buf(0.55)
	var ph := 0.0
	for i in out.size():
		var k := float(i) / out.size()
		ph += (260.0 + 240.0 * sin(PI * pow(k, 0.8))) / RATE
		var saw := 2.0 * fposmod(ph, 1.0) - 1.0
		out[i] = (saw * 0.35 + sin(TAU * ph * 2.0) * 0.4) * pow(sin(PI * k), 0.7) * 0.75
	return out


## A laser gate: a steady electric buzz (whole cycles in one second, so it loops cleanly).
func _hum() -> PackedFloat32Array:
	var out := _buf(1.0)
	for i in out.size():
		var t := float(i) / RATE
		var v := 0.0
		for h in [1, 2, 3, 5, 7]:
			v += sin(TAU * 110.0 * h * t) / h
		v += 0.35 * sin(TAU * 1320.0 * t) * (0.6 + 0.4 * sin(TAU * 9.0 * t)) * 0.5
		out[i] = v * 0.2
	return out


## A conveyor belt: a low rumble with rollers clicking past.
func _belt_loop(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var raw := _buf(2.4)
	var lp := 0.0
	var ck := 0.0
	var every := int(RATE / 6.0)
	for i in raw.size():
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.05
		if i % every == 0:
			ck = 1.0
		ck *= 0.996
		raw[i] = lp * 1.6 + sin(TAU * 840.0 * i / RATE) * ck * ck * 0.14
	return _loopify(raw, 0.4)


## A big fan: air chopped by its blades.
func _fan_loop(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var raw := _buf(2.4)
	var lp := 0.0
	var lp2 := 0.0
	for i in raw.size():
		var chop := 0.35 + 0.65 * pow(0.5 + 0.5 * sin(TAU * 5.0 * i / RATE), 2.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.16
		lp2 += (lp - lp2) * 0.02
		raw[i] = (lp - lp2) * chop * 1.7
	return _loopify(raw, 0.4)


## Blends the end of a sound into its start, so it can loop without a click.
func _loopify(raw: PackedFloat32Array, fade_s: float) -> PackedFloat32Array:
	var fade := int(fade_s * RATE)
	var n := raw.size() - fade
	var out := raw.slice(0, n)
	for i in fade:
		var k := float(i) / fade
		out[i] = raw[i] * k + raw[n + i] * (1.0 - k)
	return out


func _chord(freqs: Array, dur: float) -> PackedFloat32Array:
	var out := _buf(dur)
	for i in out.size():
		var t := float(i) / RATE
		var v := 0.0
		for j in freqs.size():
			var tj := t - j * 0.06
			if tj <= 0.0:
				continue
			var ph := fposmod(freqs[j] * tj, 1.0)
			var tri := 4.0 * absf(ph - 0.5) - 1.0
			v += (tri * 0.7 + sin(TAU * freqs[j] * tj) * 0.3) * minf(1.0, tj * 60.0) * exp(-1.6 * tj)
		out[i] = v * 0.16
	return out


func _bird(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var syllables := rng.randi_range(2, 5)
	var parts := []
	var start := 0.0
	var base := rng.randf_range(2600.0, 3800.0)
	for s in syllables:
		var dur := rng.randf_range(0.05, 0.12)
		var sweep := rng.randf_range(-900.0, 1400.0)
		var buf := _buf(dur)
		var ph := 0.0
		for i in buf.size():
			var t := float(i) / RATE
			var f := base + sweep * (t / dur) + 250.0 * sin(TAU * 38.0 * t)
			ph += TAU * f / RATE
			buf[i] = sin(ph) * sin(PI * t / dur) * 0.22
		parts.append(_delay(buf, start))
		start += dur + rng.randf_range(0.02, 0.09)
	return _mix(parts)


func _wind_loop(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var dur := 3.0
	var fade := int(0.4 * RATE)
	var raw := _buf(dur + 0.4)
	var lp := 0.0
	var lp2 := 0.0
	for i in raw.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.08
		lp2 += (lp - lp2) * 0.05
		raw[i] = (lp * 0.6 + lp2 * 1.4) * (0.8 + 0.2 * sin(TAU * 0.67 * t)) * 1.4
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = raw[i]
	# Crossfade the tail into the head so the loop is seamless.
	for i in fade:
		var w := float(i) / fade
		out[i] = raw[n + i] * (1.0 - w) + raw[i] * w
	return out


## A looping track: sections A, A, B, B of 4 chords (a bar each). Soft triangle-wave pads, a
## plucked bass (or a walking bass), and a melody on a seeded walk over the scale: plucked
## notes, or long ringing bells for the night track.
func _music_loop(m: Dictionary) -> PackedFloat32Array:
	var bpm: float = m.bpm
	var beat := 60.0 / bpm
	var chord_len := beat * 4.0
	var chords: Array = m.a + m.a + m.b + m.b
	var scale: Array = m.scale
	var total := chord_len * chords.size()
	var n := int(total * MUSIC_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(m.seed)
	var bells: bool = float(m.bell) > 0.0
	var step := beat * (1.0 if bells else 0.5)
	var mel_notes := []
	var idx := 2
	var count := int(total / step)
	for k in count:
		if rng.randf() < float(m.rest) or k % 16 == 15:
			mel_notes.append(0.0)
		else:
			idx = clampi(idx + rng.randi_range(-2, 2), 0, scale.size() - 1)
			mel_notes.append(scale[idx])
	var swing: float = m.swing
	var walk: bool = m.walk
	for i in n:
		var t := float(i) / MUSIC_RATE
		var ci := int(t / chord_len) % chords.size()
		var ct := fmod(t, chord_len)
		var cenv := smoothstep(0.0, 0.35, ct) * (1.0 - smoothstep(chord_len - 0.45, chord_len, ct))
		var c: Array = chords[ci]
		var v := 0.0
		for j in 3:
			var ph := fposmod(c[j] * t, 1.0)
			v += (4.0 * absf(ph - 0.5) - 1.0) * float(m.pad)
		v *= cenv
		if walk:
			# Walking bass: a note on every beat, root, third, fifth, sixth.
			var bk := int(ct / beat)
			var bt2 := fmod(ct, beat)
			var bf: float = c[3] * [1.0, 1.26, 1.5, 1.68][bk % 4]
			v += sin(TAU * bf * t) * exp(-3.5 * bt2) * 0.15
		else:
			# Soft plucked bass on beats 1 and 3.
			var bt := fmod(ct, beat * 2.0)
			v += sin(TAU * c[3] * t) * exp(-2.2 * bt) * 0.16 * cenv
		# Melody (swung eighths for the city track).
		var ts := t
		if swing > 0.0:
			var pair := fmod(t, step * 2.0)
			ts = t - (swing * step if pair > step * (1.0 + swing) else 0.0)
		var mk := int(ts / step)
		var mf: float = mel_notes[mk % mel_notes.size()]
		if mf > 0.0:
			var mt := fmod(ts, step)
			if bells:
				var e := minf(1.0, mt * 60.0) * exp(-1.6 * mt)
				v += (sin(TAU * mf * t) + 0.35 * sin(TAU * mf * 2.0 * t) + 0.15 * sin(TAU * mf * 3.01 * t)) * e * float(m.bell)
			else:
				var mph := fposmod(mf * t, 1.0)
				var mtri := 4.0 * absf(mph - 0.5) - 1.0
				v += mtri * minf(1.0, mt * 80.0) * exp(-3.2 * mt) * float(m.mel)
		out[i] = v
	return out
