extends Node2D

# Catchfall: Night Shift — v2 (owner redesign, 2026-12-11)
# Premise: you slip down the sky-city collecting loose embers for the garage rack.
# The fog collectors sweep behind you: 3 strikes and you are hauled up. Strikes push the fog back.
# Verb: always fall; steer; the ring catches embers/boosts entering it. Hold = dive, ring closes.
# Headless simulation: godot4-mono --headless --path . -- --sim 2000

const W := 720.0
const H := 1280.0
const PLAYER_Y := 620.0
const FLOOR_S := 20.0
const DECK_FROM := 8.0
const FALL_SCALE := 0.70        # v3 Skyline Run: one fall speed (no dive state)
const STEER_SPEED := 620.0      # v3: one steering speed (was 460 open / 980 diving)
const CATCH_FOG_PUSH := 12.0    # v3: every catch pushes the fog back
const WINDOW_CATCHES := 4       # v3: embers per window
const BRANCH_LAST_SPAWN_T := 15.0
const BRANCH_FADE_T0 := 15.0
const BRANCH_FADE_T1 := 23.0
const DT := 1.0 / 60.0

var t := 0.0
var speed := 360.0
var diving := false
var snap_fx := 0.0
var steer_boost := 0.0
var engaged := 0.0
var tut_step := 0
var tut_anchor := -1.0
var tut_hold := 0.0
var day_best := 0
var prev_best := 0
var prev_day := 0
var press_t := 0.0
var press_x := -1.0
var deck_spawns := 0
var deck_touched := 0
var branch_intro_shown := false
var hazard_touched := {"branch": 0, "ufo": 0, "bird": 0, "duck": 0, "missile": 0}
var ufos: Array = []
var ufo_t := 15.0
var missiles: Array = []
var missile_t := 34.0
var partial_missile_t := 48.0
var snap_hit := false
const CATCH_R := 170.0
const BODY_HALF_W := 14.0  # torso half-width she steers by - the ONLY damage box, drawn at this size
const BODY_TOP := -16.0    # band top (forgiving: hair/boots grazing does not hurt)
const BODY_BOT := 16.0     # band bottom
var score := 0
var chain := 0
var best_chain := 0
var dead := false
var dead_t := 0.0
var px := W * 0.5
var target_x := W * 0.5
var catches: Array = []
var decks: Array = []
var spawn_catch := 0.0
var last_gap_x := W * 0.5
var wall_y := -320.0
var dead_cause := ""
var paused := false
var held_input := false
var _kb_last_dir := 0.0
var last_flash := -1.0
var shake_dir := 1.0
var window_lit := 0
var window_progress := 0
var run_count := 0
var run_seconds := 0.0
var next_unlock_s := 60.0
var run_index := 0
var audio_enabled := true
var _pending_payload := ""
var session_seconds := 0.0
var session_over := false
var _test_session := false
var _session_test := false
var _run_best_ready := false
var cloud_ready := false
# Godot requires a callback reference to be retained or it is never called
var _cb_save: Variant
var _cb_save_fail: Variant
var _cb_load: Variant
var _cb_load_fail: Variant
var _cb_score: Variant
var _cb_score_fail: Variant
var _cb_pause: Variant
var _cb_resume: Variant
var _cb_audio: Variant
var cloud_broken := false
var logbook_i := 0
var bed: AudioStreamPlayer
var tension: AudioStreamPlayer
var tension_db := -60.0
var fx: Array = []
var dist_since_deck := 0.0
var bg_scroll := 0.0
var next_deck_at := 1500.0
var state := "run"          # run | room
var total_catches := 0
var run_catches := 0
var unlocked := 1
var react_t := 0.0
var _room_idle: Texture2D = null
var _room_react: Texture2D = null
var _sky_strip: Texture2D = null
var _sky_mid: Texture2D = null
var hitstop := 0.0
var shake := 0.0
var zoom_punch := 0.0
var flash := 0.0
var popups: Array = []
var window_flash := 0.0
var session_runs := 0
var session_catches := 0
var session_best := 0
var show_summary := false
var best_ever := 0
var snd_catch: Array = [preload("res://audio/catch_a.wav"), preload("res://audio/catch_b.wav"), preload("res://audio/catch_c.wav")]
var snd_death: AudioStream = preload("res://audio/death.wav")
var snd_ui: AudioStream = preload("res://audio/ui.wav")
var apool: Array = []
var adeath: AudioStreamPlayer
var aui: AudioStreamPlayer
var anew := 0
var ghost: Array = []          # best run's catch trace: [{t, x}]
var ghost_score := 0
var ghost_trace: Array = []
var ghost_flashes: Array = []
var best_score := 0
var runs_this_session := 0
var strikes := 0
var strikes_taken := 0
var last_hit_tint := Color(0, 0, 0, 0)
var stagger_x := 0.0
var stagger_y := 0.0
var invuln_t := 0.0
var stumble_t := 0.0
var shield_t := 0.0
var magnet_t := 0.0
var slow_t := 0.0
var surge_t := 0.0
var double_t := 0.0
var boosts: Array = []
var gates: Array = []
var gate_t := 26.0
var bargain_t := 20.0
var bargains: Array = []
var wind_dir := 0.0
var wind_t := 0.0
var fog_surge_t := 0.0
var fog_surging := false
var boost_spawn_t := 2.6
var sparks: Array = []
var mutation := ""
var banner_t := 0.0
var opening_stage := 0
var bob_t := 0.0
var boosts_taken := 0
var first_boost_t := -1.0

const RULES := [
	"The rack hums louder when it is happy. It is happy at 4 AM.",
	"Never open the window before the sixth fan click.",
	"If the sky goes green, put the kettle on. Do not ask.",
	"The cables like to be told they are doing well.",
	"Anything that falls past the roof was mine first.",
	"The night bus does not stop here. Wave anyway.",
	"When the fans stop, count to nine, then start them again.",
	"If you find a coin on the rack, leave it. It is paying rent.",
]
var rng := RandomNumberGenerator.new()
var sim_mode := false

func _ready() -> void:
	if ResourceLoader.exists("res://art/room_idle.png"):
		_room_idle = load("res://art/room_idle.png")
	if ResourceLoader.exists("res://art/room_react.png"):
		_room_react = load("res://art/room_react.png")
	if ResourceLoader.exists("res://art/sky_strip.png"):
		_sky_strip = load("res://art/sky_strip.png")
	if ResourceLoader.exists("res://art/sky_mid.png"):
		_sky_mid = load("res://art/sky_mid.png")
	print("ART room_idle=%s room_react=%s sky=%s" % [_room_idle != null, _room_react != null, _sky_strip != null])
	# the day seed must exist BEFORE the local save is read, or a same-day save
	# is mistaken for yesterday's (reviewer finding, 2026-12-11)
	rng.seed = _daily_seed()
	print("DAILY_SEED ", rng.seed)
	_load_game()
	_yt_load()
	_reset_run_state()
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--sim":
			sim_mode = true
		if a == "--test-day":
			_test_day = true
		if a == "--test-catch":
			_catch_test = true
		if a == "--test-passive":
			_passive_test = true
		if a == "--test-strikes":
			_strike_test = true
		if a == "--test-strikes":
			_strike_test = true
		if a == "--test-gate":
			_gate_test = true
		if a == "--test-hazards":
			_hazard_test = true
		if a == "--test-pointer":
			_pointer_test = true
		if a == "--test-fog":
			wall_y = 300.0
		if a == "--test-session":
			_test_session = true
			_session_test = true
		elif a == "--test-room":
			_test_session = true
			state = "room"
			total_catches = 12
			run_catches = 5
			unlocked = 2
			show_summary = true
			session_catches = 37
			session_best = 5
			best_score = 480
	if _test_day:
		_run_day_test()
		return
	if _catch_test:
		_run_catch_test()
		return
	if _passive_test:
		_run_passive_test()
		return
	if _strike_test:
		_run_strike_test()
		return
	if _strike_test:
		_run_strike_test()
		return
	if _gate_test:
		_run_gate_test()
		return
	if _hazard_test:
		_run_hazard_test()
		return
	if _pointer_test:
		_run_pointer_test()
		return
	if _session_test:
		_run_session_test()
		return
	if sim_mode:
		var n := 2000
		for i in args.size():
			if args[i] == "--sim" and i + 1 < args.size():
				n = int(args[i + 1])
		_run_sim(n)
		return
	for i in 4:
		var ap := AudioStreamPlayer.new()
		add_child(ap)
		apool.append(ap)
	adeath = AudioStreamPlayer.new()
	add_child(adeath)
	adeath.stream = snd_death
	aui = AudioStreamPlayer.new()
	add_child(aui)
	aui.stream = snd_ui
	bed = AudioStreamPlayer.new()
	bed.stream = load("res://audio/bed_night.wav")
	bed.volume_db = 0.0
	add_child(bed)
	bed.play()
	tension = AudioStreamPlayer.new()
	tension.stream = load("res://audio/tension.wav")
	tension.volume_db = -60.0
	add_child(tension)
	tension.play()
	_apply_mute()
	_wire_sdk()
	print("GREYBOX_READY floor=", FLOOR_S)

func _input(event: InputEvent) -> void:
	if paused:
		return
	if state == "room":
		if event is InputEventMouseButton or event is InputEventScreenTouch:
			if event.pressed:
				var p: Vector2 = event.position
				if p.y > 1186.0:
					_restart()
				elif p.y > 906.0 and p.y < 1170.0:
					# the logbook: tap cycles through the rules she has told you
					logbook_i = (logbook_i + 1) % maxi(1, mini(unlocked, RULES.size()))
					if aui:
						aui.play()
				else:
					if p.distance_to(Vector2(W * 0.55, 520.0)) < 260.0:
						if react_t <= 0.0:
							react_t = 1.4
						if aui:
							aui.play()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed and state == "run":
			var new_tx := clampf(event.position.x, 40.0, W - 40.0)
			if absf(new_tx - target_x) >= 80.0:
				steer_boost = 0.20
			target_x = new_tx
			engaged = 1.6
			press_t = 0.0
			press_x = target_x
		if not event.pressed and held_input and state == "run":
			snap_fx = 0.0
			snap_hit = false
		held_input = event.pressed
		if not event.pressed:
			diving = false
	elif event is InputEventKey and event.keycode == KEY_SPACE:
		engaged = 1.6
		if event.pressed:
			press_t = 0.0
			press_x = px
		if not event.pressed and held_input and state == "run":
			snap_fx = 0.0
			snap_hit = false
		held_input = event.pressed
		if not event.pressed:
			diving = false
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		target_x = clampf(event.position.x, 40.0, W - 40.0)
		engaged = 1.6


func set_paused(v: bool) -> void:
	paused = v

func _process(delta: float) -> void:
	if paused:
		if bed:
			bed.stream_paused = true
		if tension:
			tension.stream_paused = true
		queue_redraw()
		return
	if bed and bed.stream_paused:
		bed.stream_paused = false
	if tension and tension.stream_paused:
		tension.stream_paused = false
	# adaptive tension: strikes raise the drone, clean catches let it sink back
	var want_db := -14.0 - 20.0 * (1.0 - float(strikes) / 3.0) if strikes > 0 else -60.0
	tension_db = lerpf(tension_db, want_db, 1.0 - pow(0.05, delta))
	if tension:
		tension.volume_db = tension_db + (0.0 if audio_enabled else -80.0)
	if state == "room":
		react_t = maxf(0.0, react_t - delta)
		queue_redraw()
		return
	if dead:
		dead_t += delta
		if dead_t >= 0.6:
			if runs_this_session >= 5:
				_enter_room()
			else:
				_restart()
		queue_redraw()
		return
	delta = minf(delta, 0.05)
	var kx := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		kx -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		kx += 1.0
	if kx != 0.0:
		# keyboard parity: targets travel at full boost speed so no target debt accrues,
		# and a fresh press in a new direction earns the same steer boost as the pointer
		if not held_input or signf(kx) != signf(_kb_last_dir):
			steer_boost = 0.20
		_kb_last_dir = kx
		target_x = clampf(target_x + kx * 2600.0 * delta, 40.0, W - 40.0)
		engaged = 1.6
	var dt := delta
	if hitstop > 0.0:
		hitstop = maxf(0.0, hitstop - delta)
		dt = delta * 0.12
	shake = maxf(0.0, shake - delta * 40.0)
	zoom_punch = maxf(0.0, zoom_punch - delta * 3.2)
	flash = maxf(0.0, flash - delta * 1.6)
	window_flash = maxf(0.0, window_flash - delta)
	snap_fx = maxf(0.0, snap_fx - delta)
	for pu in popups:
		pu.t += delta
	var alive: Array = []
	for pu in popups:
		if pu.t < 1.3:
			alive.append(pu)
	popups = alive
	if _advance(dt):
		if session_over:
			session_over = false
			_die(true)
			_enter_room(true)
		else:
			_die()
	queue_redraw()

# One step of the run. Returns true when the run ended.
func _advance(dt: float) -> bool:
	t += dt
	session_seconds += dt
	if session_seconds >= 180.0 and state == "run" and not session_over:
		# soft cap: the garage waits at this run's natural end, never a mid-run kill
		session_over = true
		popups.append({"x": W * 0.5, "y": 210.0, "t": 0.0, "text": "TIME — THE GARAGE IS WAITING", "chain": 0})
	invuln_t = maxf(0.0, invuln_t - dt)
	stumble_t = maxf(0.0, stumble_t - dt)
	var stagger_k := clampf(stumble_t / 0.55, 0.0, 1.0)
	stagger_x *= stagger_k
	stagger_y *= stagger_k
	shield_t = maxf(0.0, shield_t - dt)
	magnet_t = maxf(0.0, magnet_t - dt)
	slow_t = maxf(0.0, slow_t - dt)
	surge_t = maxf(0.0, surge_t - dt)
	double_t = maxf(0.0, double_t - dt)
	banner_t = maxf(0.0, banner_t - dt)
	bob_t += dt
	# SLOW dilates the world (embers, decks, fog, spawns) but not your steering
	var wdt := dt * (0.55 if slow_t > 0.0 else 1.0)
	var target_speed := (340.0 + t * 8.0) * FALL_SCALE
	if surge_t > 0.0:
		target_speed *= 1.45  # SURGE: visible temporary speed-up

	speed = lerpf(speed, target_speed, 1.0 - pow(0.001, dt))
	# the night fog behind you: it never stops, so opening the field can never be free.
	# It begins at 4 s; strikes carry the forgiveness now, not a no-death floor.
	if t > 4.0 and invuln_t <= 0.0:  # frozen through invulnerability: no instant re-strike chain (swarm R2)
		# the fog collectors sweep behind you; contact costs a strike, not the run
		var fury := 1.0 + maxf(0.0, t - 45.0) / 45.0 * 0.45
		var fog_fac := 1.18 if mutation == "THICK FOG" else 1.0
		if mutation == "THICK FOG":
			# surge rhythm: calm ~8s at 0.9x, then a 1.6s surge at 1.75x with a named warning
			fog_surge_t -= wdt
			if fog_surging and fog_surge_t <= 0.0:
				fog_surging = false
				fog_surge_t = rng.randf_range(6.5, 9.5)
			elif not fog_surging and fog_surge_t <= 0.0:
				fog_surging = true
				fog_surge_t = 1.6
				if not sim_mode:
					popups.append({"x": px, "y": PLAYER_Y - 170.0, "t": 0.0, "text": "THEY SURGE — DIVE!", "chain": 0})
			fog_fac *= 1.55 if fog_surging else 0.9
		wall_y += ((340.0 + t * 8.0) * 0.92 * fury * fog_fac - speed) * wdt
		wall_y = clampf(wall_y, -2600.0, PLAYER_Y + 200.0)
		if wall_y > PLAYER_Y + BODY_TOP - 54.0 and invuln_t <= 0.0:  # fog crest reaches her drawn box (crest leads wall_y by its band)
			if _strike("THE FOG GRABBED YOU"):
				return true
	var lat := 2600.0 if steer_boost > 0.0 else STEER_SPEED
	if surge_t > 0.0:
		lat *= 1.5
	steer_boost = maxf(0.0, steer_boost - dt)
	# v3 Skyline Run one-verb rule: drag/tap steers an always-catching ring (once touched).
	# No dive state and no open/close toggle.
	diving = false
	# engaged is a latch, not a timer: once the player interacts the ring stays live
	# until the run ends. A never-touched run keeps engaged=0 (ring closed).
	if tut_step == 0 and not sim_mode and not _test_session:
		if tut_anchor < 0.0:
			tut_anchor = px
		elif absf(px - tut_anchor) > 80.0:
			tut_step = 2
	bg_scroll += speed * dt * 0.35
	px = move_toward(px, target_x, lat * dt)
	if mutation == "CROSSWIND":
		# crosswind: pushes the figure sideways, flipping every ~4.5s (mutations-lane proposal)
		wind_t -= dt
		if wind_t <= 0.0:
			wind_t = rng.randf_range(3.8, 5.2)
			wind_dir = -wind_dir if wind_dir != 0.0 else (1.0 if rng.randf() < 0.5 else -1.0)
			if not sim_mode:
				popups.append({"x": px, "y": PLAYER_Y - 170.0, "t": 0.0, "text": "WIND RIGHT >>" if wind_dir > 0.0 else "<< WIND LEFT", "chain": 0})
		px = clampf(px + wind_dir * 110.0 * wdt, 40.0, W - 40.0)
	var radius := CATCH_R * (1.45 if magnet_t > 0.0 else 1.0)

	spawn_catch -= wdt
	if spawn_catch <= 0.0:
		var iv := rng.randf_range(0.35, 0.7)
		if mutation == "EMBER RAIN":
			iv *= 0.55
		spawn_catch = iv
		var spawn_x := rng.randf_range(70.0, W - 70.0)
		if t < 12.0:
			spawn_x = clampf(px + rng.randf_range(-60.0, 60.0), 70.0, W - 70.0)
		var gold_chance := 0.5 if mutation == "GOLDEN HOUR" else 0.12
		var is_gold := rng.randf() < gold_chance
		# GOLDEN HOUR gold falls fast (spd 1.3): chase-fast-gold vs safe-normal becomes a lane call
		var spd1 := 1.3 if (is_gold and mutation == "GOLDEN HOUR") else 1.0
		catches.append({"x": spawn_x, "y": -60.0, "py": -60.0, "r": 20.0 if is_gold else 16.0, "gold": is_gold, "spd": spd1})
	# v3 opening: three embers already in the ring's lane at t=0; no opening boost
	if opening_stage == 0:
		opening_stage = 1
		for k in 3:
			catches.append({"x": clampf(W * 0.5 + float(k - 1) * 54.0, 40.0, W - 40.0), "y": PLAYER_Y - 230.0 - float(k) * 150.0, "py": PLAYER_Y - 230.0 - float(k) * 150.0, "r": 20.0 if k == 1 else 16.0, "gold": k == 1})
	elif opening_stage == 1 and t >= 5.5:
		opening_stage = 2
		if run_count < 3:
			popups.append({"x": W * 0.5, "y": 210.0, "t": 0.0, "text": "THE COLLECTORS ARE SWEEPING", "chain": 0})
	# twin-hoop fork gates: score-now (+150) vs buff-later (DOUBLE) — pass-through, never lethal
	if run_count >= 4:
		gate_t -= wdt
	if run_count >= 4 and t >= 26.0 and gate_t <= 0.0:
		gate_t = rng.randf_range(22.0, 34.0)
		if not _hazard_in_band() and dist_since_deck >= next_deck_at * 0.55:
			gates.append({"y": -360.0, "py": -360.0, "consumed": false})
	# fog bargain: an open ember arc (left) vs a dive-through portal (right, fog back 300px) — cross either way for free
	if run_count >= 5:
		bargain_t -= wdt
	if run_count >= 5 and t > 20.0 and bargain_t <= 0.0 and wall_y > PLAYER_Y - 1000.0:
		bargain_t = 35.0
		if not _hazard_in_band():
			bargains.append({"y": -360.0, "py": -360.0, "done": false})
			for bk in 6:
				catches.append({"x": clampf(180.0 + sin(float(bk) * 1.15) * 110.0, 60.0, W - 60.0), "y": -360.0 - float(bk) * 70.0, "py": -360.0 - float(bk) * 70.0, "r": 16.0, "gold": bk == 2, "spd": 1.0})
	if run_count >= 1:
		boost_spawn_t -= wdt
	if run_count >= 1 and boost_spawn_t <= 0.0:
		boost_spawn_t = rng.randf_range(8.0, 13.0)
		# boost fork: AFTER the deck era begins, regular spawns arrive as a steerable pair —
		# two distinct kinds at the same height; no deck in the approach band (gates-lane Choice B)
		if t > DECK_FROM and not _hazard_in_band():
			var fkinds := ["MAGNET", "SHIELD", "DOUBLE", "SLOW", "SURGE", "NOVA"]
			var k1: String = fkinds[rng.randi_range(0, fkinds.size() - 1)]
			var k2: String = k1
			while k2 == k1:
				k2 = fkinds[rng.randi_range(0, fkinds.size() - 1)]
			var fc := rng.randf_range(220.0, 500.0)
			_spawn_boost(clampf(fc - 140.0, 80.0, W - 80.0), -70.0, k1)
			_spawn_boost(clampf(fc + 140.0, 80.0, W - 80.0), -70.0, k2)
		else:
			_spawn_boost(rng.randf_range(80.0, W - 80.0), -70.0, "")
	dist_since_deck += speed * wdt
	if t > (2.5 if mutation == "DECK CARNIVAL" else DECK_FROM) and dist_since_deck >= next_deck_at:
		var diff := clampf((t - DECK_FROM) / 18.0, 0.0, 1.0)
		if run_index < 3:
			diff *= 0.55
		dist_since_deck = 0.0
		next_deck_at = lerpf(1250.0, 560.0, diff) * (0.75 if mutation == "DECK CARNIVAL" else 1.0)
		var gap_w := lerpf(410.0, 170.0, diff) * (0.9 if mutation == "DECK CARNIVAL" else 1.0)
		# fairness law: the gap must be reachable inside the distance the deck is VISIBLE
		var approach := (340.0 + t * 8.0) * FALL_SCALE
		var warn := PLAYER_Y / approach
		var lat_now := STEER_SPEED
		var reach := lat_now * warn * 0.9
		var gap_x := rng.randf_range(last_gap_x - reach, last_gap_x + reach)
		gap_x = clampf(gap_x, gap_w * 0.5, W - gap_w * 0.5)
		last_gap_x = gap_x
		deck_spawns += 1
		var is_branch := t <= BRANCH_LAST_SPAWN_T
		var slab_kind := "branch" if is_branch else "deck"
		# Themed rows after the branch era: bounded duck rows replace slabs while inheriting the exact gap law.
		var duck_row := false
		if not is_branch and t >= 30.0:
			var duck_roll := rng.randf()
			duck_row = run_count >= 3 and duck_roll < (0.42 if t >= 50.0 else 0.24)
		if is_branch and not branch_intro_shown:
			branch_intro_shown = true
			if session_runs == 0 and not sim_mode:
				popups.append({"x": W * 0.5, "y": 210.0, "t": 0.0, "text": "THREAD THE GAP", "chain": 0})
		if duck_row:
			var row_gap_w := maxf(gap_w, lerpf(460.0, 230.0, diff))
			var row_gap_x := clampf(gap_x, row_gap_w * 0.5, W - row_gap_w * 0.5)
			last_gap_x = row_gap_x
			var spans := [[0.0, row_gap_x - row_gap_w * 0.5], [row_gap_x + row_gap_w * 0.5, W]]
			for span in spans:
				var sx0 := float(span[0])
				var sx1 := float(span[1])
				var dx0 := sx0
				while dx0 < sx1 - 8.0:
					var dw2 := minf(60.0, sx1 - dx0)
					decks.append({"x": dx0, "base_x": dx0, "y": -360.0, "w": dw2, "h": 34.0, "kind": "duck", "branch": 0, "phase": rng.randf_range(0.0, TAU), "seed": rng.randf_range(0.0, TAU), "dead": false})
					dx0 += 64.0
		else:
			if gap_x > gap_w * 0.5:
				var lw := gap_x - gap_w * 0.5
				decks.append({"x": 0.0, "y": -360.0, "w": lw, "h": 26.0 if not is_branch else 20.0, "kind": slab_kind, "branch": 1 if is_branch else 0, "w0": lw, "x0": 0.0, "seed": rng.randf_range(0.0, TAU), "dead": false})
			if gap_x < W - gap_w * 0.5:
				var rw := W - gap_x - gap_w * 0.5
				var rx := gap_x + gap_w * 0.5
				decks.append({"x": rx, "y": -360.0, "w": rw, "h": 26.0 if not is_branch else 20.0, "kind": slab_kind, "branch": 1 if is_branch else 0, "w0": rw, "x0": rx, "seed": rng.randf_range(0.0, TAU), "dead": false})

	# UFO transit: non-lethal, drops one aimed bird per pass. Spawn is deferred near lethal hazards.
	ufo_t -= wdt
	if run_count >= 3 and t >= 18.0 and ufo_t <= 0.0 and ufos.is_empty() and not _hazard_in_band():
		var udir := 1.0 if rng.randf() < 0.5 else -1.0
		ufos.append({"x": -80.0 if udir > 0.0 else W + 80.0, "y": 84.0, "vx": udir * 280.0, "age": 0.0, "drop_x": rng.randf_range(110.0, 610.0), "dropped": false, "lock_popup": false})
	# Missiles launch from below. Straight sends are intercept-locked; partials track briefly with a capped lateral rate.
	missile_t -= wdt
	partial_missile_t -= wdt
	if run_count >= 4 and t >= 26.0 and missile_t <= 0.0 and missiles.size() < 2 and wall_y <= PLAYER_Y - 1000.0 and not _hazard_in_band():
		missile_t = rng.randf_range(11.0, 17.0)
		var launch_x := clampf(px + rng.randf_range(-320.0, 320.0), 50.0, W - 50.0)
		var base_b := 340.0 + t * 8.0
		missiles.append({"x": launch_x, "y": H + 30.0, "py": H + 30.0, "vx": 0.0, "vy": -(speed + 0.90 * base_b * 0.55), "track_t": 0.0, "track_cap": 0.0, "kind": "missile", "partial": 0, "age": 0.0})
	if run_count >= 4 and t >= 34.0 and partial_missile_t <= 0.0 and missiles.size() < 2 and invuln_t <= 0.0 and wall_y <= PLAYER_Y - 1000.0 and not _hazard_in_band():
		var partial_alive := false
		for m0 in missiles:
			if int(m0.get("partial", 0)) == 1:
				partial_alive = true
				break
		if not partial_alive:
			partial_missile_t = rng.randf_range(14.0, 20.0)
			var launch_x2 := clampf(px + rng.randf_range(-320.0, 320.0), 50.0, W - 50.0)
			var base_b2 := 340.0 + t * 8.0
			missiles.append({"x": launch_x2, "y": H + 30.0, "py": H + 30.0, "vx": 0.0, "vy": -(speed + 1.05 * base_b2 * 0.55), "track_t": 1.1, "track_cap": 140.0, "kind": "missile", "partial": 1, "age": 0.0})
	for c in catches:
		c.y += speed * wdt * float(c.get("spd", 1.0))
	for b in boosts:
		b.y += speed * wdt
		b["py"] = b.y
	for g in gates:
		g["py"] = g.y
		g.y += speed * wdt
	for d in decks:
		d["prev"] = d.y
		var dkind := str(d.get("kind", "deck"))
		if dkind == "branch":
			var bk_raw := clampf((t - BRANCH_FADE_T0) / (BRANCH_FADE_T1 - BRANCH_FADE_T0), 0.0, 1.0)
			var bk := bk_raw * bk_raw * (3.0 - 2.0 * bk_raw)
			d["bk"] = bk
			d.w = float(d.get("w0", d.w)) * (1.0 - bk)
			if float(d.get("x0", 0.0)) > 0.0:
				d.x = float(d.get("x0", 0.0)) + float(d.get("w0", d.w)) * bk
			if bk >= 1.0:
				d.y = H + 200.0
				d.dead = true
		elif dkind == "duck":
			var duck_phase := float(d.get("phase", 0.0))
			d.x = clampf(float(d.get("base_x", d.x)) + sin(t * 1.6 + duck_phase) * 16.0, 2.0, W - float(d.w) - 2.0)
		elif dkind == "bird":
			var bird_phase := float(d.get("phase", 0.0))
			d.x = clampf(float(d.get("base_x", d.x)) + sin(t * 6.0 + bird_phase) * 30.0, 2.0, W - float(d.w) - 2.0)
		d.y += speed * wdt * (1.1 if dkind == "bird" else 1.0)
	# UFO motion and one aimed bird per pass.
	var kept_u: Array = []
	for u in ufos:
		u.age += wdt
		u.x += float(u.vx) * wdt
		var dist_left := absf(float(u.x) - float(u.drop_x))
		var aiming := dist_left <= 280.0 * 1.1 and not bool(u.get("dropped", false))
		u.aiming = aiming
		if aiming and not bool(u.get("lock_popup", false)):
			u.lock_popup = true
			if not sim_mode:
				popups.append({"x": float(u.drop_x), "y": PLAYER_Y - 170.0, "t": 0.0, "text": "IT'S DROPPING — MOVE!", "chain": 0})
				_play_ufo_lock()
		if aiming and dist_left <= absf(float(u.vx) * wdt):
			u.dropped = true
			var bird_count := 0
			for dd in decks:
				if str(dd.get("kind", "")) == "bird" and not bool(dd.get("dead", false)):
					bird_count += 1
			if bird_count < 6:
				decks.append({"x": float(u.drop_x) - 23.0, "base_x": float(u.drop_x) - 23.0, "y": 104.0, "prev": 104.0, "w": 46.0, "h": 38.0, "kind": "bird", "branch": 0, "phase": rng.randf_range(0.0, TAU), "seed": rng.randf_range(0.0, TAU), "dead": false})
		if u.x > -140.0 and u.x < W + 140.0:
			kept_u.append(u)
	ufos = kept_u
	if ufos.is_empty() and ufo_t <= 0.0:
		ufo_t = rng.randf_range(13.0, 19.0)
	# Missile motion: partials track only briefly, then freeze velocity. Straight missiles are ballistic from launch.
	var kept_m: Array = []
	for m in missiles:
		m.py = m.y  # swept history is exactly last frame's position — never stale
		m.age += wdt
		if int(m.get("partial", 0)) == 1 and float(m.get("track_t", 0.0)) > 0.0 and m.y > PLAYER_Y + 240.0:
			m.track_t = float(m.track_t) - wdt
			var want_vx := clampf((px - float(m.x)) * 2.2, -float(m.get("track_cap", 140.0)), float(m.get("track_cap", 140.0)))
			m.vx = move_toward(float(m.get("vx", 0.0)), want_vx, 420.0 * wdt)
		m.x = clampf(float(m.x) + float(m.get("vx", 0.0)) * wdt, 24.0, W - 24.0)
		m.y += float(m.get("vy", 0.0)) * wdt
		if m.y > -80.0 and m.y < H + 80.0:
			kept_m.append(m)
	missiles = kept_m

	for ge in ghost:
		if absf(ge.t - t) < 0.06:
			ghost_flashes.append({"x": ge.x, "life": 0.5})
	var gf: Array = []
	for g in ghost_flashes:
		g.life -= dt
		if g.life > 0.0:
			gf.append(g)
	ghost_flashes = gf
	var kept: Array = []
	for c in catches:
		if magnet_t > 0.0 and engaged > 0.0:
			var cdir := Vector2(px - float(c.x), PLAYER_Y - float(c.y))
			var cdist := cdir.length()
			if cdist > 1.0 and cdist < radius * 1.9:
				# MAGNET literally pulls embers in: close most of the gap every frame
				var pull := clampf(cdist - radius * 0.55, 0.0, 620.0) * 0.22
				c.x = clampf(float(c.x) + cdir.x / cdist * pull, 8.0, W - 8.0)
				c.y = clampf(float(c.y) + cdir.y / cdist * pull, -140.0, H + 40.0)
		var dx: float = c.x - px
		var dy: float = c.y - PLAYER_Y
		var prev_y: float = c.get("py", c.y)
		c["py"] = c.y
		var seg_hit := _seg_near(Vector2(c.x, prev_y), Vector2(c.x, c.y), Vector2(px, PLAYER_Y), radius)
		# v3 one-verb rule: the ring is a permanent catch boundary once touched.
		# A run the player has never touched keeps the ring closed, so passive play scores nothing.
		var ring_open: bool = engaged > 0.0
		if seg_hit and ring_open:
			var val := 25 if c.get("gold", false) else 10
			if mutation == "GOLDEN HOUR":
				val = 50 if c.get("gold", false) else 5
			if double_t > 0.0:
				val *= 2
			score += val + chain * 5
			chain += 1
			if chain % 7 == 0:
				if strikes > 0:
					strikes -= 1
					_spawn_fx("heal", px, PLAYER_Y)
					if not sim_mode:
						_play_heal()
					popups.append({"x": px, "y": PLAYER_Y - 130.0, "t": 0.0, "text": "BACK ON YOUR FEET!", "chain": 0})
				elif shield_t <= 0.0:
					# full health: the milestone banks a shield instead of being wasted (swarm R5)
					shield_t = 12.0
					_spawn_fx("boost_shield", px, PLAYER_Y)
					popups.append({"x": px, "y": PLAYER_Y - 130.0, "t": 0.0, "text": "SHIELD BANKED!", "chain": 0})
			for sp in 8:
				var ang := rng.randf_range(0.0, TAU)
				var spd := rng.randf_range(40.0, 170.0)
				sparks.append({"x": c.x, "y": c.y, "vx": cos(ang) * spd, "vy": sin(ang) * spd - 70.0, "t": 0.0})
			best_chain = max(best_chain, chain)
			total_catches += 1
			run_catches += 1
			ghost_trace.append({"t": t, "x": px})
			wall_y = maxf(-2600.0, wall_y - CATCH_FOG_PUSH)
			_credit_window(c.x, c.y)
			if chain > 0 and chain % 5 == 0:
				_spawn_fx("combo", px, PLAYER_Y)
			snap_hit = true
			snap_fx = 0.30
			if not sim_mode:
				_play_catch(chain)
				hitstop = 0.10 + minf(0.07, chain * 0.012)
				zoom_punch = 1.0
				shake = 7.0 + minf(3.0, chain * 0.6)
				shake_dir = signf(c.x - px) if absf(c.x - px) > 1.0 else 1.0
				if t - last_flash > 0.34:
					flash = 0.20
					last_flash = t
				popups.append({"x": c.x, "y": c.y, "t": 0.0, "text": "+%d" % (val + (chain - 1) * 5), "chain": chain})
		elif c.y > H + 40.0:
			# a miss costs 3 chain, not the whole streak (swarm R5): recovery stays reachable
			chain = maxi(0, chain - 3)
		else:
			kept.append(c)
	catches = kept
	# boost pickups: ring reach while open, a body touch while diving
	var kept_b: Array = []
	for b in boosts:
		var bd := Vector2(b.x, b.y).distance_to(Vector2(px, PLAYER_Y))
		var got := bd < radius + 18.0
		if got and bd < 900.0:
			_apply_boost(b.kind)
		elif b.y < H + 60.0:
			kept_b.append(b)
	boosts = kept_b
	# gate pass-through: body crossing either hoop band counts, diving or open; a miss costs nothing
	var kept_g: Array = []
	for g in gates:
		var gtop: float = g.y
		var gbot: float = g.y + 90.0
		var gp_top: float = g.get("py", gtop)
		var gp_bot: float = gp_top + 90.0
		var gcross: bool = (gtop <= PLAYER_Y and gbot >= PLAYER_Y) or (gp_bot < PLAYER_Y and gtop > PLAYER_Y)
		if gcross and not g.consumed:
			g.consumed = true
			# centreline is a true miss: neither hoop pays (reviewer-caught equality fallthrough)
			if absf(px - W * 0.5) < 1.0:
				pass
			elif px < W * 0.5:
				score += 150
				popups.append({"x": px, "y": PLAYER_Y - 150.0, "t": 0.0, "text": "+150", "chain": 0})
				_spawn_fx("skyline", px, PLAYER_Y)
			else:
				_apply_boost("DOUBLE")
		if g.y < H + 60.0:
			kept_g.append(g)
	gates = kept_g
	var kept_bb: Array = []
	for bg2 in bargains:
		bg2["py"] = bg2.y
		bg2.y += speed * wdt
		var btop: float = bg2.y
		var bbot: float = bg2.y + 90.0
		var bp_top: float = bg2.get("py", btop)
		var bp_bot: float = bp_top + 90.0
		var bcross: bool = (btop <= PLAYER_Y and bbot >= PLAYER_Y) or (bp_bot < PLAYER_Y and btop > PLAYER_Y)
		if bcross and not bg2.done:
			bg2.done = true
			if px >= W * 0.5:
				wall_y -= 300.0
				popups.append({"x": px, "y": PLAYER_Y - 150.0, "t": 0.0, "text": "FOG BACK!", "chain": 0})
				_spawn_fx("heal", px, PLAYER_Y)
		if bg2.y < H + 60.0:
			kept_bb.append(bg2)
	bargains = kept_bb
	var kept_s: Array = []
	for s in sparks:
		s.t += dt
		s.x += s.vx * dt
		s.y += s.vy * dt
		s.vy += 260.0 * dt
		if s.t < 0.5:
			kept_s.append(s)
	sparks = kept_s
	var kept_fx: Array = []
	for fxd in fx:
		fxd.t += dt
		if fxd.t < fxd.life:
			kept_fx.append(fxd)
	fx = kept_fx

	var kept_d: Array = []
	# Damage boundary is the drawn figure box (BODY_*), never the catch ring:
	# a hazard crossing the ring but missing her body does nothing.
	# Damage boundary is this drawn torso box (BODY_*), never the catch ring.
	var band_top := PLAYER_Y + BODY_TOP
	var band_bot := PLAYER_Y + BODY_BOT
	for d in decks:
		if bool(d.get("dead", false)):
			continue
		var top: float = d.y
		var bot: float = d.y + d.h
		var ptop: float = d.get("prev", top)
		var pbot: float = ptop + d.h
		var swept: bool = minf(top, ptop) <= band_bot and maxf(bot, pbot) >= band_top
		if swept and px > d.x and px < d.x + d.w:
			var dkind := str(d.get("kind", "deck"))
			var cause := "YOU CLIPPED A DECK"
			var free_text := "A DECK! CRUMBLED FREE — AIM FOR THE GAP"
			match dkind:
				"branch":
					cause = "YOU SNAGGED A BRANCH"
					free_text = "A BRANCH! CRUMBLED FREE — IT'LL WITHER AWAY SOON"
				"bird":
					cause = "A DROPPED BIRD HIT YOU"
					free_text = "A BIRD! IT BOUNCED OFF — KEEP MOVING"
				"duck":
					cause = "A SPACE DUCK GOT YOU"
					free_text = "A DUCK! IT PADDLED OFF — AIM FOR THE GAP"
				"missile":
					cause = "A MISSILE GOT YOU"
					free_text = "A MISSILE! IT SPENT ITSELF — STEER CLEAR"
			var kind_touched := int(hazard_touched.get(dkind, 0))
			var first_free := false
			if not sim_mode and session_runs == 0 and kind_touched == 0:
				first_free = true
				hazard_touched[dkind] = 1
				if dkind == "deck" or dkind == "branch":
					deck_touched = 1
				invuln_t = 1.4
				popups.append({"x": px, "y": PLAYER_Y - 130.0, "t": 0.0, "text": free_text, "chain": 0})
			elif invuln_t <= 0.0 and _strike(cause, d.x + d.w * 0.5):
				return true
			# the hazard you hit crumbles away so recovery has somewhere to go
			d.dead = true
			d.y = H + 200.0
		if not bool(d.get("dead", false)) and d.y < H + 80.0 and d.y > -420.0:
			kept_d.append(d)
	decks = kept_d
	# Missiles use the same PLAYER_Y band, swept in both directions so upward crossings cannot tunnel.
	var kept_m2: Array = []
	for m in missiles:
		var mtop: float = m.y - 28.0
		var mbot: float = m.y + 28.0
		var mptop: float = float(m.get("py", m.y)) - 28.0
		var mpbot: float = float(m.get("py", m.y)) + 28.0
		var mswept: bool = minf(mtop, mptop) <= band_bot and maxf(mbot, mpbot) >= band_top
		if mswept and absf(px - float(m.x)) <= BODY_HALF_W + 9.0:  # missile tip hits her drawn torso box
			if not sim_mode and session_runs == 0 and int(hazard_touched.get("missile", 0)) == 0:
				hazard_touched["missile"] = 1
				invuln_t = 1.4
				popups.append({"x": px, "y": PLAYER_Y - 130.0, "t": 0.0, "text": "A MISSILE! IT SPENT ITSELF — STEER CLEAR", "chain": 0})
			elif invuln_t <= 0.0 and _strike("A MISSILE GOT YOU", float(m.x)):
				return true
			m.y = -200.0
		if m.y > -80.0 and m.y < H + 80.0:
			kept_m2.append(m)
	missiles = kept_m2
	return false

func _die(silent: bool = false) -> void:
	dead = true
	dead_t = 0.0
	session_runs += 1
	run_index += 1
	run_count += 1
	runs_this_session = session_runs
	run_seconds += t
	session_catches += run_catches
	session_best = maxi(session_best, best_chain)
	best_ever = maxi(best_ever, best_chain)
	if score > ghost_score:
		ghost_score = score
		ghost = ghost_trace.duplicate()
		if ghost.size() > 64:
			ghost = ghost.slice(ghost.size() - 64)
	var prev_best := best_score
	best_score = maxi(best_score, score)
	day_best = maxi(day_best, score)
	if best_score > prev_best:
		_run_best_ready = true
	if not silent:
		flash = 0.5
		shake = 10.0
		if not sim_mode and adeath:
			adeath.play()
	if not sim_mode and not silent:
		print("DEATH t=", snapped(t, 0.1), " score=", score, " chain=", best_chain)
	chain = 0

func _enter_room(by_cap: bool = false) -> void:
	react_t = 0.0
	if not _test_session:
		print("SESSION_END runs=%d reason=%s" % [session_runs, "time_cap" if by_cap else "runs"])
	state = "room"
	show_summary = true
	session_runs = 0
	deck_touched = 0
	session_seconds = 0.0
	run_index = 0
	runs_this_session = 0
	var win_unlocked := mini(RULES.size(), 1 + window_lit / 3)
	if win_unlocked > unlocked:
		unlocked = win_unlocked
		logbook_i = unlocked - 1
	if not _test_session:
		var saved := _save_game()
		if _run_best_ready and saved:
			_send_score(best_score)   # the promise callback clears the flag on success
	print("ROOM total=", total_catches, " rules=", unlocked)

func _restart() -> void:
	if session_runs == 0:
		# a fresh session starts here, not in the room, so the card shows the session it closed
		session_catches = 0
		session_best = 0
	state = "run"
	react_t = 0.0
	show_summary = false
	dead_t = 0.0
	diving = held_input
	bg_scroll = 0.0
	ghost_trace = []
	ghost_flashes = []
	flash = 0.0
	last_flash = -10.0
	hitstop = 0.0
	shake = 0.0
	_reset_run_state()
	banner_t = 2.2
	show_summary = false

# ---- headless simulation -------------------------------------------------

var _pointer_test := false
var _passive_test := false
var _catch_test := false
var _test_day := false
var _strike_test := false
var _gate_test := false
var _hazard_test := false
var prng := RandomNumberGenerator.new()
var react_s := 0.0
var aim_jitter := 0.0

func _run_day_test() -> void:
	# same-day save must restore today's best; a different day must become yesterday's
	var today := _daily_seed()
	# (a) a save written YESTERDAY rolls over on load: today resets, prev keeps it
	rng.seed = today - 1
	day_best = 77
	prev_best = 0
	prev_day = 0
	_save_game()
	day_best = 0
	prev_day = 0
	prev_best = 0
	rng.seed = today
	_load_game()
	var prev_ok := prev_best == 77 and day_best == 0
	# (b) a save written TODAY restores today's best and leaves prev alone
	day_best = 55
	prev_day = 0
	prev_best = 0
	_save_game()
	day_best = 0
	prev_day = 0
	prev_best = 0
	_load_game()
	var today_ok := day_best == 55 and prev_best == 0
	print("DAY_TEST seed_is_daily=%s rollover=%s same_day=%s" % [str(rng.seed == today), str(prev_ok), str(today_ok)])
	print("DAY_OK yesterday rolled into prev and today restored" if prev_ok and today_ok else "DAY_FAIL day rollover wrong")
	get_tree().quit()

func _run_catch_test() -> void:
	# one ember inside the ring + one click must score: the exact case players
	# reported as "inside the ring and nothing happened"
	state = "run"
	tut_step = 0   # gating removed: a catch must work with the tutorial untouched
	catches.clear()
	catches.append({"x": px, "y": PLAYER_Y, "py": PLAYER_Y, "r": 16.0})
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(px + 30.0, 900.0)
	_input(ev)
	var ev2 := InputEventMouseButton.new()
	ev2.button_index = MOUSE_BUTTON_LEFT
	ev2.pressed = false
	ev2.position = Vector2(px + 30.0, 900.0)
	_input(ev2)
	for f in 20:
		_advance(1.0 / 60.0)
	var click_diving: bool = diving
	var hev := InputEventMouseButton.new()
	hev.button_index = MOUSE_BUTTON_LEFT
	hev.pressed = true
	hev.position = Vector2(px, 900.0)
	_input(hev)
	for f in 20:
		_advance(1.0 / 60.0)
	var hold_diving: bool = diving
	var rev := InputEventMouseButton.new()
	rev.button_index = MOUSE_BUTTON_LEFT
	rev.pressed = false
	rev.position = Vector2(px, 900.0)
	_input(rev)
	_advance(1.0 / 60.0)
	print("CATCH_TEST score=%d chain=%d no_dive_state=%s ring_open=%s" % [score, chain, str(not diving), str(engaged > 0.0)])
	print("CATCH_OK a click caught an ember inside the ring" if score > 0 else "CATCH_FAIL click did not catch")
	get_tree().quit()

func _run_strike_test() -> void:
	state = "run"
	strikes = 0
	shield_t = 5.0
	invuln_t = 0.0
	var shield_ok: bool = not _strike("a deck") and strikes == 0 and shield_t == 0.0
	invuln_t = 0.0
	var s1: bool = _strike("a deck")
	invuln_t = 0.0
	var s2: bool = _strike("a deck")
	invuln_t = 0.0
	var s3: bool = _strike("a deck")
	var hauled: bool = s3 and strikes == 3 and not s1 and not s2
	strikes = 2
	chain = 6  # one catch from the 7-chain heal milestone (R5)
	invuln_t = 0.0
	engaged = 1.6
	diving = false
	catches.clear()
	catches.append({"x": px, "y": PLAYER_Y, "py": PLAYER_Y, "r": 16.0, "gold": false})
	_advance(1.0 / 60.0)
	var healed: bool = strikes == 1
	_apply_boost("MAGNET")
	_spawn_boost(px, -70.0, "SHIELD")
	var boost_ok: bool = magnet_t > 0.0 and boosts.size() >= 1
	var fx_before := fx.size()
	_spawn_fx("combo", px, PLAYER_Y)
	var fx_ok: bool = fx.size() == fx_before + 1 and str(fx[fx.size() - 1].kind) == "combo"
	_advance(1.0 / 60.0)
	fx_ok = fx_ok and fx.size() >= 1
	print("STRIKE_TEST shield=%s hauled=%s healed=%s boost=%s fx=%s" % [str(shield_ok), str(hauled), str(healed), str(boost_ok), str(fx_ok)])
	print("STRIKES_OK stumbles, haul-up, recovery, boosts and fx work" if shield_ok and hauled and healed and boost_ok and fx_ok else "STRIKES_FAIL")
	get_tree().quit()

func _run_passive_test() -> void:
	# five seconds of nothing must score nothing, or the one verb is drift
	state = "run"
	for f in 300:
		_advance(1.0 / 60.0)
	print("PASSIVE_TEST score=%d chain=%d" % [score, chain])
	print("PASSIVE_OK nothing scored without input" if score == 0 else "PASSIVE_FAIL passive play scored")
	get_tree().quit()

func _run_gate_test() -> void:
	# twin-hoop fork: left pays +150 exactly, right banks DOUBLE even while diving, a miss costs nothing
	state = "run"
	score = 0
	chain = 4
	strikes = 0
	diving = false
	engaged = 1.6
	px = 180.0
	target_x = px
	gates.clear()
	gates.append({"y": PLAYER_Y - 40.0, "py": PLAYER_Y - 40.0, "consumed": false})
	_advance(1.0 / 60.0)
	var left_ok: bool = score == 150 and strikes == 0 and chain == 4
	score = 0
	chain = 4
	diving = true
	px = 540.0
	target_x = px
	double_t = 0.0
	gates.clear()
	gates.append({"y": PLAYER_Y - 40.0, "py": PLAYER_Y - 40.0, "consumed": false})
	_advance(1.0 / 60.0)
	var right_ok: bool = double_t > 9.0 and strikes == 0
	diving = false
	score = 0
	chain = 4
	strikes = 0
	double_t = 0.0
	boosts_taken = 0
	px = W * 0.5
	target_x = px
	gates.clear()
	gates.append({"y": PLAYER_Y - 40.0, "py": PLAYER_Y - 40.0, "consumed": false})
	_advance(1.0 / 60.0)
	var miss_ok: bool = score == 0 and strikes == 0 and chain == 4 and double_t == 0.0 and boosts_taken == 0
	print("GATE_TEST left=%s right=%s miss=%s" % [str(left_ok), str(right_ok), str(miss_ok)])
	print("GATE_OK twin hoops pay, bank, or pass free" if left_ok and right_ok and miss_ok else "GATE_FAIL")
	get_tree().quit()

func _run_hazard_test() -> void:
	# Deterministic hazard witness: one placed hazard at a time, one frame, exact cause/dead outcomes.
	# Session-free uses session_runs=1 so each kind pays its real strike; first-touch free paths are separately asserted.
	state = "run"
	session_runs = 1
	var results := {}
	# Branch hit, real strike.
	strikes = 0
	invuln_t = 0.0
	shield_t = 0.0
	invuln_t = 0.0
	px = 360.0
	target_x = px
	hazard_touched["branch"] = 1
	decks.clear()
	decks.append({"x": 300.0, "y": PLAYER_Y - 10.0, "prev": PLAYER_Y - 10.0, "w": 120.0, "h": 20.0, "kind": "branch", "branch": 1, "w0": 120.0, "x0": 300.0, "seed": 0.0, "dead": false})
	var bret := _advance(1.0 / 60.0)
	results["branch"] = strikes == 1 and dead_cause.begins_with("YOU SNAGGED A BRANCH") and not bret
	# Branch shrink: width must decrease as bk rises, while still collidable.
	strikes = 0
	invuln_t = 0.0

	t = 20.0
	px = 700.0
	target_x = px
	decks.clear()
	decks.append({"x": 0.0, "y": PLAYER_Y - 400.0, "prev": PLAYER_Y - 400.0, "w": 200.0, "w0": 200.0, "h": 20.0, "kind": "branch", "branch": 1, "x0": 0.0, "seed": 0.0, "dead": false})
	_advance(1.0 / 60.0)
	results["branch_shrink"] = float(decks[0].w) < 200.0
	# Bird hit and bird miss-by-x.
	strikes = 0
	invuln_t = 0.0
	shield_t = 0.0
	invuln_t = 0.0
	px = 360.0
	target_x = px
	hazard_touched["bird"] = 1
	decks.clear()
	decks.append({"x": 337.0, "base_x": 337.0, "y": PLAYER_Y - 10.0, "prev": PLAYER_Y - 10.0, "w": 46.0, "h": 38.0, "kind": "bird", "branch": 0, "phase": 0.0, "seed": 0.0, "dead": false})
	_advance(1.0 / 60.0)
	results["bird"] = strikes == 1 and dead_cause.begins_with("A DROPPED BIRD HIT YOU")
	strikes = 0
	invuln_t = 0.0
	px = 360.0
	target_x = px
	decks.clear()
	decks.append({"x": 500.0, "base_x": 500.0, "y": PLAYER_Y - 10.0, "prev": PLAYER_Y - 10.0, "w": 46.0, "h": 38.0, "kind": "bird", "branch": 0, "phase": 0.0, "seed": 0.0, "dead": false})
	_advance(1.0 / 60.0)
	results["bird_miss"] = strikes == 0
	# Duck hit.
	strikes = 0
	invuln_t = 0.0
	shield_t = 0.0
	invuln_t = 0.0
	px = 360.0
	target_x = px
	hazard_touched["duck"] = 1
	decks.clear()
	decks.append({"x": 330.0, "base_x": 330.0, "y": PLAYER_Y - 10.0, "prev": PLAYER_Y - 10.0, "w": 60.0, "h": 34.0, "kind": "duck", "branch": 0, "phase": 0.0, "seed": 0.0, "dead": false})
	_advance(1.0 / 60.0)
	results["duck"] = strikes == 1 and dead_cause.begins_with("A SPACE DUCK GOT YOU")
	# Missile upward swept crossing must strike once, and a lateral miss must not.
	strikes = 0
	invuln_t = 0.0
	shield_t = 0.0
	invuln_t = 0.0
	px = 360.0
	target_x = px
	hazard_touched["missile"] = 1
	missiles.clear()
	missiles.append({"x": 360.0, "y": PLAYER_Y + 80.0, "py": PLAYER_Y + 80.0, "vx": 0.0, "vy": -9600.0, "track_t": 0.0, "track_cap": 0.0, "kind": "missile", "partial": 0, "age": 0.0})
	_advance(1.0 / 60.0)
	results["missile_swept"] = strikes == 1 and dead_cause.begins_with("A MISSILE GOT YOU")
	strikes = 0
	invuln_t = 0.0
	px = 360.0
	target_x = px
	missiles.clear()
	missiles.append({"x": 560.0, "y": PLAYER_Y + 80.0, "py": PLAYER_Y + 80.0, "vx": 0.0, "vy": -9600.0, "track_t": 0.0, "track_cap": 0.0, "kind": "missile", "partial": 0, "age": 0.0})
	_advance(1.0 / 60.0)
	results["missile_miss"] = strikes == 0
	# Ghost-overlap: a missile that crossed in an earlier frame (now above the band, py above too) must not strike on x-overlap alone.
	strikes = 0
	invuln_t = 0.0
	shield_t = 0.0
	px = 360.0
	target_x = px
	missiles.clear()
	missiles.append({"x": 360.0, "y": PLAYER_Y - 200.0, "py": PLAYER_Y - 200.0, "vx": 0.0, "vy": -120.0, "track_t": 0.0, "track_cap": 140.0, "kind": "missile", "partial": 0, "age": 0.0})
	_advance(1.0 / 60.0)
	results["missile_ghost"] = strikes == 0
	# Partial lock expiry: after track window, velocity stays frozen even if player teleports.
	missiles.clear()
	missiles.append({"x": 200.0, "y": PLAYER_Y + 300.0, "py": PLAYER_Y + 300.0, "vx": 0.0, "vy": -120.0, "track_t": 0.0, "track_cap": 140.0, "kind": "missile", "partial": 1, "age": 0.0})
	px = 650.0
	target_x = px
	_advance(1.0 / 60.0)
	results["partial_ballistic"] = missiles.size() > 0 and absf(float(missiles[0].vx)) < 0.001
	# UFO overlap is transit only: no strike path exists for ufos.
	strikes = 0
	invuln_t = 0.0
	shield_t = 0.0
	invuln_t = 0.0
	px = 360.0
	target_x = px
	ufos.clear()
	ufos.append({"x": 360.0, "y": 84.0, "vx": 280.0, "age": 0.0, "drop_x": 360.0, "dropped": true, "lock_popup": true, "aiming": false})
	_advance(1.0 / 60.0)
	results["ufo_peaceful"] = strikes == 0
	var all_ok := true
	for k in results:
		all_ok = all_ok and bool(results[k])
	print("HAZARD_TEST branch=%s branch_shrink=%s bird=%s bird_miss=%s duck=%s missile_swept=%s missile_miss=%s missile_ghost=%s partial_ballistic=%s ufo=%s" % [str(results.get("branch", false)), str(results.get("branch_shrink", false)), str(results.get("bird", false)), str(results.get("bird_miss", false)), str(results.get("duck", false)), str(results.get("missile_swept", false)), str(results.get("missile_miss", false)), str(results.get("missile_ghost", false)), str(results.get("partial_ballistic", false)), str(results.get("ufo_peaceful", false))])
	print("HAZARDS_OK hazards telegraph, collide, and expire honestly" if all_ok else "HAZARDS_FAIL")
	get_tree().quit()

func _run_pointer_test() -> void:
	state = "run"
	var worst := 0.0
	var samples := 0
	for spot in [140.0, 360.0, 580.0, 260.0]:
		var ev := InputEventMouseMotion.new()
		ev.position = Vector2(spot, 600.0)
		_input(ev)
		for f in 40:
			_advance(1.0 / 60.0)
		var gap := absf(px - spot)
		worst = maxf(worst, gap)
		samples += 1
		print("POINTER_SPOT want=%.0f ring=%.0f gap=%.1f" % [spot, px, gap])
	print("POINTER_TEST samples=%d target=%.1f ring=%.1f worst_gap=%.1f" % [samples, target_x, px, worst])
	print("POINTER_OK ring follows the pointer" if worst < 14.0 else "POINTER_FAIL ring does not follow the pointer")
	get_tree().quit()

func _run_sim(n: int) -> void:
	sim_mode = true
	var results := []
	for mode in [0, 1, 2, 3, 4]:
		var label: String = ["NAIVE", "ORACLE", "HUMAN", "ALWAYS_OPEN", "FIRST_TIMER"][mode]
		results.append(_simulate(n, label, mode))
	var h: Dictionary = results[2]
	print("BAND floor=%.1f human_median=%.1f human_share_20_40=%.1f%% oracle_survival=%.1f%% always_open=%.1f first_timer_median=%.1f first_timer_share=%.1f%%" % [
		FLOOR_S, h["median"], h["share"], results[1]["survival"], results[3]["median"], results[4]["median"], results[4]["share"]])
	get_tree().quit()

func _simulate(n: int, label: String, mode: int) -> Dictionary:
	var lengths: Array = []
	var cell_len := [[], [], [], [], []]
	var cell_strikes := [0, 0, 0, 0, 0]
	var cell_runs := [0, 0, 0, 0, 0]
	var tot_strikes := 0
	var tot_boosts := 0
	var tot_score := 0
	var tot_catches := 0
	var tot_bestchain := 0
	var fb_sum := 0.0
	var fb_n := 0
	for i in n:
		rng.seed = 1000 + i
		prng.seed = 7000 + i
		_reset_run()
		strikes_taken = 0
		boosts_taken = 0
		session_seconds = 0.0
		session_over = false
		# stratified: cycle the mutation by seed so every cell gets runs, at settled difficulty
		# FIRST_TIMER (mode 4) instead runs the shipped gentle first runs: diff*0.55 for run<3
		run_index = (i % 3) if mode == 4 else 3
		run_count = 0 if mode == 4 else 4
		mutation = "" if mode == 4 else ["GOLDEN HOUR", "EMBER RAIN", "CROSSWIND", "DECK CARNIVAL", "THICK FOG"][i % 5]
		if mutation == "DECK CARNIVAL":
			next_deck_at = 1100.0
		bob_t = 0.0
		react_s = 0.0
		aim_jitter = 0.0
		var ft_aim_off := 0.0
		var ft_refresh := 0
		var ft_target := -1.0
		if mode == 2:
			# each simulated player has their own reaction speed and aim
			react_s = prng.randf_range(0.20, 0.45)
			aim_jitter = prng.randf_range(10.0, 45.0)
		elif mode == 4:
			# confused newcomer: slow reactions, one persistent aim offset for the whole run
			react_s = prng.randf_range(0.35, 0.70)
			ft_aim_off = prng.randf_range(-70.0, 70.0)
		var steps := 0
		while steps < 240 * 60:
			if mode != 0:
				engaged = 1.6
			match mode:
				0:
					target_x = W * 0.5
				3, 2:
					target_x = _policy_x()
				4:
					ft_refresh -= 1
					if ft_refresh <= 0 or ft_target < 0.0:
						ft_refresh = 15  # ~4 Hz at 60 steps/s: a newcomer re-aims slowly
						ft_target = clampf(_policy_x() + ft_aim_off, 40.0, W - 40.0)
					target_x = ft_target
				_:
					target_x = _policy_x()
			if _advance(DT):
				break
			steps += 1
		lengths.append(t)
		tot_score += score
		tot_catches += run_catches
		tot_bestchain += best_chain
		cell_len[i % 5].append(t)
		cell_strikes[i % 5] += strikes_taken
		cell_runs[i % 5] += 1
		tot_strikes += strikes_taken
		tot_boosts += boosts_taken
		if first_boost_t >= 0.0:
			fb_sum += first_boost_t
			fb_n += 1
	var s := lengths.duplicate()
	s.sort()
	var med: float = s[int(s.size() * 0.5)]
	var p10: float = s[int(s.size() * 0.10)]
	var p90: float = s[int(s.size() * 0.90)]
	var inband := 0
	var survived := 0
	var mean := 0.0
	for v in s:
		mean += v
		if v >= 239.9:
			survived += 1
		if v >= 20.0 and v <= 40.0:
			inband += 1
	mean /= float(s.size())
	var share := 100.0 * inband / s.size()
	var surv_pct := 100.0 * survived / s.size()
	var med_note := "=>240 (cap)" if survived * 2 > s.size() else "%.2f" % med
	var mut_names := ["CROSSWIND", "EMBER RAIN", "THICK FOG", "GOLDEN HOUR", "DECK CARNIVAL"]
	for ci in 5:
		var cl: Array = cell_len[ci].duplicate()
		cl.sort()
		var cmed: float = cl[int(cl.size() * 0.5)] if cl.size() > 0 else 0.0
		print("MUT %s %s median=%.2f strikes=%.2f n=%d" % [label, mut_names[ci], cmed, float(cell_strikes[ci]) / float(maxi(cell_runs[ci], 1)), cl.size()])
	print("SIM %s n=%d mean=%.2f p10=%.2f median=%s p90=%.2f share_20_40=%.1f%% survived_240s=%.1f%% strikes=%.2f boosts=%.2f first_boost=%.1f score=%.0f catches=%.1f best_chain=%.1f" % [
		label, s.size(), mean, p10, med_note, p90, share, surv_pct, float(tot_strikes) / float(maxi(n, 1)), float(tot_boosts) / float(maxi(n, 1)), fb_sum / float(maxi(fb_n, 1)) if fb_n > 0 else -1.0, float(tot_score) / float(maxi(n, 1)), float(tot_catches) / float(maxi(n, 1)), float(tot_bestchain) / float(maxi(n, 1))])
	return {"mean": mean, "p10": p10, "median": med, "p90": p90, "share": share, "survival": surv_pct}

func _reset_run_state() -> void:
	# the one per-run reset: _restart (human) and _reset_run (sim/tests) both call this,
	# then apply only their own extras — a new per-run field can never diverge between them
	t = 0.0
	speed = 340.0 * FALL_SCALE
	score = 0
	chain = 0
	best_chain = 0
	dead = false
	run_catches = 0
	px = W * 0.5
	target_x = W * 0.5
	last_gap_x = W * 0.5
	wall_y = 140.0
	dist_since_deck = 0.0
	next_deck_at = 1500.0  # carnival-shortened just below, once mutation is picked
	catches = []
	decks = []
	spawn_catch = 0.0
	popups.clear()
	strikes = 0
	invuln_t = 0.0
	stumble_t = 0.0
	stagger_x = 0.0
	stagger_y = 0.0
	last_hit_tint = Color(0, 0, 0, 0)
	shield_t = 0.0
	magnet_t = 0.0
	slow_t = 0.0
	surge_t = 0.0
	engaged = 0.0
	double_t = 0.0
	boosts = []
	gates = []
	gate_t = 26.0
	bargains = []
	bargain_t = 20.0
	ufos = []
	ufo_t = 15.0
	missiles = []
	missile_t = 34.0
	partial_missile_t = 48.0
	branch_intro_shown = false
	hazard_touched = {"branch": 0, "ufo": 0, "bird": 0, "duck": 0, "missile": 0}
	wind_dir = 0.0
	wind_t = 0.0
	fog_surge_t = 0.0
	fog_surging = false
	boost_spawn_t = 9.0
	sparks = []
	fx = []
	opening_stage = 0
	first_boost_t = -1.0
	mutation = _pick_mutation()
	deck_spawns = 0
	deck_touched = 0
	if mutation == "DECK CARNIVAL":
		next_deck_at = 1100.0
	bob_t = 0.0

func _reset_run() -> void:
	if not sim_mode and not _test_session and run_index == 0:
		tut_step = 0
		tut_anchor = -1.0
		tut_hold = 0.0
	window_flash = 0.0
	_reset_run_state()
	banner_t = 0.0 if sim_mode else 2.2


func _strike(cause: String, hit_x := -9999.0) -> bool:
	# one hit: shield absorbs it, otherwise a strike. Returns true when hauled up (3rd).
	# Cause is carried ON the figure at the hit instant: fog = blue-grey tint + downward stagger;
	# hazard = warm tint + lateral stagger away from the hazard centre. Shield absorb is violet,
	# centred and stagger-free.
	var is_fog := cause.begins_with("THE FOG")
	var push_back := 400.0 if is_fog else 150.0
	var lateral_dir := 1.0
	if hit_x > -9000.0:
		lateral_dir = 1.0 if px >= hit_x else -1.0
	shake_dir = -1.0 if is_fog else lateral_dir
	if is_fog:
		stagger_x = 0.0
		stagger_y = push_back * 0.025
	else:
		stagger_x = lateral_dir * push_back * 0.025
		stagger_y = 0.0
	if shield_t > 0.0:
		shield_t = 0.0
		invuln_t = 1.2
		# shield vs fog still buys distance; shield vs hazard buys none — the hazard crumbles instead
		wall_y -= 320.0 if is_fog else 0.0
		last_hit_tint = Color(0.75, 0.62, 1.0, (0.30 / 0.45) * 0.55)
		stagger_x = 0.0
		stagger_y = 0.0
		popups.append({"x": px, "y": PLAYER_Y - 130.0, "t": 0.0, "text": "SHIELD SAVED YOU!", "chain": 0})
		if not sim_mode:
			flash = 0.30
			shake = 8.0
			_play_shield_down()
		return false
	strikes += 1
	strikes_taken += 1
	chain = 0
	invuln_t = 1.4
	stumble_t = 0.55
	# split pushback: fog strikes buy real distance; hazard strikes barely — clipping hazards no longer farms fog relief
	wall_y -= push_back
	last_hit_tint = Color(0.55, 0.63, 0.78, 0.55) if is_fog else Color(1.0, 0.42, 0.32, 0.15)
	if not sim_mode:
		flash = 0.45
		shake = 12.0
		_play_stumble()
	popups.append({"x": px, "y": PLAYER_Y - 130.0, "t": 0.0, "text": "STUMBLE %d/3" % strikes, "chain": 0})
	if strikes >= 3:
		dead_cause = cause + " · HAULED UP"
		return true
	dead_cause = cause
	return false

func _spawn_boost(x: float, y: float, forced: String) -> void:
	var kinds := ["MAGNET", "SHIELD", "DOUBLE", "SLOW", "SURGE", "NOVA"]
	var kind: String = forced if forced != "" else kinds[rng.randi_range(0, kinds.size() - 1)]
	boosts.append({"x": x, "y": y, "py": y, "kind": kind})

func _spawn_fx(kind: String, x: float, y: float) -> void:
	# transparent event overlays: spawned in _advance, drawn only in _draw, aged out in _advance
	var spec := {"combo": 0.55, "boost_magnet": 0.70, "boost_shield": 0.70, "boost_double": 0.70, "boost_slow": 0.70, "boost_surge": 0.70, "boost_nova": 0.80, "heal": 0.70, "skyline": 0.90}
	fx.append({"kind": kind, "x": x, "y": y, "t": 0.0, "life": float(spec.get(kind, 0.60))})
	if fx.size() > 24:
		fx.pop_front()

func _apply_boost(kind: String) -> void:
	boosts_taken += 1
	_spawn_fx("boost_" + kind.to_lower(), px, PLAYER_Y)
	if first_boost_t < 0.0:
		first_boost_t = t
	match kind:
		"MAGNET": magnet_t = 8.0
		"SLOW": slow_t = 5.0
		"SURGE": surge_t = 4.0
		"SHIELD": shield_t = 12.0
		"DOUBLE": double_t = 10.0
		"NOVA": _nova_burst()
	popups.append({"x": px, "y": PLAYER_Y - 150.0, "t": 0.0, "text": kind + "!", "chain": 0})
	if not sim_mode:
		_play_boost(kind)
		snap_fx = 0.30
		snap_hit = true

func _nova_burst() -> void:
	var gained := 0
	for c in catches:
		var v := 25 if c.get("gold", false) else 10
		if mutation == "GOLDEN HOUR":
			v = 50 if c.get("gold", false) else 5
		if double_t > 0.0:
			v *= 2
		score += v
		gained += v
		run_catches += 1
		total_catches += 1
		wall_y = maxf(-2600.0, wall_y - CATCH_FOG_PUSH)
		_credit_window(px, PLAYER_Y)
	catches.clear()
	if gained == 0:
		gained = 25
		score += 25
	if not sim_mode:
		popups.append({"x": px, "y": PLAYER_Y - 205.0, "t": 0.0, "text": "+%d NOVA!" % gained, "chain": 0})  # above scaled shield arc (r96) + popup rise
	window_flash = 0.8

func _credit_window(wx: float, wy: float) -> void:
	if window_lit >= 24:
		window_progress = 0
		return
	window_progress += 1
	if window_progress >= WINDOW_CATCHES:
		window_progress = 0
		window_lit += 1
		window_flash = 0.8
		unlocked = maxi(unlocked, mini(RULES.size(), 1 + window_lit / 3))
		_spawn_fx("skyline", wx, wy)
		if not sim_mode:
			_play_heal()
	else:
		window_flash = maxf(window_flash, 0.20)

func _pick_mutation() -> String:
	if run_count < 2:
		return ""
	match (run_count - 2) % 5:
		0: return "CROSSWIND"
		1: return "EMBER RAIN"
		2: return "THICK FOG"
		3: return "GOLDEN HOUR"
		_: return "DECK CARNIVAL"

func _hazard_in_band() -> bool:
	# Shared lethal-hazard presence for choice systems. UFOs are non-lethal transit and do not suppress.
	for d in decks:
		if not bool(d.get("dead", false)) and d.y > -500.0 and d.y < PLAYER_Y:
			return true
	for m in missiles:
		if m.y > PLAYER_Y - 500.0 and m.y < PLAYER_Y + 500.0:
			return true
	return false

func _seg_near(a: Vector2, b: Vector2, c: Vector2, r: float) -> bool:
	# distance from a point to the segment an ember travelled this frame
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 <= 0.001:
		return a.distance_to(c) <= r
	var t := clampf((c - a).dot(ab) / len2, 0.0, 1.0)
	return (a + ab * t).distance_to(c) <= r

func _policy_open() -> bool:
	# open the field when a catchable is close ahead
	return _nearest_catch_dy() > 0.0

func _nearest_catch_dy() -> float:
	var best := -1.0
	for c in catches:
		var dy: float = PLAYER_Y - c.y
		var dx: float = abs(c.x - px)
		if dy > 0.0 and dy < 240.0 and dx < 110.0:
			if best < 0.0 or dy < best:
				best = dy
	return best

func _nearest_catch_x() -> float:
	var best := -1.0
	var bx := px
	for b in boosts:
		var bdy: float = PLAYER_Y - b.y
		if bdy > 0.0 and bdy < 520.0:
			best = bdy
			bx = b.x
	for c in catches:
		var dy: float = PLAYER_Y - c.y
		if dy > 0.0 and dy < 700.0:
			if best < 0.0 or dy < best:
				best = dy
				bx = c.x
	return bx

func _policy_x() -> float:
	var wind_lead := wind_dir * 110.0 * react_s if mutation == "CROSSWIND" else 0.0
	# a twin-hoop gate ahead with no deck threat: take the +150 (left) hoop
	if not decks.is_empty():
		pass
	var gate_threat := _hazard_in_band()
	if not gate_threat:
		for g in gates:
			if not g.consumed and g.y > -560.0 and g.y < PLAYER_Y:
				return 180.0
	# any deck ahead that the player could already see?
	var seen_y := 0.0 + speed * react_s
	var threat := false
	for d in decks:
		if bool(d.get("dead", false)):
			continue
		var arr_x := float(d.x)
		var dkind3 := str(d.get("kind", "deck"))
		if dkind3 == "duck":
			arr_x = float(d.get("base_x", d.x)) + sin(t * 1.6 + float(d.get("phase", 0.0))) * 16.0
		elif dkind3 == "bird":
			arr_x = float(d.get("base_x", d.x))
		if arr_x + float(d.w) < 40.0 or arr_x > W - 40.0:
			continue
		if d.y < PLAYER_Y - 10.0 and d.y > seen_y:
			threat = true
			break
	if not threat:
		for m in missiles:
			if m.y > PLAYER_Y and m.y < PLAYER_Y + 560.0 + speed * react_s:
				threat = true
				break
	if not threat:
		return clampf(_nearest_catch_x() - wind_lead, 40.0, W - 40.0)
	# otherwise steer to the lane with the most room before the next deck
	var best_x := px
	var best_clear := -1.0
	var x := 60.0
	while x <= W - 60.0:
		var clear := 1e9
		for d in decks:
			if bool(d.get("dead", false)) or d.y > PLAYER_Y - 10.0:
				continue
			var arr_x2 := float(d.x)
			var dkind4 := str(d.get("kind", "deck"))
			if dkind4 == "duck":
				arr_x2 = float(d.get("base_x", d.x)) + sin(t * 1.6 + float(d.get("phase", 0.0))) * 16.0
			elif dkind4 == "bird":
				arr_x2 = float(d.get("base_x", d.x))
			if x > arr_x2 - 40.0 and x < arr_x2 + float(d.w) + 40.0:
				clear = minf(clear, absf(d.y - PLAYER_Y))
		for m in missiles:
			if m.y < PLAYER_Y - 80.0 or m.y > PLAYER_Y + 560.0:
				continue
			if x > float(m.x) - 52.0 and x < float(m.x) + 52.0:
				clear = minf(clear, absf(float(m.y) - PLAYER_Y))
		if clear > best_clear:
			best_clear = clear
			best_x = x
		x += 20.0
	return clampf(best_x - wind_lead + prng.randf_range(-aim_jitter, aim_jitter), 40.0, W - 40.0)

# ---- drawing -------------------------------------------------------------

var last_catch_t := -10.0

func _play_catch(c: int) -> void:
	if apool.is_empty():
		return
	var ap: AudioStreamPlayer = apool[anew % apool.size()]
	anew += 1
	ap.stream = snd_catch[2 if c >= 4 else (1 if c >= 2 else 0)]
	# pitch ladder: each catch climbs a semitone (cap one octave), a 0.6s gap resets it
	if t - last_catch_t > 0.6:
		c = 0
	last_catch_t = t
	var semi := mini(c, 12)
	ap.pitch_scale = pow(2.0, float(semi) / 12.0) * randf_range(0.98, 1.02)
	ap.play()

func _play_boost(kind: String) -> void:
	# one motif per boost, built from the catch pool: layer, direction, or octave
	if apool.is_empty():
		return
	var ap: AudioStreamPlayer = apool[anew % apool.size()]
	anew += 1
	last_catch_t = t
	match kind:
		"MAGNET":
			ap.stream = snd_catch[2]
			ap.pitch_scale = 1.5
		"SHIELD":
			ap.stream = snd_catch[1]
			ap.pitch_scale = 0.8
		"DOUBLE":
			ap.stream = snd_catch[2]
			ap.pitch_scale = 1.75
			ap.play()
			var ap2: AudioStreamPlayer = apool[anew % apool.size()]
			anew += 1
			ap2.stream = snd_catch[2]
			ap2.pitch_scale = 1.75
			ap2.play()
			return
		"SLOW":
			ap.stream = snd_catch[0]
			ap.pitch_scale = 0.72
		"SURGE":
			ap.stream = snd_catch[2]
			ap.pitch_scale = 1.62
		"NOVA":
			ap.stream = snd_death
			ap.pitch_scale = 1.9
			ap.volume_db = -6.0 if audio_enabled else -86.0
		_:
			ap.pitch_scale = 1.0
	ap.play()

func _play_stumble() -> void:
	# a heavy strike lands low and dull, pitched down — a thud, not a buzz
	_play_catch(0)
	if not apool.is_empty():
		apool[(anew - 1) % apool.size()].pitch_scale = 0.55

func _play_shield_down() -> void:
	# shield broke saving you: two descending pool notes, distinct from the low stumble thud
	if apool.size() < 2:
		return
	var a1: AudioStreamPlayer = apool[anew % apool.size()]
	anew += 1
	a1.stream = snd_catch[1]
	a1.pitch_scale = 0.92
	a1.volume_db = -6.0 if audio_enabled else -86.0
	a1.play()
	var a2: AudioStreamPlayer = apool[anew % apool.size()]
	anew += 1
	a2.stream = snd_catch[0]
	a2.pitch_scale = 0.62
	a2.volume_db = -6.0 if audio_enabled else -86.0
	a2.play()

func _play_ufo_lock() -> void:
	if apool.is_empty():
		return
	var ap: AudioStreamPlayer = apool[anew % apool.size()]
	anew += 1
	ap.stream = snd_catch[2]
	ap.pitch_scale = 1.32
	ap.volume_db = -6.0 if audio_enabled else -86.0
	ap.play()

func _play_hazard_warn(kind: String) -> void:
	if apool.is_empty():
		return
	var ap: AudioStreamPlayer = apool[anew % apool.size()]
	anew += 1
	ap.stream = snd_catch[1] if kind == "missile" else snd_catch[0]
	ap.pitch_scale = 1.25 if kind == "missile" else 0.88
	ap.volume_db = -6.0 if audio_enabled else -86.0
	ap.play()

func _play_heal() -> void:
	# recovery rises through the catch pool instead of borrowing the generic catch sound
	if apool.is_empty():
		return
	var ap: AudioStreamPlayer = apool[anew % apool.size()]
	anew += 1
	last_catch_t = t
	ap.stream = snd_catch[2]
	ap.pitch_scale = 1.5
	ap.volume_db = -6.0 if audio_enabled else -86.0
	ap.play()

func _wire_sdk() -> void:
	if not OS.has_feature("web"):
		return
	var yt = JavaScriptBridge.get_interface("ytgame")
	if yt == null:
		print("SDK absent (itch/CrazyGames build)")
		return
	if yt.game == null:
		print("SDK has no game object")
		return
	yt.game.firstFrameReady()
	yt.game.gameReady()
	print("SDK lifecycle sent")
	if yt.system != null:
		_cb_pause = JavaScriptBridge.create_callback(_on_sdk_pause)
		_cb_resume = JavaScriptBridge.create_callback(_on_sdk_resume)
		_cb_audio = JavaScriptBridge.create_callback(_on_sdk_audio)
		yt.system.onPause(_cb_pause)
		yt.system.onResume(_cb_resume)
		yt.system.onAudioEnabledChange(_cb_audio)
		print("SDK pause/audio wired")

func _on_sdk_pause(_args) -> void:
	# the platform gives a short window on exit: bank this run before pausing
	if state == "run" and not _test_session:
		# catches and lit windows are counted the moment they land, so a pause
		# adds nothing; it only records a best score and writes the save
		if score > best_score:
			best_score = score
			_run_best_ready = true
		var landed := _save_game()
		print("SDK pause saved" if landed else "SDK pause save FAILED")
	else:
		print("SDK pause ignored state=%s" % state)
	set_paused(true)

func _on_sdk_resume(_args) -> void:
	set_paused(false)
	print("SDK resume")

func _on_sdk_audio(args) -> void:
	if args.size() > 0:
		audio_enabled = bool(args[0])
	_apply_mute()
	print("SDK audio_enabled=", audio_enabled)

func _on_save_result(args) -> void:
	if args.size() > 0 and args[0] != null:
		if _on_playables():
			print("SAVE_LOST: rejected ", args[0])
		else:
			print("SAVE_YT rejected: ", args[0])
			_save_local(_pending_payload)
	else:
		print("SAVE_YT ok")

func _on_save_failed(args) -> void:
	print("SAVE_LOST: rejected ", args[0] if args.size() > 0 else "")

func _on_load_failed(args) -> void:
	cloud_ready = true
	cloud_broken = true
	print("LOAD_FAIL: cloud save not read; skipping SDK writes this session")

func _on_load_result(args) -> void:
	if args.size() == 0 or args[0] == null:
		print("LOAD_YT none (new player)")
		cloud_ready = true
		return
	print("LOAD_YT got bytes=", str(args[0]).length())
	cloud_ready = true
	_merge_save(str(args[0]))

func _run_session_test() -> void:
	for i in 5:
		run_catches = 6 + i
		score = 100 * (i + 1)
		best_chain = 3 + i
		_die(true)
	_enter_room()
	print("SESSION_CARD caught=%d best_chain=%d rules=%d" % [session_catches, session_best, unlocked])
	get_tree().quit()

func _daily_seed() -> int:
	var d := Time.get_date_string_from_system()      # YYYY-MM-DD, local
	var n := 0
	for ch in d:
		if ch >= "0" and ch <= "9":
			n = n * 10 + (ch.to_int() % 10)
	return n % 2147483647

func _save_game() -> bool:
	var data := {"total": total_catches, "unlocked": unlocked, "best_chain": best_ever, "best_score": best_score, "windows": window_lit, "window_progress": window_progress, "run_count": run_count, "v": 3, "run_seconds": run_seconds, "next_unlock_s": next_unlock_s, "run_index": run_index, "logbook_i": logbook_i, "day": rng.seed, "day_best": day_best, "prev_day": prev_day, "prev_best": prev_best}
	var payload := JSON.stringify(data)
	if _yt_save(payload):
		return true
	if _on_playables():
		print("SAVE_LOST: no local fallback on Playables")
		return false
	_save_local(payload)
	return true

func _on_playables() -> bool:
	if not OS.has_feature("web"):
		return false
	var yt = JavaScriptBridge.get_interface("ytgame")
	return yt != null and yt.game != null

func _save_local(payload: String) -> void:
	var tmp := "user://catchfall.tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		print("SAVE_FAIL local open error=", FileAccess.get_open_error())
		return
	f.store_string(payload)
	f.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path("user://catchfall.json"))
	if err != OK:
		print("SAVE_FAIL rename error=", err)
		return
	print("SAVE_LOCAL ok bytes=", payload.length())

func _apply_mute() -> void:
	var v := 0.0 if audio_enabled else -80.0
	if bed:
		bed.volume_db = v
	if tension:
		tension.volume_db = -60.0 if not audio_enabled else tension_db
	for a in apool + [adeath, aui]:
		if a:
			a.volume_db = v - 6.0

func _on_score_result(_args) -> void:
	_run_best_ready = false
	print("SCORE_YT ok")

func _on_score_failed(args) -> void:
	_run_best_ready = true
	print("SCORE_YT failed ", args[0] if args.size() > 0 else "")

func _send_score(value: int) -> void:
	if not OS.has_feature("web"):
		return
	var yt = JavaScriptBridge.get_interface("ytgame")
	if yt == null or yt.engagement == null:
		return
	_cb_score = JavaScriptBridge.create_callback(_on_score_result)
	var cb = _cb_score
	var pr = yt.engagement.sendScore({"value": value})
	if pr != null:
		pr.then(cb)
		_cb_score_fail = JavaScriptBridge.create_callback(_on_score_failed)
		pr.catch(_cb_score_fail)
	print("SCORE_YT sent ", value)

func _yt_save(payload: String) -> bool:
	if not OS.has_feature("web"):
		return false
	var yt = JavaScriptBridge.get_interface("ytgame")
	if yt == null or yt.game == null:
		return false
	if cloud_broken or not cloud_ready:
		print("SAVE_SKIPPED: cloud load not settled")
		return false
	_pending_payload = payload
	_cb_save = JavaScriptBridge.create_callback(_on_save_result)
	var cb = _cb_save
	var pr = yt.game.saveData(payload)
	if pr == null:
		return false
	pr.then(cb)
	_cb_save_fail = JavaScriptBridge.create_callback(_on_save_failed)
	var fail = _cb_save_fail
	pr.catch(fail)
	print("SAVE_YT sent bytes=", payload.length())
	return true

func _yt_load() -> void:
	if not OS.has_feature("web"):
		return
	var yt = JavaScriptBridge.get_interface("ytgame")
	if yt == null or yt.game == null:
		return
	_cb_load = JavaScriptBridge.create_callback(_on_load_result)
	var cb = _cb_load
	_cb_load_fail = JavaScriptBridge.create_callback(_on_load_failed)
	var fcb = _cb_load_fail
	var pr = yt.game.loadData()
	if pr != null:
		pr.then(cb)
		pr.catch(fcb)
		print("LOAD_YT requested")

func _apply_save(data: Dictionary, additive: bool) -> void:
	# one save-apply path: additive=true (cloud merge) never downgrades local progress;
	# additive=false (local load) assigns the file's values. Rollover guard is shared.
	total_catches = maxi(total_catches, int(data.get("total", 0))) if additive else int(data.get("total", 0))
	unlocked = maxi(unlocked, int(data.get("unlocked", 1))) if additive else maxi(1, int(data.get("unlocked", 1)))
	best_ever = maxi(best_ever, int(data.get("best_chain", 0))) if additive else int(data.get("best_chain", 0))
	best_score = maxi(best_score, int(data.get("best_score", 0))) if additive else int(data.get("best_score", 0))
	var saved_day := int(data.get("day", 0))
	var saved_day_best := int(data.get("day_best", 0))
	var rolled := saved_day != 0 and saved_day != rng.seed
	if rolled:
		prev_day = saved_day
		prev_best = saved_day_best
		day_best = 0
		window_lit = 0
		window_progress = 0
	else:
		day_best = maxi(day_best, saved_day_best)
		prev_day = int(data.get("prev_day", 0))
		prev_best = int(data.get("prev_best", 0))
		if additive:
			window_lit = clampi(maxi(window_lit, int(data.get("windows", 0))), 0, 24)
			window_progress = maxi(window_progress, int(data.get("window_progress", 0)))
		else:
			window_lit = clampi(int(data.get("windows", 0)), 0, 24)
			window_progress = int(data.get("window_progress", 0))
	run_seconds = maxf(run_seconds, float(data.get("run_seconds", 0.0))) if additive else float(data.get("run_seconds", 0.0))
	run_count = maxi(run_count, int(data.get("run_count", 0))) if additive else int(data.get("run_count", 0))
	next_unlock_s = maxf(next_unlock_s, float(data.get("next_unlock_s", 45.0 if additive else 60.0))) if additive else float(data.get("next_unlock_s", 60.0))
	if not additive:
		run_index = int(data.get("run_index", 0))
		logbook_i = int(data.get("logbook_i", 0))

func _merge_save(text: String) -> void:
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		print("LOAD_YT not a dict")
		return
	_apply_save(data, true)

func _load_game() -> void:
	if _on_playables():
		return
	if not FileAccess.file_exists("user://catchfall.json"):
		print("LOAD none (first run)")
		return
	var f := FileAccess.open("user://catchfall.json", FileAccess.READ)
	if f == null:
		print("LOAD_FAIL error=", FileAccess.get_open_error())
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		print("LOAD_FAIL not a dict")
		return
	_apply_save(data, false)


func _draw() -> void:
	if state == "room":
		_draw_room()
		return
	var cam_scale := 1.0 + 0.045 * zoom_punch
	var cam_origin := Vector2(px, PLAYER_Y)
	draw_set_transform(Vector2(shake * shake_dir * 0.7, -shake * 0.5) + cam_origin * (1.0 - cam_scale), 0.0, Vector2(cam_scale, cam_scale))
	# sky: a smooth gradient that meets the authored strip's own first row
	for i in 64:
		var k := float(i) / 64.0
		var sr := 0.030 + 0.026 * k
		var sg := 0.038 + 0.044 * k
		var sb := 0.075 + 0.052 * k
		if mutation == "GOLDEN HOUR":
			sr += 0.045
			sg += 0.015
			sb -= 0.030
		elif mutation == "THICK FOG":
			sr *= 0.72
			sg *= 0.80
			sb *= 0.88
		draw_rect(Rect2(0, k * H, W, H / 64.0 + 1.0), Color(sr, sg, sb))
	if _sky_strip != null:
		# the authored strip is the whole horizon — sky, stars and skyline — so no
		# blocky towers sit in front of it; the fog above and the falling catchables carry motion
		draw_texture_rect(_sky_strip, Rect2(0.0, H - 540.0, W, 540.0), false)
	# far skyline layer (visual round 6 density capability): dim rooftop silhouettes
	# scrolling at half parallax speed through the quiet mid band, behind embers
	for fi in 14:
		var fw := 90.0 + fmod(float(fi) * 67.0, 120.0)
		var fh := 150.0 + fmod(float(fi) * 53.0, 110.0)
		var fx2 := fmod(float(fi) * 149.0 + bg_scroll * 0.55, W + fw) - fw
		var fy2 := H - 540.0 - fh
		draw_rect(Rect2(fx2, fy2, fw, fh + 540.0), Color(0.075, 0.095, 0.150, 0.62))
		if fi % 3 == 0:
			draw_rect(Rect2(fx2 + fw * 0.3, fy2 - 16.0, fw * 0.4, 16.0), Color(0.075, 0.095, 0.150, 0.62))
		for fw_i in 4:
			var fwx := fx2 + 10.0 + float(fw_i) * fw * 0.22 + fmod(float(fi + fw_i) * 31.0, 10.0)
			var fwy := fy2 + 12.0 + fmod(float(fi * 3 + fw_i) * 37.0, maxf(fh - 24.0, 6.0))
			draw_rect(Rect2(fwx, fwy, 6.0, 8.0), Color(1.0, 0.82, 0.48, 0.80))
	if _sky_mid != null:
		# authored rooftop mid-layer: slow parallax band behind the playfield
		# band sits low behind the authored skyline: full-bleed, dimmed, slow parallax
		var mid_w := W
		var mid_h := mid_w * 423.0 / 1024.0
		var mid_y := H - mid_h
		var mid_off := fmod(bg_scroll * 0.35, mid_w)
		var mid_tint := Color(0.72, 0.78, 0.95, 0.85)
		draw_texture_rect(_sky_mid, Rect2(-mid_off, mid_y, mid_w, mid_h), false, mid_tint)
		draw_texture_rect(_sky_mid, Rect2(mid_w - mid_off, mid_y, mid_w, mid_h), false, mid_tint)
		# v3: the 24-window strip lives in the top HUD (drawn after the scrims).
	for i in 26:
		var sx := fmod(float(i) * 97.0 + bg_scroll * 3.0, W)
		var sy := fmod(float(i) * 211.0 + bg_scroll * 4.6, H)
		draw_rect(Rect2(sx, sy, 2.0, 26.0 + 18.0 * fmod(float(i) * 0.3, 1.0)), Color(0.6, 0.7, 0.9, 0.13))
	# drifting dust motes: slow faint specks filling the quiet mid-frame band (draw-only)
	for i in 22:
		var mx := fmod(float(i) * 173.0 + bg_scroll * 0.9 + sin(t * 0.4 + float(i)) * 12.0, W)
		var my := fmod(float(i) * 307.0 + bg_scroll * 1.3, H)
		draw_circle(Vector2(mx, my), 2.2, Color(0.85, 0.88, 1.0, 0.16))
	if wall_y > -400.0:
		var bot := minf(wall_y, H)
		var wob := sin(t * 1.3) * 4.0
		draw_rect(Rect2(0, 0, W, maxf(0.0, bot)), Color(0.012, 0.015, 0.025, 0.995))
		# moonlit crest so the edge reads as a threat, not a border
		draw_rect(Rect2(0, bot - 3.0 + wob, W, 3.0), Color(0.55, 0.63, 0.78, 0.45))
		for i in 9:
			var wx := i * 80.0 + sin(t * 0.7 + i) * 16.0
			var r := 40.0 + 9.0 * sin(i * 1.7)
			draw_circle(Vector2(wx, bot + wob), r, Color(0.05, 0.06, 0.09, 0.9))
			draw_arc(Vector2(wx, bot + wob), r, PI * 1.05, PI * 1.95, 18, Color(0.45, 0.53, 0.68, 0.22), 2.0)
		for i in 3:
			draw_rect(Rect2(0, bot + 10.0 + i * 26.0, W, 14.0), Color(0.06, 0.07, 0.10, 0.35 - i * 0.09))
		# two collector lanterns ride the fog edge: the pursuer has a face
		for ei in 2:
			var ex := W * 0.5 + float(ei * 2 - 1) * 130.0 + sin(t * 0.9 + float(ei) * 2.1) * 22.0
			draw_circle(Vector2(ex, bot + 30.0), 8.0, Color(1.0, 0.78, 0.42, 0.9))
			draw_circle(Vector2(ex, bot + 30.0), 3.5, Color(1.0, 0.96, 0.82, 0.95))
	for d in decks:
		if bool(d.get("dead", false)):
			continue
		var dkind2 := str(d.get("kind", "deck"))
		if d.y > PLAYER_Y - 320.0 and d.y < PLAYER_Y:
			var warn := clampf(1.0 - absf(d.y - PLAYER_Y) / 320.0, 0.0, 1.0)
			draw_rect(Rect2(d.x - 5.0, d.y - 5.0, d.w + 10.0, d.h + 10.0), Color(1.0, 0.42, 0.32, 0.10 + 0.35 * warn))
		if dkind2 == "branch" and float(d.w) > 4.0:
			var bark := Color(0.23, 0.16, 0.10)
			var bk2 := clampf(float(d.get("bk", 0.0)), 0.0, 1.0)
			draw_rect(Rect2(d.x, d.y + 5.0, d.w, d.h + 8.0), Color(0.02, 0.03, 0.05, 0.55))
			draw_rect(Rect2(d.x, d.y, d.w, d.h), bark)
			draw_rect(Rect2(d.x, d.y, d.w, 4.0), Color(0.35, 0.55, 0.30, 0.9))
			var twig_n := clampi(int(float(d.w) / 70.0), 1, 3)
			for tw in twig_n:
				var tx0 := float(d.x) + 10.0 + float(tw) * maxf(1.0, float(d.w) - 20.0) / maxf(1.0, float(twig_n))
				tx0 = clampf(tx0, float(d.x) + 3.0, float(d.x) + float(d.w) - 3.0)
				draw_line(Vector2(tx0, d.y + 4.0), Vector2(tx0 + 7.0, d.y - 5.0), bark, 2.0)
			var leaf_n := maxi(0, int(float(d.w) / 46.0) - int(bk2 * 3.0))
			for lf in leaf_n:
				var lx2 := float(d.x) + 10.0 + float(lf) * 42.0
				if lx2 < float(d.x) + float(d.w) - 6.0:
					var ly2 := float(d.y) - 2.0 + sin(bob_t * 2.2 + lx2 * 0.08) * 1.5
					draw_circle(Vector2(lx2, ly2), 8.0, Color(0.36, 0.58, 0.30, 0.9))
		elif dkind2 == "duck":
			var dcx := float(d.x) + float(d.w) * 0.5
			var dcy := float(d.y) + float(d.h) * 0.5
			var flap := sin(t * 10.0 + float(d.get("phase", 0.0)) * 3.0) * 5.0
			draw_circle(Vector2(dcx, dcy + 3.0), 24.0, Color(0.82, 0.90, 0.92, 0.95))
			draw_circle(Vector2(dcx + 13.0, dcy - 9.0), 13.0, Color(0.88, 0.94, 0.96, 0.98))
			draw_colored_polygon(PackedVector2Array([Vector2(dcx + 23.0, dcy - 10.0), Vector2(dcx + 34.0, dcy - 6.0), Vector2(dcx + 23.0, dcy - 2.0)]), Color(1.0, 0.62, 0.25))
			draw_arc(Vector2(dcx + 13.0, dcy - 9.0), 16.0, PI * 0.9, PI * 1.9, 16, Color(0.55, 0.72, 0.82, 0.85), 3.0)
			draw_line(Vector2(dcx - 18.0, dcy - 2.0 + flap), Vector2(dcx + 2.0, dcy - 8.0), Color(0.62, 0.74, 0.84, 0.9), 4.0)
		elif dkind2 == "bird":
			var bcx := float(d.x) + float(d.w) * 0.5
			var bcy := float(d.y) + float(d.h) * 0.5
			var bflap := sin(t * 14.0 + float(d.get("phase", 0.0)) * 4.0) * 8.0
			draw_circle(Vector2(bcx, bcy), 17.0, Color(0.45, 0.52, 0.68, 0.98))
			draw_circle(Vector2(bcx + 10.0, bcy - 7.0), 9.0, Color(0.52, 0.60, 0.76, 0.98))
			draw_line(Vector2(bcx - 20.0, bcy - 4.0 + bflap), Vector2(bcx + 2.0, bcy), Color(0.38, 0.45, 0.60, 0.95), 5.0)
			draw_line(Vector2(bcx + 2.0, bcy), Vector2(bcx + 22.0, bcy - 4.0 - bflap), Color(0.38, 0.45, 0.60, 0.95), 5.0)
		else:
			draw_rect(Rect2(d.x, d.y + 5.0, d.w, d.h + 8.0), Color(0.02, 0.03, 0.05, 0.55))
			draw_rect(Rect2(d.x, d.y, d.w, d.h), Color(0.16, 0.18, 0.24))
			draw_rect(Rect2(d.x, d.y, d.w, 3.0), Color(0.62, 0.66, 0.74, 0.85))
			draw_rect(Rect2(d.x, d.y + d.h - 2.0, d.w, 2.0), Color(0.30, 0.34, 0.42, 0.7))
	# UFO transit + aimed drops: beam is the player's 1.1s warning channel.
	for u in ufos:
		var ux := float(u.x)
		var uy := 84.0 + sin(bob_t * 3.0 + ux * 0.03) * 4.0
		if bool(u.get("aiming", false)):
			var awarn := clampf(1.0 - absf(ux - float(u.drop_x)) / (280.0 * 1.1), 0.0, 1.0)
			draw_colored_polygon(PackedVector2Array([Vector2(ux - 34.0, uy + 12.0), Vector2(ux + 34.0, uy + 12.0), Vector2(float(u.drop_x) + 26.0, PLAYER_Y), Vector2(float(u.drop_x) - 26.0, PLAYER_Y)]), Color(0.62, 0.90, 1.0, 0.07 + 0.11 * awarn))
			draw_line(Vector2(ux, uy + 12.0), Vector2(float(u.drop_x), PLAYER_Y), Color(1.0, 0.42, 0.32, 0.25 + 0.55 * awarn), 3.0)
			draw_arc(Vector2(float(u.drop_x), PLAYER_Y), 30.0, 0.0, TAU, 32, Color(1.0, 0.42, 0.32, 0.20 + 0.60 * awarn), 4.0)
		draw_circle(Vector2(ux, uy), 52.0, Color(0.62, 0.66, 0.74, 0.98))
		draw_circle(Vector2(ux, uy + 7.0), 42.0, Color(0.16, 0.18, 0.24, 0.98))
		draw_arc(Vector2(ux, uy - 4.0), 27.0, PI, TAU, 24, Color(0.72, 0.86, 0.94, 0.95), 5.0)
		for li2 in 3:
			var lx3 := ux - 34.0 + float(li2) * 34.0
			var la := 0.45 + 0.55 * (0.5 + 0.5 * sin(t * 6.0 + float(li2) * 2.1))
			draw_circle(Vector2(lx3, uy + 13.0), 5.0, Color(1.0, 0.86, 0.45, la))
	# Missiles: straight navy bodies; partials turn pale while still tracking, white-hot once locked ballistic.
	for m in missiles:
		var mx := float(m.x)
		var my := float(m.y)
		var mcol := Color(0.82, 0.88, 0.94) if int(m.get("partial", 0)) == 1 and float(m.get("track_t", 0.0)) > 0.0 else Color(1.0, 0.72, 0.42)
		draw_colored_polygon(PackedVector2Array([Vector2(mx - 9.0, my + 26.0), Vector2(mx, my - 30.0), Vector2(mx + 9.0, my + 26.0)]), Color(0.30, 0.34, 0.42, 0.98))
		draw_line(Vector2(mx, my + 24.0), Vector2(mx, my + 44.0), mcol, 5.0)
		draw_circle(Vector2(mx, my + 48.0), 7.0 + 2.0 * sin(t * 22.0 + mx), mcol)
	for c in catches:
		# a short falling trail above each ember, so the eye reads motion, not dots
		var tint := 0.94 + 0.06 * sin(c.x * 0.7)
		for k in 5:
			var tk := float(k) / 5.0
			draw_circle(Vector2(c.x, c.y - (float(k) + 1.0) * c.r * 1.15),
				c.r * (0.55 - 0.09 * float(k)),
				Color(1.0, 0.80 * tint, 0.45 * tint, 0.16 * (1.0 - tk)))
		draw_circle(Vector2(c.x, c.y), c.r * 2.1, Color(1.0, 0.78, 0.42, 0.07))
		draw_circle(Vector2(c.x, c.y), c.r * 1.35, Color(1.0, 0.80, 0.45, 0.18))
		if c.get("gold", false):
			draw_arc(Vector2(c.x, c.y), c.r * 1.6, bob_t * 2.4, bob_t * 2.4 + TAU * 0.75, 24, Color(1.0, 0.78, 0.30, 0.8), 3.0)
		draw_circle(Vector2(c.x, c.y), c.r, Color(1.0, 0.72, 0.25) if c.get("gold", false) else Color(1.0, 0.86, 0.55))
		draw_circle(Vector2(c.x - c.r * 0.3, c.y - c.r * 0.35), c.r * 0.35, Color(1.0, 0.97, 0.85, 0.85))
	# boosts: bobbing orbs with a rotating arc and their letter — collect by ring.
	for b in boosts:
		var bp := Vector2(b.x, b.y + sin(bob_t * 5.0 + b.x * 0.05) * 3.0)
		var bcol := Color(0.95, 0.95, 0.95)
		match b.kind:
			"MAGNET": bcol = Color(0.45, 0.85, 1.0)
			"SHIELD": bcol = Color(0.75, 0.62, 1.0)
			"DOUBLE": bcol = Color(1.0, 0.82, 0.35)
			"SLOW": bcol = Color(0.62, 1.0, 0.85)
			"SURGE": bcol = Color(1.0, 0.62, 0.38)
			"NOVA": bcol = Color(1.0, 0.45, 0.55)
		draw_circle(bp, 34.0, Color(bcol.r, bcol.g, bcol.b, 0.16))
		draw_arc(bp, 24.0, bob_t * 2.2, bob_t * 2.2 + TAU * 0.8, 32, Color(bcol.r, bcol.g, bcol.b, 0.85), 3.0)
		draw_circle(bp, 15.0, Color(bcol.r, bcol.g, bcol.b, 0.95))
		draw_circle(bp + Vector2(-5.0, -5.0), 5.0, Color(1.0, 1.0, 1.0, 0.8))
		var letter := "?"
		match b.kind:
			"MAGNET": letter = "M"
			"SHIELD": letter = "S"
			"DOUBLE": letter = "2"
			"SLOW": letter = "T"
			"SURGE": letter = "U"
			"NOVA": letter = "N"
		draw_string(ThemeDB.fallback_font, bp + Vector2(-6.0, 6.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.08, 0.08, 0.12, 0.95))
	# twin-hoop gates: two pass-through hoops, gold +150 (left) vs DOUBLE (right) — numeral labels only
	for g in gates:
		var gy: float = g.y
		var gcol_l := Color(1.0, 0.86, 0.55, 0.85)
		var gcol_r := Color(1.0, 0.82, 0.35, 0.85)
		draw_arc(Vector2(180.0, gy + 45.0), 62.0, 0, TAU, 48, gcol_l, 4.0)
		draw_arc(Vector2(540.0, gy + 45.0), 62.0, 0, TAU, 48, gcol_r, 4.0)
		draw_line(Vector2(W * 0.5, gy), Vector2(W * 0.5, gy + 90.0), Color(0.9, 0.9, 0.95, 0.35), 3.0)
		draw_string(ThemeDB.fallback_font, Vector2(152.0, gy + 42.0), "+150", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, gcol_l)
		draw_string(ThemeDB.fallback_font, Vector2(512.0, gy + 42.0), "x2", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, gcol_r)
	# fog bargain portals: dive-through right portal pushes the fog back; open arc rides the left
	for bg2 in bargains:
		var by: float = bg2.y
		draw_arc(Vector2(540.0, by + 45.0), 62.0, bob_t * 1.5, bob_t * 1.5 + PI * 1.4, 40, Color(0.62, 1.0, 0.80, 0.8), 4.0)
		draw_string(ThemeDB.fallback_font, Vector2(503.0, by + 42.0), "DIVE!", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.62, 1.0, 0.80, 0.9))
		draw_string(ThemeDB.fallback_font, Vector2(128.0, by + 42.0), "OPEN", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1.0, 0.86, 0.55, 0.85))
	# catch sparks fly in the draw pass too
	for s in sparks:
		var sa := clampf(1.0 - s.t / 0.5, 0.0, 1.0)
		draw_circle(Vector2(s.x, s.y), 4.0 * sa + 1.0, Color(1.0, 0.85, 0.5, sa))
	var radius := CATCH_R * (1.45 if magnet_t > 0.0 else 1.0)
	# an ember inside the ring with no snap yet says RELEASE — the invitation that
	# stops a first-timer quitting before their first catch
	var ember_in_ring := false
	for c in catches:
		if Vector2(c.x, c.y).distance_to(Vector2(px, PLAYER_Y)) < CATCH_R * 0.85:
			ember_in_ring = true
			break

	# the ring IS the catch field, so its state has to be unmistakable: bright and
	# breathing while it catches, thin and grey the moment holding closes it
	# floating "+N" on every catch — drawn in the draw pass, where it actually renders
	for pu in popups:
		var pa := clampf(1.0 - pu.t / 1.3, 0.0, 1.0)
		# Banner fix (visual round defects=6): centre long popups inside a clamped box so
		# text never runs off-frame; short popups (+N, SHIELD!) keep their anchored look.
		var pu_text := str(pu.text)
		# Measured-width routing (adversarial A2): char count mispredicts pixels ("STUMBLE 1/3"
		# is 11ch/190px; "+100 NOVA!" is 171px — both >164px anchored box at size 30).
		# In-engine measurement: fallback font size30 widths — +15:51, MAGNET!:135, FOG BACK!:155
		# fit 164px; everything wider routes centred at size 22 in the clamped 640px box.
		var pu_wide30 := ThemeDB.fallback_font.get_string_size(pu_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var pu_long: bool = pu_wide30 > 164.0
		var pu_size := 22 if pu_long else 30
		var pu_w := W - 80.0
		var pu_x := clampf(float(pu.x) - pu_w * 0.5, 24.0, W - 24.0 - pu_w)
		if not pu_long:
			pu_x = clampf(float(pu.x) - 34.0, 16.0, W - 180.0)
			pu_w = 164.0
		draw_string(ThemeDB.fallback_font, Vector2(pu_x, pu.y - 22.0 - pu.t * 62.0), pu_text,
			HORIZONTAL_ALIGNMENT_CENTER if pu_long else HORIZONTAL_ALIGNMENT_LEFT, pu_w, pu_size, Color(1.0, 0.90, 0.55, pa))
	var pulse := 0.5 + 0.5 * sin(t * 4.2)
	if not diving:
		# direction chevrons: a small move is still readable as movement
		var to_target := target_x - px
		if absf(to_target) > 10.0:
			var dir := signf(to_target)
			for k in 3:
				var ax := px + dir * (CATCH_R * 0.55 + 18.0 * float(k))
				draw_colored_polygon(PackedVector2Array([
					Vector2(ax, PLAYER_Y - 12.0), Vector2(ax, PLAYER_Y + 12.0),
					Vector2(ax + dir * 14.0, PLAYER_Y)]), Color(0.75, 0.9, 1.0, 0.35 - 0.08 * k))
		# the flash means exactly one thing: something was caught
		if snap_fx > 0.0 and snap_hit:
			var sf := snap_fx / 0.30
			draw_circle(Vector2(px, PLAYER_Y), CATCH_R * (1.0 + 0.10 * (1.0 - sf)), Color(1.0, 0.92, 0.70, 0.16 * sf))
			draw_arc(Vector2(px, PLAYER_Y), CATCH_R + 26.0 * (1.0 - sf), 0, TAU, 72, Color(1.0, 0.97, 0.82, 0.95 * sf), 12.0)
		var ring_fill := Color(0.35, 0.65, 0.95, 0.05 + 0.03 * pulse)
		var ring_col := Color(0.62, 0.90, 1.0, 0.65 + 0.25 * pulse)
		if magnet_t > 0.0:
			ring_fill = Color(0.45, 0.85, 1.0, 0.10)
			ring_col = Color(0.45, 0.95, 1.0, 0.95)
		elif double_t > 0.0:
			ring_fill = Color(1.0, 0.80, 0.35, 0.10)
			ring_col = Color(1.0, 0.85, 0.45, 0.95)
		draw_circle(Vector2(px, PLAYER_Y), radius, ring_fill)
		# Geometry carries state even when hues collide: MAGNET dashes and DOUBLE's second ring are independent.
		if magnet_t > 0.0:
			for seg in 8:
				var sa2 := float(seg) * TAU / 8.0 + bob_t * 0.8
				draw_arc(Vector2(px, PLAYER_Y), radius, sa2, sa2 + 0.45, 8, Color(0.45, 0.95, 1.0, 0.9), 5.0)
		else:
			draw_arc(Vector2(px, PLAYER_Y), radius, 0, TAU, 64, ring_col, 3.5)
			draw_arc(Vector2(px, PLAYER_Y), radius, 0, TAU, 64, Color(ring_col.r, ring_col.g, ring_col.b, 0.35 + 0.2 * pulse), 8.0)
		if double_t > 0.0:
			draw_arc(Vector2(px, PLAYER_Y), radius * 1.13, 0, TAU, 64, Color(1.0, 0.85, 0.45, 0.8), 3.0)
		if surge_t > 0.0:
			# SURGE sustained geometry (20-lane L7): rotating speed arcs, hue-independent
			for sgi in 3:
				var sga := bob_t * 3.0 + float(sgi) * TAU / 3.0
				draw_arc(Vector2(px, PLAYER_Y), radius * 0.88, sga, sga + 0.7, 8, Color(1.0, 0.62, 0.38, 0.85), 4.0)
	else:
		# dive speed-lines: the world streaks past while the ring is closed
		for li in 7:
			var lx := fmod(float(li) * 173.0 + t * 900.0, W + 40.0) - 20.0
			var ly := fmod(float(li) * 419.0 + t * 1400.0, H)
			draw_line(Vector2(lx, ly), Vector2(lx, ly - 46.0), Color(0.85, 0.92, 1.0, 0.20), 2.0)
		draw_circle(Vector2(px, PLAYER_Y), 46.0, Color(0.85, 0.62, 0.30, 0.10))
		if magnet_t > 0.0:
			for seg in 8:
				var dsa := float(seg) * TAU / 8.0 + bob_t * 0.8
				draw_arc(Vector2(px, PLAYER_Y), 46.0, dsa, dsa + 0.45, 8, Color(0.45, 0.95, 1.0, 0.9), 4.0)
		else:
			draw_arc(Vector2(px, PLAYER_Y), 46.0, 0, TAU, 40, Color(0.95, 0.72, 0.38, 0.85), 4.0)
		if double_t > 0.0:
			draw_arc(Vector2(px, PLAYER_Y), 53.0, 0, TAU, 40, Color(1.0, 0.85, 0.45, 0.8), 3.0)
		if surge_t > 0.0:
			for sgi2 in 3:
				var sga2 := bob_t * 3.0 + float(sgi2) * TAU / 3.0
				draw_arc(Vector2(px, PLAYER_Y), 40.0, sga2, sga2 + 0.7, 8, Color(1.0, 0.62, 0.38, 0.85), 4.0)
		draw_string(ThemeDB.fallback_font, Vector2(0, PLAYER_Y - 118.0), "DIVING",  # clears scaled hair (-71px) AND shield arc top (-96px)
			HORIZONTAL_ALIGNMENT_CENTER, W, 16, Color(1.0, 0.85, 0.55, 0.9))
	# transparent event FX overlays (combos, buffs, heals, skyline stamps) — draw pass only
	for fxd in fx:
		var fk: float = clampf(fxd.t / float(fxd.life), 0.0, 1.0)
		var fa: float = 1.0 - fk
		var fxc := Vector2(float(fxd.x), float(fxd.y))
		match str(fxd.kind):
			"combo":
				var cr := radius * (0.55 + 0.65 * fk)
				draw_arc(fxc, cr, 0.0, TAU, 48, Color(1.0, 0.88, 0.45, fa * 0.85), 4.0)
				draw_arc(fxc, cr * 0.78, 0.0, TAU, 48, Color(1.0, 0.95, 0.70, fa * 0.55), 2.5)
			"heal":
				var heal_r := lerpf(54.0, 30.0, fk)
				for hi in 4:
					var ha := float(hi) * PI * 0.5 + t * 3.0
					var hp := fxc + Vector2(cos(ha), sin(ha)) * heal_r
					var hs := 9.0 * fa + 3.0
					draw_colored_polygon(PackedVector2Array([Vector2(hp.x, hp.y - hs), Vector2(hp.x + hs * 0.35, hp.y), Vector2(hp.x, hp.y + hs), Vector2(hp.x - hs * 0.35, hp.y)]), Color(0.62, 1.0, 0.80, fa))
				var plus_c := fxc + Vector2(0.0, -58.0 - 26.0 * fk)
				draw_line(plus_c + Vector2(-13.0, 0.0), plus_c + Vector2(13.0, 0.0), Color(0.62, 1.0, 0.80, fa), 4.0)
				draw_line(plus_c + Vector2(0.0, -13.0), plus_c + Vector2(0.0, 13.0), Color(0.62, 1.0, 0.80, fa), 4.0)
			"skyline":
				for si2 in 6:
					var sang := -PI * 0.5 + float(si2) * TAU / 6.0 + fk * 1.2
					var srad := 26.0 + 90.0 * fk
					var spp := fxc + Vector2(cos(sang), sin(sang)) * srad
					var ssz := 8.0 * fa + 2.0
					draw_colored_polygon(PackedVector2Array([Vector2(spp.x, spp.y - ssz), Vector2(spp.x + ssz * 0.35, spp.y), Vector2(spp.x, spp.y + ssz), Vector2(spp.x - ssz * 0.35, spp.y)]), Color(1.0, 0.84, 0.42, fa))
			_:
				var bcol := Color(0.95, 0.95, 0.95)
				match str(fxd.kind):
					"boost_magnet": bcol = Color(0.45, 0.85, 1.0)
					"boost_shield": bcol = Color(0.75, 0.62, 1.0)
					"boost_double": bcol = Color(1.0, 0.82, 0.35)
					"boost_slow": bcol = Color(0.62, 1.0, 0.85)
					"boost_surge": bcol = Color(1.0, 0.62, 0.38)
					"boost_nova": bcol = Color(1.0, 0.45, 0.55)
				if str(fxd.kind) == "boost_nova":
					for nsi in 8:
						var nang := float(nsi) * TAU / 8.0 + fk * 0.7
						var ndir := Vector2(cos(nang), sin(nang))
						draw_line(fxc + ndir * lerpf(52.0, 68.0, fk), fxc + ndir * lerpf(90.0, 108.0, fk), Color(bcol.r, bcol.g, bcol.b, fa), 4.0)
				else:
					var br := radius * (0.35 + 0.85 * fk)
					draw_arc(fxc, br, 0.0, TAU, 56, Color(bcol.r, bcol.g, bcol.b, fa), 5.0)
					draw_arc(fxc, br * 1.18, bob_t * 3.0, bob_t * 3.0 + PI * 1.2, 40, Color(bcol.r, bcol.g, bcol.b, fa * 0.7), 3.0)
	# ghost of your best run
	for g in ghost_flashes:
		var ga: float = clampf(g.life / 0.5, 0.0, 1.0) * 0.35
		draw_arc(Vector2(g.x, PLAYER_Y), 26.0 + (1.0 - ga / 0.35) * 18.0, 0, TAU, 24, Color(0.7, 0.85, 1.0, ga), 2.0)
	# falling streak: a tapering wisp above the figure, not a stack of balls
	draw_colored_polygon(PackedVector2Array([
		Vector2(px - 6, PLAYER_Y - 22), Vector2(px + 6, PLAYER_Y - 22),
		Vector2(px + 1.5, PLAYER_Y - 96), Vector2(px - 1.5, PLAYER_Y - 96)]), Color(0.72, 0.82, 1.0, 0.10))
	var fxd := Vector2(px + stagger_x, PLAYER_Y + stagger_y)
	var invuln_phase := invuln_t > 0.0 and sin(bob_t * 16.0) > 0.0
	# Presence scale (visual rounds 2-4): facets + status zones scale about fxd (x1.55, y1.62); BODY damage box unscaled.
	var fig_ps := Vector2(1.86, 1.944)
	# LOW-POLY BLOCKOUT FIGURE (m_3bd72710): the basic-geometry character rebuilt as
	# faceted flat-shaded polygons - same torso proportions as the damage box, same
	# status zones (SLOW chest bars, strike slashes, shield arc) drawn after this
	# block on both paths. The painted sprite is retired from play (asset archived
	# in ../archive/rejected-sprite-2026-12-11/); geometry carries the figure now.
	var leg_a := sin(bob_t * 9.0) * 3.0
	var leg_b := sin(bob_t * 9.0 + PI) * 3.0
	# 20-lane refinement (m_3bd72710): velocity-coupled deformation from existing vars only.
	var fig_lean := clampf((target_x - px) * 0.024, -4.0, 4.0)
	var fig_bob := sin(bob_t * 9.0 + 0.6) * 1.2
	var fig_sy := 1.10 if diving else (1.04 if surge_t > 0.0 else 1.0)
	var lp_dark := Color(0.22, 0.26, 0.38, 0.98)
	var lp_mid := Color(0.32, 0.38, 0.52, 0.98)
	var lp_lit := Color(0.44, 0.52, 0.68, 0.98)
	var lp_rim := Color(0.62, 0.76, 0.98, 0.95)
	var lp_skin := Color(0.82, 0.75, 0.70, 0.98)
	var lp_skin_sh := Color(0.62, 0.55, 0.50, 0.98)
	var lp_hair := Color(0.05, 0.055, 0.085, 0.98)
	var lp_hair_lit := Color(0.30, 0.26, 0.24, 0.9)
	if invuln_phase:
		lp_dark = Color(0.62, 0.74, 0.92, 0.95)
		lp_mid = Color(0.72, 0.82, 0.97, 0.95)
		lp_lit = Color(0.86, 0.91, 1.0, 0.95)
		lp_rim = Color(0.10, 0.12, 0.18, 0.85)
		lp_skin = Color(0.10, 0.12, 0.18, 0.98)
		lp_skin_sh = Color(0.16, 0.19, 0.26, 0.98)
		lp_hair = Color(0.62, 0.74, 0.92, 0.98)
		lp_hair_lit = Color(0.86, 0.91, 1.0, 0.9)
	elif last_hit_tint.a > 0.01:
		var lp_env := clampf(maxf(flash / 0.45, stumble_t / 0.55), 0.0, 1.0) * 0.65
		lp_dark = lp_dark.lerp(last_hit_tint, lp_env)
		lp_mid = lp_mid.lerp(last_hit_tint, lp_env)
		lp_lit = lp_lit.lerp(last_hit_tint, lp_env)
		lp_skin = lp_skin.lerp(last_hit_tint, lp_env)
		lp_hair = lp_hair.lerp(last_hit_tint, lp_env)
		lp_rim = lp_rim.lerp(last_hit_tint, lp_env)
		lp_skin_sh = lp_skin_sh.lerp(last_hit_tint, lp_env)
		lp_hair_lit = lp_hair_lit.lerp(last_hit_tint, lp_env)
	# legs: two tapered facets with alternating bob offsets (falling, weighty)
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((-9) * fig_ps.x, (14) * fig_ps.y), fxd + Vector2((-2) * fig_ps.x, (14) * fig_ps.y), fxd + Vector2((-3) * fig_ps.x, (40 * fig_sy + leg_a) * fig_ps.y), fxd + Vector2((-10) * fig_ps.x, (40 * fig_sy + leg_a) * fig_ps.y)]), lp_mid)
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((2) * fig_ps.x, (14) * fig_ps.y), fxd + Vector2((9) * fig_ps.x, (14) * fig_ps.y), fxd + Vector2((10) * fig_ps.x, (40 * fig_sy + leg_b) * fig_ps.y), fxd + Vector2((3) * fig_ps.x, (40 * fig_sy + leg_b) * fig_ps.y)]), lp_dark)
	# boots: hard blocks grounding the silhouette
	draw_rect(Rect2(fxd.x - 10 * fig_ps.x, fxd.y + (38 * fig_sy + leg_a) * fig_ps.y, 8 * fig_ps.x, 6 * fig_ps.y), lp_dark)
	draw_rect(Rect2(fxd.x + 2 * fig_ps.x, fxd.y + (38 * fig_sy + leg_b) * fig_ps.y, 8 * fig_ps.x, 6 * fig_ps.y), lp_dark)
	# coat skirt: wide flared facets (dark left, lit right) over the legs
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((-19) * fig_ps.x, (22) * fig_ps.y), fxd + Vector2((0) * fig_ps.x, (24 * fig_sy) * fig_ps.y), fxd + Vector2((0) * fig_ps.x, (-2) * fig_ps.y), fxd + Vector2((-10) * fig_ps.x, (-14) * fig_ps.y)]), lp_mid)
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((0) * fig_ps.x, (24 * fig_sy) * fig_ps.y), fxd + Vector2((19) * fig_ps.x, (22) * fig_ps.y), fxd + Vector2((10) * fig_ps.x, (-14) * fig_ps.y), fxd + Vector2((0) * fig_ps.x, (-2) * fig_ps.y)]), lp_dark)
	# torso: centre lit facet + side shadow facet (the damage box lives here)
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((-10) * fig_ps.x, (-14) * fig_ps.y), fxd + Vector2((0) * fig_ps.x, (-2) * fig_ps.y), fxd + Vector2((fig_lean * 0.5) * fig_ps.x, (-16 + fig_bob * 0.5) * fig_ps.y), fxd + Vector2((-6 + fig_lean * 0.5) * fig_ps.x, (-20 + fig_bob) * fig_ps.y)]), lp_lit)
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((0) * fig_ps.x, (-2) * fig_ps.y), fxd + Vector2((10) * fig_ps.x, (-14) * fig_ps.y), fxd + Vector2((6 + fig_lean * 0.5) * fig_ps.x, (-20 + fig_bob) * fig_ps.y), fxd + Vector2((fig_lean * 0.5) * fig_ps.x, (-16 + fig_bob * 0.5) * fig_ps.y)]), lp_mid)
	# rim facet: thin lit edge down the right side
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((10) * fig_ps.x, (-14) * fig_ps.y), fxd + Vector2((19) * fig_ps.x, (22) * fig_ps.y), fxd + Vector2((15) * fig_ps.x, (22) * fig_ps.y), fxd + Vector2((8) * fig_ps.x, (-12) * fig_ps.y)]), lp_rim)
	# arms: simple tapered facets hanging at the sides
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((-21) * fig_ps.x, (-12) * fig_ps.y), fxd + Vector2((-15) * fig_ps.x, (-13) * fig_ps.y), fxd + Vector2((-18) * fig_ps.x, (12) * fig_ps.y), fxd + Vector2((-24) * fig_ps.x, (10) * fig_ps.y)]), lp_mid)
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((15) * fig_ps.x, (-13) * fig_ps.y), fxd + Vector2((21) * fig_ps.x, (-12) * fig_ps.y), fxd + Vector2((24) * fig_ps.x, (10) * fig_ps.y), fxd + Vector2((18) * fig_ps.x, (12) * fig_ps.y)]), lp_dark)
	# neck + head: faceted skin planes (lit left, shadow right)
	draw_rect(Rect2(fxd.x - 3 * fig_ps.x, fxd.y - 24 * fig_ps.y, 6 * fig_ps.x, 9 * fig_ps.y), lp_skin_sh)
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((-9 + fig_lean) * fig_ps.x, (-24) * fig_ps.y), fxd + Vector2((fig_lean) * fig_ps.x, (-36) * fig_ps.y), fxd + Vector2((fig_lean * 0.5) * fig_ps.x, (-20 + fig_bob * 0.5) * fig_ps.y), fxd + Vector2((-9 + fig_lean * 0.5) * fig_ps.x, (-20 + fig_bob * 0.5) * fig_ps.y)]), lp_skin)
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((fig_lean) * fig_ps.x, (-36) * fig_ps.y), fxd + Vector2((9 + fig_lean) * fig_ps.x, (-24) * fig_ps.y), fxd + Vector2((9 + fig_lean * 0.5) * fig_ps.x, (-20 + fig_bob * 0.5) * fig_ps.y), fxd + Vector2((fig_lean * 0.5) * fig_ps.x, (-20 + fig_bob * 0.5) * fig_ps.y)]), lp_skin_sh)
	# hair cap: dark facets + one warm lit facet (lamp side)
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((-11) * fig_ps.x, (-28) * fig_ps.y), fxd + Vector2((-4 + fig_lean) * fig_ps.x, (-42) * fig_ps.y), fxd + Vector2((fig_lean) * fig_ps.x, (-44) * fig_ps.y), fxd + Vector2((2 + fig_lean) * fig_ps.x, (-30) * fig_ps.y)]), lp_hair_lit)
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((-4) * fig_ps.x, (-42) * fig_ps.y), fxd + Vector2((6) * fig_ps.x, (-43) * fig_ps.y), fxd + Vector2((11) * fig_ps.x, (-28) * fig_ps.y), fxd + Vector2((2) * fig_ps.x, (-30) * fig_ps.y)]), lp_hair)
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((-11 + fig_lean) * fig_ps.x, (-28) * fig_ps.y), fxd + Vector2((-2 + fig_lean) * fig_ps.x, (-30) * fig_ps.y), fxd + Vector2((-9 + fig_lean) * fig_ps.x, (-16) * fig_ps.y), fxd + Vector2((-12 + fig_lean) * fig_ps.x, (-20) * fig_ps.y)]), lp_hair)  # side hair leans WITH eyes/brows (adversarial A1)
	draw_colored_polygon(PackedVector2Array([fxd + Vector2((2 + fig_lean) * fig_ps.x, (-30) * fig_ps.y), fxd + Vector2((11 + fig_lean) * fig_ps.x, (-28) * fig_ps.y), fxd + Vector2((12 + fig_lean) * fig_ps.x, (-20) * fig_ps.y), fxd + Vector2((9 + fig_lean) * fig_ps.x, (-16) * fig_ps.y)]), lp_hair)  # side hair leans WITH eyes/brows (adversarial A1)
	# eyes + brows + mouth: larger hard facets so the face reads at phone size (visual rounds 1-4 face-density gap)
	draw_rect(Rect2(fxd.x + (-5.6 + fig_lean) * fig_ps.x, fxd.y - 26.5 * fig_ps.y, 4.2 * fig_ps.x, 3.6 * fig_ps.y), lp_hair)
	draw_rect(Rect2(fxd.x + (1.4 + fig_lean) * fig_ps.x, fxd.y - 26.5 * fig_ps.y, 4.2 * fig_ps.x, 3.6 * fig_ps.y), lp_hair)
	draw_rect(Rect2(fxd.x + (-5.8 + fig_lean) * fig_ps.x, fxd.y - 30.5 * fig_ps.y, 4.6 * fig_ps.x, 1.3 * fig_ps.y), lp_hair)
	draw_rect(Rect2(fxd.x + (1.2 + fig_lean) * fig_ps.x, fxd.y - 30.5 * fig_ps.y, 4.6 * fig_ps.x, 1.3 * fig_ps.y), lp_hair)
	var lp_mouth := Color(0.30, 0.20, 0.20, 0.95) if not invuln_phase else lp_hair
	draw_rect(Rect2(fxd.x + (-1.9 + fig_lean * 0.5) * fig_ps.x, fxd.y - 21.5 * fig_ps.y, 3.8 * fig_ps.x, 1.3 * fig_ps.y), lp_mouth)
	# ember-basket glow at the chest: fills as the next window charges
	if window_lit < 24:
		var bk_glow := 0.25 + 0.75 * clampf(float(window_progress) / float(WINDOW_CATCHES), 0.0, 1.0)
		draw_circle(fxd + Vector2(0.0, -2.0 * fig_ps.y), 11.0 * fig_ps.x, Color(1.0, 0.80, 0.45, 0.10 * bk_glow))
		draw_circle(fxd + Vector2(0.0, -2.0 * fig_ps.y), 5.5 * fig_ps.x, Color(1.0, 0.84, 0.50, 0.30 + 0.55 * bk_glow))
	# her damage box, drawn at exactly collision size: pale outline hugs the cloak,
	# so what touches her is what hurts her (m_52d84712). Violet while shielded.
	var body_col := Color(0.75, 0.62, 1.0, 0.85) if shield_t > 0.0 else Color(0.85, 0.90, 1.0, 0.55)
	draw_rect(Rect2(fxd.x - BODY_HALF_W, fxd.y + BODY_TOP, BODY_HALF_W * 2.0, BODY_BOT - BODY_TOP), body_col, false, 2.0)  # drawn at the figure; collision tests stay at px (stagger offset is visual-only, decays)
	if slow_t > 0.0:
		var slow_a := 0.65 + 0.35 * sin(bob_t * 2.0)
		var slow_col := Color(0.62, 1.0, 0.85, clampf(slow_a, 0.0, 1.0))
		draw_line(fxd + Vector2(-5.0 * fig_ps.x, 6.0 * fig_ps.y), fxd + Vector2(-5.0 * fig_ps.x, 24.0 * fig_ps.y), slow_col, 5.0 * fig_ps.x)
		draw_line(fxd + Vector2(5.0 * fig_ps.x, 6.0 * fig_ps.y), fxd + Vector2(5.0 * fig_ps.x, 24.0 * fig_ps.y), slow_col, 5.0 * fig_ps.x)
	if strikes > 0:
		var slash_alpha := 1.0 if invuln_phase else 0.55
		if stumble_t > 0.0:
			slash_alpha = lerpf(0.55, 1.0, clampf(stumble_t / 0.55, 0.0, 1.0))
		var slash_col := Color(0.085, 0.095, 0.135, slash_alpha) if invuln_phase else Color(1.0, 0.88, 0.70, slash_alpha)
		for si3 in strikes:
			var sx0 := fxd.x + (-18.0 + float(si3) * 7.0) * fig_ps.x
			draw_line(Vector2(sx0, fxd.y + 10.0 * fig_ps.y), Vector2(sx0 + 16.0 * fig_ps.x, fxd.y + 26.0 * fig_ps.y), slash_col, 4.0 * fig_ps.x)
	# shield arc: a rotating violet guard around the figure while Aegis lasts.
	# A just-spent shield flashes full-circle once (flash envelope), unlike silent expiry.
	if shield_t > 0.0:
		var shield_r := 62.0 * fig_ps.x  # scaled WITH figure presence; centre moves to fxd below
		var shield_a := bob_t * 2.0
		draw_arc(fxd, shield_r, shield_a, shield_a + PI * 1.5, 48, Color(0.75, 0.62, 1.0, 0.85), 4.0 * fig_ps.x)
		for tick_i in 2:
			var ta := shield_a + (PI * 1.5 if tick_i == 1 else 0.0)
			var td := Vector2(cos(ta), sin(ta))
			draw_line(fxd + td * (shield_r - 6.0 * fig_ps.x), fxd + td * (shield_r + 6.0 * fig_ps.x), Color(0.75, 0.62, 1.0, 0.9), 3.0 * fig_ps.x)
	elif flash > 0.24 and last_hit_tint.b > 0.9 and last_hit_tint.r > 0.7:
		var spend_k := clampf(flash / 0.30, 0.0, 1.0)
		draw_arc(fxd, 62.0 * fig_ps.x + 20.0 * fig_ps.x * (1.0 - spend_k), 0.0, TAU, 48, Color(0.75, 0.62, 1.0, spend_k * 0.9), 4.0 * fig_ps.x)
	# a four-point star spin on each catch: the figure celebrates in sparks
	if snap_fx > 0.0 and snap_hit:
		var spin_k := 1.0 - snap_fx / 0.30
		for si in 4:
			var ang := t * 14.0 + float(si) * PI * 0.5
			var sp2 := fxd + Vector2(cos(ang) * 66.0 * fig_ps.x, sin(ang) * 66.0 * fig_ps.y)
			var ss := (7.0 * (1.0 - spin_k) + 3.0) * fig_ps.x
			draw_colored_polygon(PackedVector2Array([Vector2(sp2.x, sp2.y - ss), Vector2(sp2.x + ss * 0.35, sp2.y), Vector2(sp2.x, sp2.y + ss), Vector2(sp2.x - ss * 0.35, sp2.y)]), Color(1.0, 0.90, 0.55, clampf(1.0 - spin_k, 0.0, 1.0)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if slow_t > 0.0:
		draw_rect(Rect2(0, 0, W, H), Color(0.45, 0.85, 0.95, 0.07))
	if strikes > 0 or stumble_t > 0.0:
		var va := 0.08 + 0.07 * float(strikes)
		if invuln_t > 0.0 and sin(t * 18.0) > 0.0:
			va += 0.05
		var vc := Color(0.90, 0.25, 0.22, va)
		draw_rect(Rect2(0, 0, W, 26.0), vc)
		draw_rect(Rect2(0, H - 26.0, W, 26.0), vc)
		draw_rect(Rect2(0, 0, 26.0, H), vc)
		draw_rect(Rect2(W - 26.0, 0, 26.0, H), vc)
	if flash > 0.0:
		draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.86, 0.62, flash * 0.10))
	# HUD scrims (visual round 3 typography/defects): quiet dark bands so small text
	# stays legible over embers/rooftop lights; world draws already done above.
	for sci in 12:
		var sa2 := 0.45 * (1.0 - float(sci) / 12.0)
		var sb2 := 0.45 * (float(sci) / 12.0)
		draw_rect(Rect2(0, 184.0 + float(sci) * 4.0, W, 4.0), Color(0.008, 0.012, 0.026, sa2))
		draw_rect(Rect2(0, H - 176.0 + float(sci) * 4.0, W, 4.0), Color(0.008, 0.012, 0.026, sb2))  # bottom feather: weakest at H-176 top, strongest adjacent core; spans 1104..1152
	draw_rect(Rect2(0, 0, W, 184.0), Color(0.008, 0.012, 0.026, 0.45))  # top core 0..184; 5th hudb row (208) sits in feather gradient by design
	draw_rect(Rect2(0, H - 128.0, W, 128.0), Color(0.008, 0.012, 0.026, 0.45))  # bottom: feather 1104..1152 + core 1152..1280 covers H-162..H-78 lines
	var f := ThemeDB.fallback_font
	# v3 HUD budget: window strip + label, three pips, one temporary cue. No score rows, no manual.
	for wi in 24:
		var wcell_x := 28.0 + float(wi) * 27.0
		if wi < window_lit:
			draw_rect(Rect2(wcell_x, 70.0, 22.0, 15.0), Color(1.0, 0.82, 0.48, 0.95))
			if wi == window_lit - 1 and window_flash > 0.0:
				var wf := clampf(window_flash / 0.8, 0.0, 1.0)
				draw_rect(Rect2(wcell_x - 3.0, 67.0, 28.0, 21.0), Color(1.0, 0.88, 0.55, 0.55 * wf))
		else:
			draw_rect(Rect2(wcell_x, 70.0, 22.0, 15.0), Color(0.14, 0.18, 0.28, 0.95))
		if wi == window_lit and window_lit < 24:
			var wk := clampf(float(window_progress) / float(WINDOW_CATCHES), 0.0, 1.0)
			if wk > 0.0:
				draw_rect(Rect2(wcell_x, 70.0, 22.0 * wk, 15.0), Color(1.0, 0.82, 0.48, 0.30 + 0.50 * wk))
	draw_string(f, Vector2(28, 112), "WINDOWS %d / 24" % window_lit, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.80, 0.84, 0.91))
	for si in 3:
		var pip_x := W - 38.0 - float(si) * 28.0
		if si < 3 - strikes:
			draw_circle(Vector2(pip_x, 40.0), 10.0, Color(1.0, 0.82, 0.48, 0.95))
		else:
			draw_arc(Vector2(pip_x, 40.0), 9.0, 0.0, TAU, 24, Color(0.45, 0.50, 0.62, 0.9), 2.5)
	# active boosts draw as ring/figure geometry only (no HUD bars): v3 text budget
	# tonight's run mutation, announced while it still matters
	if banner_t > 0.0 and mutation != "":
		var ba := clampf(banner_t / 2.2, 0.0, 1.0)
		draw_string(f, Vector2(0, 168.0), mutation, HORIZONTAL_ALIGNMENT_CENTER, W, 30, Color(1.0, 0.88, 0.5, ba))
		var sub := ""
		match mutation:
			"CROSSWIND": sub = "THE WIND PUSHES — STEER INTO IT"
			"EMBER RAIN": sub = "EMBER STORM — CATCH FAST"
			"THICK FOG": sub = "THE FOG RUNS HOT — KEEP CATCHING"
			"GOLDEN HOUR": sub = "HALF THE EMBERS ARE GOLD"
			"DECK CARNIVAL": sub = "DECKS COME OFTEN — THREAD THE GAPS"
		if sub != "":
			draw_string(f, Vector2(0, 198.0), sub, HORIZONTAL_ALIGNMENT_CENTER, W, 17, Color(0.85, 0.90, 1.0, ba * 0.85))

	if run_count == 0 and tut_step == 0 and t < FLOOR_S:
		draw_string(f, Vector2(0, 390), "DRAG TO STEER", HORIZONTAL_ALIGNMENT_CENTER, W, 30, Color(1.0, 0.95, 0.75))
	if run_count == 0 and t < 4.0:
		draw_string(f, Vector2(0, H - 54), "CATCH EMBERS — PUSH THE DARK BACK", HORIZONTAL_ALIGNMENT_CENTER, W, 23, Color(1.0, 0.88, 0.5))
	if dead:
		draw_rect(Rect2(0, 0, W, H), Color(0.35, 0.03, 0.05, min(0.35, dead_t * 0.6)))
		draw_rect(Rect2(0, H * 0.42, W, 120), Color(0.06, 0.06, 0.08, 0.85))
		draw_string(f, Vector2(W * 0.5 - 150, H * 0.42 + 52), dead_cause, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1.0, 0.7, 0.7))
		draw_string(f, Vector2(W * 0.5 - 150, H * 0.42 + 92), "retrying %s" % ("now" if dead_t > 0.5 else "in %.1fs" % (0.6 - dead_t)), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.75, 0.75, 0.8))

# ---- room (the habitat layer) -------------------------------------------

func _draw_room() -> void:
	# the room is authored art: one frame at rest, one with her turned toward the
	# rack. The image carries the rack, the clock, the lamp and its falloff, so a
	# tap only crossfades to the second frame for a moment — she reacts, the room
	# does not rearrange itself.
	var f := ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, W, H), Color(0.045, 0.05, 0.068))
	# the scene sits on the card's top edge; the darkness above it is ceiling
	# the darkness above the scene carries the title, so it is not dead space
	draw_string(f, Vector2(0, 128), "N I G H T   S H I F T", HORIZONTAL_ALIGNMENT_CENTER, W, 20, Color(0.42, 0.47, 0.60, 0.85))
	draw_string(f, Vector2(0, 162), "her garage, 3 a.m.", HORIZONTAL_ALIGNMENT_CENTER, W, 16, Color(0.34, 0.38, 0.49, 0.75))
	var rr := Rect2(0.0, 906.0 - W * 0.75, W, W * 0.75)
	if _room_idle != null:
		draw_texture_rect(_room_idle, rr, false)
		if react_t > 0.0 and _room_react != null:
			var k := react_t / 1.4
			var a := clampf(minf(k, 1.0 - k) * 3.0, 0.0, 1.0)
			draw_texture_rect(_room_react, rr, false, Color(1, 1, 1, a))
	if show_summary:
		var sp := Rect2(60, 906, W - 120, 262)
		draw_rect(sp, Color(0.07, 0.08, 0.11, 0.98))
		draw_rect(Rect2(sp.position.x, sp.position.y, 5, sp.size.y), Color(0.42, 0.66, 0.9))
		draw_string(f, sp.position + Vector2(22, 30), "NIGHT SHIFT — SESSION", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.62, 0.78, 0.95))
		draw_string(f, sp.position + Vector2(22, 66), "CAUGHT %d   CHAIN %d" % [session_catches, session_best], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.92, 0.94, 0.97))
		draw_string(f, sp.position + Vector2(22, 96), "WINDOWS %d/24   BEST %d" % [window_lit, best_score], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.78, 0.82, 0.9))
		draw_string(f, sp.position + Vector2(22, 126), "RULES %d OF 8" % unlocked, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.85, 0.72, 0.42))
		draw_string(f, sp.position + Vector2(22, 150), RULES[clampi(logbook_i, 0, mini(unlocked, RULES.size()) - 1)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.80, 0.84, 0.92))
		draw_string(f, sp.position + Vector2(22, 182), "TAP FOR THE NEXT RULE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.55, 0.58, 0.66))
		if prev_best > 0 and prev_day != 0:
			var delta_txt := ""
			if day_best == 0:
				delta_txt = "NEW DAY — YESTERDAY'S BEST %d" % prev_best
			elif day_best >= prev_best:
				delta_txt = "YESTERDAY %d · TODAY %d — BEATEN!" % [prev_best, day_best]
			else:
				delta_txt = "YESTERDAY %d · TODAY %d (−%d TO MATCH)" % [prev_best, day_best, prev_best - day_best]
			draw_string(f, sp.position + Vector2(22, 240), delta_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.80, 0.86, 0.96))
		var next_txt := "NEXT: BEAT YOUR BEST %d" % best_score
		if unlocked < RULES.size():
			next_txt = "NEXT RULE AT %d WINDOWS" % mini(24, unlocked * 3)
		draw_string(f, sp.position + Vector2(22, 214), next_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.68, 0.72, 0.82))
	draw_string(f, Vector2(W * 0.5 - 130, H - 42), "TAP TO GO AGAIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.95, 0.82, 0.55))
