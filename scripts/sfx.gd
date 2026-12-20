extends Node
## Sound effects, synthesized in code at startup (no audio files needed),
## plus a pool of 3D players. Autoloaded as "Sfx".
##   Sfx.play("pistol", position)            one-shot in the world
##   Sfx.play_ui("cash")                     one-shot, not positional
##   Sfx.loop(node, "engine")                looping sound attached to a node

const RATE := 22050
const MAX_VOICES := 40

var streams := {}
var _pool: Array = []
var _ui: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1218
	streams["pistol"] = _wav(_shot(0.5, 1100.0, 20.0))
	streams["rifle"] = _wav(_shot(0.32, 1700.0, 28.0))
	streams["cop_shot"] = _wav(_shot(0.45, 900.0, 22.0))
	# The team guns
	streams["glock"] = _wav(_shot(0.42, 1500.0, 24.0))
	streams["ar15"] = _wav(_shot(0.4, 2300.0, 22.0, 1.25))
	streams["shotgun"] = _wav(_shotgun(0.9, 950.0, 8.0, 80.0))
	streams["sawnoff"] = _wav(_shotgun(1.0, 800.0, 6.5, 66.0))
	streams["pump"] = _wav(_clicks([[0.0, 1800.0, 900.0], [0.16, 2600.0, 1300.0]], 0.3), false, 0.6)
	streams["reload"] = _wav(_clicks([[0.0, 3000.0, 1500.0], [0.3, 900.0, 300.0], [0.48, 900.0, 320.0], [0.82, 2400.0, 1100.0]], 0.95), false, 0.6)
	streams["rocket"] = _wav(_whoosh(0.8, 1.0))
	streams["explosion"] = _wav(_boom(2.4))
	for i in 4:
		streams["step%d" % i] = _wav(_step(), false, 0.55)
	streams["impact"] = _wav(_tick(0.07, 2200.0), false, 0.5)
	streams["click"] = _wav(_tick(0.035, 5000.0), false, 0.5)
	streams["crash"] = _wav(_crash(0.8))
	streams["clang"] = _wav(_clang(), false, 0.8)
	streams["door"] = _wav(_thunk(), false, 0.7)
	streams["cash"] = _wav(_chime(), false, 0.6)
	streams["throw"] = _wav(_whoosh(0.35, 1.8), false, 0.5)
	# The story: punches, handcuffs, the police radio
	streams["punch"] = _wav(_punch(), false, 0.75)
	streams["cuffs"] = _wav(_clicks([[0.0, 4200.0, 2200.0], [0.09, 3600.0, 1900.0], [0.17, 4400.0, 2300.0], [0.42, 3900.0, 2000.0], [0.5, 4300.0, 2200.0]], 0.7), false, 0.6)
	streams["radio"] = _wav(_radio(), false, 0.6)
	# Car alarms, the interrogation room's speaker, picking a lock
	streams["car_alarm"] = _wav(_car_alarm(), true, 0.5)
	streams["boombox"] = _wav(_boombox(), true, 0.8)
	streams["pick"] = _wav(_clicks([[0.0, 5200.0, 3000.0], [0.05, 4600.0, 2600.0]], 0.12), false, 0.5)
	# Engines: each recorded at a low and a high rpm; cars fade between the two
	# and pitch them to the current rpm (see car.gd _engine_mix)
	streams["eng_car_lo"] = _wav(_engine_fire(1500.0, 4, 10, [[115.0, 50.0, 1.0], [265.0, 90.0, 0.75], [640.0, 200.0, 0.3]], 0.35, 1600.0, 0.08, 1.3), true, 0.8)
	streams["eng_car_hi"] = _wav(_engine_fire(4500.0, 4, 30, [[130.0, 60.0, 1.0], [320.0, 110.0, 0.7], [900.0, 280.0, 0.3]], 0.35, 2200.0, 0.06, 1.3), true, 0.8)
	# Big V8: low exhaust resonances, lumpy firing, not much hiss
	streams["eng_sport_lo"] = _wav(_engine_fire(1500.0, 8, 10, [[48.0, 20.0, 1.0], [105.0, 36.0, 0.85], [260.0, 95.0, 0.25]], 0.22, 1100.0, 0.42, 1.9), true, 0.9)
	streams["eng_sport_hi"] = _wav(_engine_fire(5000.0, 8, 32, [[80.0, 36.0, 1.0], [190.0, 70.0, 0.8], [470.0, 170.0, 0.3]], 0.16, 1300.0, 0.28, 1.5), true, 0.9)
	streams["prop"] = _wav(_prop(), true, 0.8)
	streams["pop"] = _wav(_pop(), false, 0.8)
	streams["starter"] = _wav(_starter(4, 240.0), false, 0.7)
	streams["starter_sport"] = _wav(_starter(8, 200.0), false, 0.8)
	streams["siren"] = _wav(_siren(), true, 0.6)
	streams["skid"] = _wav(_skid(), true, 0.5)
	streams["alarm"] = _wav(_alarm(), true, 0.45)
	# Buildings giving way
	streams["creak"] = _wav(_creak(), false, 0.8)
	streams["collapse"] = _wav(_collapse(), false, 0.95)
	# Fighter jet
	streams["jet"] = _wav(_jet(), true, 0.75)
	streams["afterburner"] = _wav(_afterburner(), true, 0.85)
	streams["cannon_shot"] = _wav(_cannon_shot(), false, 0.8)
	# Tank: a big diesel, clanking tracks and the main gun
	streams["tank_engine"] = _wav(_engine_fire(1000.0, 6, 8, [[52.0, 22.0, 1.0], [125.0, 45.0, 0.8], [430.0, 160.0, 0.35]], 0.55, 1900.0, 0.18, 2.2), true, 0.85)
	streams["tracks"] = _wav(_tracks(), true, 0.6)
	streams["tank_gun"] = _wav(_tank_gun(), false, 0.98)
	# Helicopter rotor, rain on the city, the vault drill
	streams["rotor"] = _wav(_rotor(), true, 0.85)
	streams["rain"] = _wav(_rain(), true, 0.5)
	streams["drill"] = _wav(_drill(), true, 0.6)


# ---------------------------------------------------------------- playback

func play(sound: String, pos: Vector3, vol := 0.0, pitch := 1.0, size := 10.0) -> void:
	if sound == "step":
		sound = "step%d" % _rng.randi_range(0, 3)
	if not streams.has(sound) or Game.world == null:
		return
	var p := _free_player()
	if p == null:
		return
	p.stream = streams[sound]
	p.global_position = pos
	p.volume_db = vol
	p.pitch_scale = pitch * _rng.randf_range(0.94, 1.06)
	p.unit_size = size
	p.max_distance = size * 30.0
	p.play()


func play_ui(sound: String, vol := 0.0, pitch := 1.0) -> void:
	if not streams.has(sound):
		return
	var p: AudioStreamPlayer = null
	for u in _ui:
		if not u.playing:
			p = u
			break
	if p == null:
		if _ui.size() >= 8:
			return
		p = AudioStreamPlayer.new()
		add_child(p)
		_ui.append(p)
	p.stream = streams[sound]
	p.volume_db = vol
	p.pitch_scale = pitch
	p.play()


## A looping sound that follows `parent`. Adjust its volume_db / pitch_scale each frame.
## Pass start = false for a sound you will start yourself with play().
func loop(parent: Node3D, sound: String, vol := 0.0, size := 6.0, start := true) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = streams[sound]
	p.volume_db = vol
	p.unit_size = size
	p.max_distance = size * 25.0
	p.autoplay = start
	parent.add_child(p)
	return p


func _free_player() -> AudioStreamPlayer3D:
	var alive: Array = []
	var found: AudioStreamPlayer3D = null
	for p in _pool:
		if not is_instance_valid(p):
			continue
		alive.append(p)
		if found == null and not p.playing:
			found = p
	_pool = alive
	if found:
		return found
	if _pool.size() >= MAX_VOICES:
		return null
	var n := AudioStreamPlayer3D.new()
	Game.world.add_child(n)
	_pool.append(n)
	return n


# ---------------------------------------------------------------- synthesis helpers

func _wav(s: PackedFloat32Array, looped := false, peak := 0.95) -> AudioStreamWAV:
	var m := 0.0001
	for v in s:
		m = maxf(m, absf(v))
	var k := peak / m
	var data := PackedByteArray()
	data.resize(s.size() * 2)
	for i in s.size():
		data.encode_s16(i * 2, int(clampf(s[i] * k, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if looped:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = s.size()
	return w


## Low-pass a looping buffer so the end runs smoothly back into the start.
func _loop_lp(raw: PackedFloat32Array, cutoff: float) -> PackedFloat32Array:
	var out := raw.duplicate()
	var a := _a(cutoff)
	var y := 0.0
	for pass_i in 2:
		for i in raw.size():
			y += a * (raw[i] - y)
			if pass_i == 1:
				out[i] = y
	return out


func _noise(secs: float) -> PackedFloat32Array:
	var s := _buf(secs)
	for i in s.size():
		s[i] = _rng.randf_range(-1.0, 1.0)
	return s


func _buf(secs: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	return b


func _a(cutoff: float) -> float:
	return 1.0 - exp(-TAU * cutoff / RATE)


## Short slap-back echo so shots sound like they bounce off buildings.
func _echo(s: PackedFloat32Array, delay: float, gain: float) -> PackedFloat32Array:
	var d := int(delay * RATE)
	var out := s.duplicate()
	for i in range(d, s.size()):
		out[i] += s[i - d] * gain
	return out


func _shot(secs: float, bright: float, decay: float, crack_amt := 0.7) -> PackedFloat32Array:
	var s := _buf(secs)
	var lp := 0.0
	var ph := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		lp += _a(bright * exp(-t * 7.0) + 120.0) * (n - lp)
		var crack := n * exp(-t * 350.0)
		ph += TAU * (150.0 * exp(-t * 14.0) + 42.0) / RATE
		var thump := sin(ph) * exp(-t * 16.0)
		s[i] = tanh((lp * exp(-t * decay) * 2.6 + crack * crack_amt + thump) * 1.6)
	return _echo(_echo(s, 0.07, 0.28), 0.16, 0.14)


## A shotgun: a big, deep blast with a long tail.
func _shotgun(secs: float, bright: float, decay: float, thump_hz: float) -> PackedFloat32Array:
	var s := _buf(secs)
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		lp += _a(bright * exp(-t * 5.0) + 90.0) * (n - lp)
		lp2 += _a(260.0) * (n - lp2)
		var crack := n * exp(-t * 260.0)
		ph += TAU * (thump_hz * 2.2 * exp(-t * 10.0) + thump_hz) / RATE
		var thump := sin(ph) * exp(-t * 9.0)
		s[i] = tanh((lp * exp(-t * decay) * 3.2 + lp2 * 6.0 * exp(-t * 4.0) + crack * 0.8 + thump * 1.3) * 1.7)
	return _echo(_echo(s, 0.09, 0.3), 0.22, 0.18)


## Mechanical clicks and clacks: [start time, noise brightness, ring frequency] each.
func _clicks(events: Array, secs: float) -> PackedFloat32Array:
	var s := _buf(secs)
	for e in events:
		var lp := 0.0
		var i0 := int(e[0] * RATE)
		for i in range(i0, mini(s.size(), i0 + int(0.12 * RATE))):
			var t := float(i - i0) / RATE
			var n := _rng.randf_range(-1.0, 1.0)
			lp += _a(e[1]) * (n - lp)
			s[i] += lp * exp(-t * 90.0) * 1.6 + sin(TAU * e[2] * t) * exp(-t * 70.0) * 0.5
	for i in s.size():
		s[i] = tanh(s[i])
	return s


func _boom(secs: float) -> PackedFloat32Array:
	var s := _buf(secs)
	var brown := 0.0
	var lp := 0.0
	var ph := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		brown = (brown + 0.04 * n) / 1.02
		lp += _a(2600.0 * exp(-t * 3.5) + 90.0) * (n - lp)
		ph += TAU * (60.0 * exp(-t * 1.4) + 28.0) / RATE
		var env := (1.0 - exp(-t * 250.0)) * exp(-t * 2.0)
		s[i] = tanh((brown * 7.0 * env + lp * 1.4 * exp(-t * 4.5) + sin(ph) * exp(-t * 2.6) * 0.9) * 1.8)
	return _echo(s, 0.21, 0.25)


func _step() -> PackedFloat32Array:
	var s := _buf(0.13)
	var lp := 0.0
	var f := _rng.randf_range(80.0, 120.0)
	var cut := _rng.randf_range(500.0, 900.0)
	for i in s.size():
		var t := float(i) / RATE
		lp += _a(cut) * (_rng.randf_range(-1.0, 1.0) - lp)
		s[i] = lp * 3.0 * exp(-t * 42.0) + sin(TAU * f * t) * exp(-t * 38.0) * 0.5
	return s


func _tick(secs: float, cutoff: float) -> PackedFloat32Array:
	var s := _buf(secs)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		lp += _a(cutoff) * (n - lp)
		s[i] = (n - lp) * exp(-t * 70.0)
	return s


func _crash(secs: float) -> PackedFloat32Array:
	var s := _buf(secs)
	var lp := 0.0
	var freqs := [287.0, 515.0, 906.0, 1433.0, 2210.0]
	for i in s.size():
		var t := float(i) / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		lp += _a(3200.0 * exp(-t * 5.0) + 200.0) * (n - lp)
		var metal := 0.0
		for k in freqs.size():
			metal += sin(TAU * freqs[k] * t + k) * exp(-t * (6.0 + k * 3.0))
		s[i] = tanh(lp * 2.5 * exp(-t * 7.0) + metal * 0.25 + sin(TAU * 60.0 * t) * exp(-t * 20.0))
	return s


## A car hitting a metal lamp post: a hollow ring with a dull thump.
func _clang() -> PackedFloat32Array:
	var s := _buf(1.4)
	var modes := [[212.0, 1.0, 2.2], [583.0, 0.7, 3.0], [1140.0, 0.45, 4.5], [1887.0, 0.3, 6.0], [2810.0, 0.18, 9.0]]
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var ring := 0.0
		for m in modes:
			ring += sin(TAU * m[0] * t * (1.0 + 0.002 * sin(t * 9.0))) * m[1] * exp(-t * m[2])
		lp += _a(900.0) * (_rng.randf_range(-1.0, 1.0) - lp)
		var thump := sin(TAU * 70.0 * t) * exp(-t * 25.0)
		s[i] = tanh(ring * 0.45 + lp * 1.6 * exp(-t * 30.0) + thump * 0.8)
	return s


## A building groaning as it starts to lean: a low grinding moan with creaks.
func _creak() -> PackedFloat32Array:
	var s := _buf(2.2)
	var ph := 0.0
	var lp := 0.0
	var slip := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := 48.0 + 14.0 * sin(t * 2.1) + 6.0 * t
		ph += TAU * f / RATE
		var saw := 0.0
		for k in range(1, 7):
			saw += sin(ph * k) / k
		# Stick-slip: short scraping bursts
		if _rng.randf() < 14.0 / RATE:
			slip = 1.0
		slip *= 0.9993
		lp += _a(900.0) * (_rng.randf_range(-1.0, 1.0) - lp)
		var metal := sin(TAU * 310.0 * t) * 0.3 + sin(TAU * 517.0 * t) * 0.2
		var env := minf(t / 0.4, 1.0) * clampf((2.2 - t) / 0.6, 0.0, 1.0)
		s[i] = tanh((saw * 0.6 * (0.6 + 0.4 * slip) + lp * slip * 1.6 + metal * slip * 0.5) * env * 1.4)
	return s


## A building hitting the ground: a long rumble with rubble tumbling in it.
func _collapse() -> PackedFloat32Array:
	var s := _buf(3.6)
	var brown := 0.0
	var mid := 0.0
	var lump := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		brown = (brown + 0.05 * n) / 1.015
		mid += _a(700.0 + 900.0 * exp(-t * 2.0)) * (n - mid)
		if _rng.randf() < 30.0 / RATE:
			lump = _rng.randf_range(0.5, 1.0)
		lump *= 0.9985
		var env := (1.0 - exp(-t * 60.0)) * exp(-t * 0.85)
		s[i] = tanh((brown * 9.0 + mid * (0.5 + lump * 1.5) + sin(TAU * 34.0 * t) * exp(-t * 1.5) * 0.8) * env * 1.5)
	return s


## Jet engine: a roar, a hiss and the whine of the turbine blades.
func _jet() -> PackedFloat32Array:
	var w := _noise(1.0)
	var roar := _loop_lp(w, 650.0)
	var lo := _loop_lp(w, 2800.0)
	var s := _buf(1.0)
	for i in s.size():
		var t := float(i) / RATE
		var hiss := w[i] - lo[i]
		var whine := sin(TAU * 1800.0 * t) * 0.22 + sin(TAU * 2650.0 * t) * 0.1 + sin(TAU * 3700.0 * t + 0.4 * sin(TAU * 7.0 * t)) * 0.07
		s[i] = tanh(roar[i] * 2.6 + hiss * 0.3 + whine)
	return s


## Afterburner: a deep tearing roar that crackles.
func _afterburner() -> PackedFloat32Array:
	var w := _noise(1.0)
	var deep := _loop_lp(w, 220.0)
	var raw := _buf(1.0)
	for i in raw.size():
		raw[i] = _rng.randf_range(-1.0, 1.0) if _rng.randf() < 0.02 else 0.0
	var crackle := _loop_lp(raw, 1800.0)
	var s := _buf(1.0)
	for i in s.size():
		var t := float(i) / RATE
		s[i] = tanh(deep[i] * 5.0 + crackle[i] * 6.0 + sin(TAU * 38.0 * t) * 0.15)
	return s


## One round from the jet's cannon (they come twenty a second).
func _cannon_shot() -> PackedFloat32Array:
	var s := _buf(0.11)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		lp += _a(3000.0 * exp(-t * 25.0) + 300.0) * (n - lp)
		s[i] = tanh((lp * 2.0 + n * exp(-t * 400.0) * 0.6 + sin(TAU * 140.0 * t) * 0.8) * exp(-t * 32.0) * 1.8)
	return s


## Track links clanking over the wheels, ten a second (pitched with speed).
func _tracks() -> PackedFloat32Array:
	var s := _buf(1.0)
	var freqs := [640.0, 1130.0, 1870.0, 2900.0]
	var n := s.size()
	for k in 10:
		var start := int(k * n / 10.0 + _rng.randf_range(-300, 300))
		var amp := _rng.randf_range(0.6, 1.0)
		for j in int(0.09 * RATE):
			var t := float(j) / RATE
			var v := 0.0
			for q in freqs.size():
				v += sin(TAU * freqs[q] * t + q) * exp(-t * (40.0 + q * 25.0))
			v = v * 0.35 + sin(TAU * 90.0 * t) * exp(-t * 45.0) * 0.8 + _rng.randf_range(-1, 1) * exp(-t * 200.0) * 0.3
			var idx := (start + j + n) % n
			s[idx] += v * amp
	# Grinding underneath
	var g := _loop_lp(_noise(1.0), 400.0)
	for i in n:
		s[i] = tanh(s[i] + g[i] * 1.2)
	return s


## The tank's main gun: a sharp crack, a heavy boom and a long rolling echo.
func _tank_gun() -> PackedFloat32Array:
	var s := _buf(2.6)
	var lp := 0.0
	var brown := 0.0
	var ph := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		lp += _a(5000.0 * exp(-t * 18.0) + 150.0) * (n - lp)
		brown = (brown + 0.05 * n) / 1.02
		ph += TAU * (85.0 * exp(-t * 6.0) + 32.0) / RATE
		var env := (1.0 - exp(-t * 900.0))
		s[i] = tanh((n * exp(-t * 260.0) * 1.2 + lp * 2.2 * exp(-t * 9.0) + sin(ph) * exp(-t * 3.5) * 1.3 + brown * 6.0 * exp(-t * 1.6)) * env * 1.9)
	return _echo(_echo(s, 0.33, 0.3), 0.71, 0.18)


## A fist landing: a dull low thud with a slap on top.
func _punch() -> PackedFloat32Array:
	var s := _buf(0.18)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += _a(900.0) * (_rng.randf_range(-1.0, 1.0) - lp)
		s[i] = sin(TAU * 95.0 * t) * exp(-t * 35.0) * 1.2 + lp * 2.5 * exp(-t * 70.0)
	return s


## Police radio: a burst of static, two beeps, more static.
func _radio() -> PackedFloat32Array:
	var s := _buf(0.75)
	var bp := 0.0
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		lp += _a(3200.0) * (n - lp)
		var stat := 0.0
		if t < 0.12 or t > 0.58:
			stat = (lp - _a(600.0) * lp) * 0.35
		var beep := 0.0
		if t >= 0.16 and t < 0.27:
			beep = sin(TAU * 1250.0 * t)
		elif t >= 0.32 and t < 0.48:
			beep = sin(TAU * 1650.0 * t)
		s[i] = stat + beep * 0.45
	return s


func _thunk() -> PackedFloat32Array:
	var s := _buf(0.2)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += _a(450.0) * (_rng.randf_range(-1.0, 1.0) - lp)
		s[i] = sin(TAU * 72.0 * t) * exp(-t * 28.0) + lp * 2.0 * exp(-t * 45.0)
	return s


func _chime() -> PackedFloat32Array:
	var s := _buf(0.7)
	for i in s.size():
		var t := float(i) / RATE
		var ka := _rng.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.6
		var tc := maxf(t - 0.07, 0.0)
		var on := 1.0 if t >= 0.07 else 0.0
		var ching := (sin(TAU * 2093.0 * tc) + 0.7 * sin(TAU * 2637.0 * tc) + 0.5 * sin(TAU * 3136.0 * tc)) * exp(-tc * 5.0) * on
		s[i] = ka + ching * 0.5
	return s


func _whoosh(secs: float, pitch: float) -> PackedFloat32Array:
	var s := _buf(secs)
	var lo := 0.0
	var hi := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var x := t / secs
		var n := _rng.randf_range(-1.0, 1.0)
		var c := (300.0 + 2600.0 * sin(PI * x)) * pitch
		hi += _a(c) * (n - hi)
		lo += _a(c * 0.3) * (n - lo)
		s[i] = (hi - lo) * pow(sin(PI * x), 2.0)
	return s


## A running engine, built from its cylinder firings. Every firing is a pressure
## pulse that rings the exhaust (a few damped resonances: res = [freq, decay, gain])
## plus a burst of filtered noise. Cylinders differ a little in strength and timing
## (uneven), which gives a V8 its burble. A whole number of engine cycles is made
## and wrapped around, so the sound loops without a click.
func _engine_fire(rpm: float, cyl: int, cycles: int, res: Array, noise: float, bright: float, uneven: float, drive: float) -> PackedFloat32Array:
	var cycle := 120.0 / rpm                 # four-stroke: one cycle is two turns
	var n := int(roundf(cycles * cycle * RATE))
	var s := PackedFloat32Array()
	s.resize(n)
	var fires := cycles * cyl
	var interval := float(n) / fires
	# One pulse shape, reused for every firing
	var plen := int(0.032 * RATE)
	var shape := PackedFloat32Array()
	shape.resize(plen)
	for j in plen:
		var t := float(j) / RATE
		var v := 0.0
		for r in res:
			v += sin(TAU * r[0] * t) * exp(-t * r[1]) * r[2]
		shape[j] = v * (1.0 - exp(-t * 3000.0))
	var weight: Array = []
	var shift: Array = []
	for c in cyl:
		weight.append(1.0 + _rng.randf_range(-uneven, uneven))
		shift.append(_rng.randf_range(-uneven, uneven) * 0.25 * interval)
	var na := _a(bright)
	for k in fires:
		var start := int(k * interval + shift[k % cyl]) + n
		var amp: float = weight[k % cyl] * _rng.randf_range(0.9, 1.1)
		var lp := 0.0
		for j in plen:
			lp += na * (_rng.randf_range(-1.0, 1.0) - lp)
			var idx := (start + j) % n
			s[idx] += amp * (shape[j] + lp * noise * 3.0 * exp(-float(j) / RATE * 110.0))
	# Take out the low rumble offset (twice round, so the loop point matches) and saturate
	var hp := 0.0
	var ha := _a(35.0)
	for pass_i in 2:
		for i in n:
			hp += ha * (s[i] - hp)
			if pass_i == 1:
				s[i] = tanh((s[i] - hp) * drive)
	return s


## Propeller plane: a flat-four engine at 1200 rpm and the swish of two blades.
func _prop() -> PackedFloat32Array:
	var s := _engine_fire(1200.0, 4, 8, [[85.0, 35.0, 1.0], [205.0, 70.0, 0.5], [600.0, 200.0, 0.2]], 0.3, 1400.0, 0.1, 1.2)
	var n := s.size()
	var blade_f := 1200.0 / 60.0 * 2.0
	var lo := 0.0
	var hi := 0.0
	for i in n:
		var t := float(i) / RATE
		var nz := _rng.randf_range(-1.0, 1.0)
		hi += _a(1600.0) * (nz - hi)
		lo += _a(400.0) * (nz - lo)
		var chop := pow(absf(sin(PI * blade_f * t)), 6.0)
		s[i] = s[i] * 0.75 + (hi - lo) * (0.3 + 1.6 * chop)
	return s


## A helicopter: the blades thump past ten times a second over a turbine whine.
func _rotor() -> PackedFloat32Array:
	var w := _noise(1.0)
	var body := _loop_lp(w, 220.0)
	var mid := _loop_lp(w, 900.0)
	var s := _buf(1.0)
	for i in s.size():
		var t := float(i) / RATE
		var thump := pow(absf(sin(PI * 10.0 * t)), 10.0)
		var slap := pow(absf(sin(PI * 10.0 * t + 0.25)), 30.0)
		var whine := sin(TAU * 1450.0 * t) * 0.05 + sin(TAU * 2900.0 * t) * 0.025
		s[i] = tanh(body[i] * (0.4 + 5.0 * thump) + (mid[i] - body[i]) * (0.15 + 2.2 * slap) + whine)
	return s


## Rain: a soft, dark wash of falling water (mostly low and mid noise,
## swelling gently), thousands of tiny drops spattering (short bursts of
## noise, most of them faint) and now and then a fat drop with a little
## "plip". Four seconds long, so the loop doesn't give itself away.
func _rain() -> PackedFloat32Array:
	var secs := 4.0
	var w := _noise(secs)
	var body := _loop_lp(w, 2200.0)
	var low := _loop_lp(w, 320.0)
	var s := _buf(secs)
	var n := s.size()
	for i in n:
		var t := float(i) / RATE
		# slow swells that come round exactly once per loop, so it joins up
		var swell := 0.88 + 0.12 * sin(TAU * t / secs * 2.0) * sin(TAU * t / secs * 3.0 + 1.0)
		s[i] = ((body[i] - low[i]) * 0.5 + low[i] * 0.45) * swell
	var hiss := _loop_lp(w, 6000.0)
	for d in int(secs * 520.0):
		var at := _rng.randi_range(0, n - 100)
		var amp := pow(_rng.randf(), 3.0) * 0.55
		var length := _rng.randi_range(18, 80)
		var src := _rng.randi_range(0, n - 100)
		for k in length:
			s[at + k] += hiss[src + k] * amp * exp(-float(k) / (length * 0.3))
	for d in int(secs * 5.0):
		var at := _rng.randi_range(0, n - 700)
		var f0 := _rng.randf_range(900.0, 1700.0)
		var amp := _rng.randf_range(0.03, 0.08)
		var ph := 0.0
		for k in 600:
			var t := float(k) / RATE
			ph += TAU * f0 * (1.0 + t * 25.0) / RATE   # a bubble: the pitch slides up
			s[at + k] += sin(ph) * amp * exp(-t * 95.0)
	return s


## A heavy drill grinding into steel.
func _drill() -> PackedFloat32Array:
	var w := _noise(1.0)
	var hi := _loop_lp(w, 4000.0)
	var s := _buf(1.0)
	for i in s.size():
		var t := float(i) / RATE
		var motor := sin(TAU * 180.0 * t) * 0.5 + sin(TAU * 360.0 * t) * 0.3 + sin(TAU * 540.0 * t) * 0.15
		var grind := hi[i] * (0.6 + 0.4 * sin(TAU * 23.0 * t))
		s[i] = tanh(motor * 0.9 + grind * 1.4)
	return s


## Exhaust pop / backfire.
func _pop() -> PackedFloat32Array:
	var s := _buf(0.16)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += _a(2600.0 * exp(-t * 20.0) + 300.0) * (_rng.randf_range(-1.0, 1.0) - lp)
		s[i] = tanh((lp * 3.0 * exp(-t * 60.0) + sin(TAU * 75.0 * t) * exp(-t * 35.0) * 0.8) * 2.0)
	return s


## Starter motor cranking, then the engine catching and revving up for a moment.
func _starter(cyl: int, whine: float) -> PackedFloat32Array:
	var s := _buf(1.15)
	var crank_end := 0.6
	var lp := 0.0
	var fire_ph := 0.0
	var env := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var v := 0.0
		if t < crank_end + 0.05:
			var comp := 0.55 + 0.45 * sin(TAU * 7.5 * t)
			var f := whine * (0.8 + 0.2 * comp)
			v += (sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.0 * t) + 0.25 * sin(TAU * f * 3.0 * t)) * 0.35 * comp
			lp += _a(900.0) * (_rng.randf_range(-1.0, 1.0) - lp)
			v += lp * 0.6 * comp
			v *= clampf((crank_end + 0.05 - t) / 0.05, 0.0, 1.0)
		if t > crank_end:
			# Engine catches: firings speed up to a short rev, then settle
			var tc := t - crank_end
			var rpm := 700.0 + 1800.0 * sin(clampf(tc / 0.3, 0.0, 1.0) * PI * 0.5) * exp(-maxf(tc - 0.25, 0.0) * 4.0)
			fire_ph += rpm / 60.0 * (cyl / 2.0) / RATE
			if fire_ph >= 1.0:
				fire_ph -= 1.0
				env = 1.0
			env *= exp(-90.0 / RATE)
			v += sin(TAU * 90.0 * t) * env * 1.2 + _rng.randf_range(-1.0, 1.0) * env * 0.4
			v *= clampf(1.0 - (t - 0.95) / 0.2, 0.0, 1.0)
		s[i] = tanh(v * 1.4)
	return s


func _siren() -> PackedFloat32Array:
	var s := _buf(1.2)
	var half := s.size() / 2
	for i in s.size():
		var tl := float(i % half) / RATE
		var f := 650.0 if i < half else 850.0
		var x := TAU * f * tl
		s[i] = sin(x) + 0.25 * sin(3.0 * x)
	return s


func _skid() -> PackedFloat32Array:
	var s := _buf(0.6)
	var lo := 0.0
	var hi := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		var c := 1500.0 + 400.0 * sin(TAU * 5.0 * t)
		hi += _a(c) * (n - hi)
		lo += _a(c * 0.6) * (n - lo)
		s[i] = (hi - lo) + 0.3 * sin(TAU * 1250.0 * t)
	return s


func _alarm() -> PackedFloat32Array:
	var s := _buf(0.5)
	for i in s.size():
		var t := float(i) / RATE
		var gate := 1.0 if sin(TAU * 16.0 * t) > 0.0 else 0.25
		s[i] = (sin(TAU * 1800.0 * t) + 0.6 * sin(TAU * 2450.0 * t)) * gate
	return s


## A car alarm: a whooping tone that sweeps up and down, then honks.
func _car_alarm() -> PackedFloat32Array:
	var s := _buf(2.0)
	var ph := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := 0.0
		var a := 0.0
		if t < 1.2:
			f = 900.0 + 700.0 * absf(fmod(t * 5.0, 2.0) - 1.0)
			a = 0.8
		else:
			f = 420.0
			a = 1.0 if fmod(t - 1.2, 0.4) < 0.25 else 0.0
		ph += TAU * f / RATE
		s[i] = (sin(ph) + 0.4 * sin(ph * 2.0) + (0.3 * signf(sin(ph)) if t >= 1.2 else 0.0)) * a
	return s


## Two bars of loud, cheap dance music: kick, bass, hi-hat and a buzzy lead.
func _boombox() -> PackedFloat32Array:
	var bpm := 128.0
	var beat := 60.0 / bpm
	var s := _buf(beat * 8.0)
	var bass := [55.0, 55.0, 65.4, 49.0]
	var lead := [440.0, 523.3, 587.3, 523.3, 659.3, 587.3, 523.3, 392.0]
	var hp := 0.0
	var prev := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var b := int(t / beat)
		var tb := fmod(t, beat)
		var kick := sin(TAU * (50.0 + 90.0 * exp(-tb * 30.0)) * tb) * exp(-tb * 9.0)
		var n := _rng.randf_range(-1.0, 1.0)
		hp = n - prev
		prev = n
		var th := fmod(t + beat * 0.5, beat)
		var hat := hp * exp(-th * 60.0) * 0.35
		var bf: float = bass[(b / 2) % 4]
		var bs := (fmod(t * bf, 1.0) * 2.0 - 1.0) * 0.45 * (0.6 + 0.4 * exp(-tb * 4.0))
		var lf: float = lead[b % 8]
		var ld: float = signf(sin(TAU * lf * t)) * 0.18 * exp(-tb * 3.0)
		s[i] = kick + hat + bs + ld
	return s
