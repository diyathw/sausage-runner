extends Node2D

const PlayerScript = preload("res://scripts/player.gd")
const HazardScript = preload("res://scripts/hazard.gd")

var player: SausagePlayer
var camera: Camera2D
var hud_label: Label
var message_label: Label
var sub_label: Label
var start_panel: ColorRect
var deaths := 0
var elapsed := 0.0
var started := false
var won := false
var respawning := false
var checkpoint := Vector2(120, 450)
var confetti: Array[Dictionary] = []
var flame_phase := 0.0
var sounds: Dictionary = {}
var fire_audio: AudioStreamPlayer

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#160f26"))
	_build_audio()
	_build_level()
	_build_player()
	_build_ui()
	queue_redraw()

func _build_player() -> void:
	player = PlayerScript.new()
	player.position = checkpoint
	player.active = false
	player.popped.connect(_on_player_popped)
	player.jumped.connect(func(): _play_sound("jump", -8.0))
	player.vaulted.connect(func(): _play_sound("vault", -5.0))
	add_child(player)
	camera = Camera2D.new()
	camera.position = Vector2(230, -40)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	camera.limit_left = 0
	camera.limit_right = 5320
	camera.limit_top = 0
	camera.limit_bottom = 540
	player.add_child(camera)

func _build_level() -> void:
	# Platform rectangles: position is their top-left corner.
	var platforms := [
		Rect2(0, 500, 760, 80), Rect2(850, 470, 390, 110), Rect2(1320, 500, 440, 80),
		Rect2(1840, 445, 210, 135), Rect2(2130, 500, 510, 80), Rect2(2710, 455, 260, 125),
		Rect2(3050, 500, 510, 80), Rect2(3650, 440, 220, 140), Rect2(3950, 500, 420, 80),
		Rect2(4460, 465, 270, 115), Rect2(4810, 500, 510, 80),
		Rect2(1080, 340, 45, 130), Rect2(2510, 330, 45, 170), Rect2(3420, 350, 45, 150)
	]
	for rect in platforms:
		_add_platform(rect)

	_add_spikes(Vector2(550, 485), Vector2(96, 30))
	_add_spikes(Vector2(1435, 485), Vector2(110, 30))
	_add_spikes(Vector2(2305, 485), Vector2(132, 30))
	_add_spikes(Vector2(3225, 485), Vector2(100, 30))
	_add_spikes(Vector2(4080, 485), Vector2(120, 30))
	_add_spikes(Vector2(5000, 485), Vector2(125, 30))
	_add_grinder(Vector2(1010, 410), 64.0)
	_add_grinder(Vector2(1990, 390), 62.0)
	_add_grinder(Vector2(2850, 395), 68.0)
	_add_grinder(Vector2(3755, 380), 62.0)
	_add_grinder(Vector2(4595, 410), 62.0)
	# Shorter recovery sections keep a missed jump from erasing too much progress.
	_add_checkpoint(Vector2(950, 390))
	_add_checkpoint(Vector2(2200, 410))
	_add_checkpoint(Vector2(4000, 410))
	_add_goal(Vector2(5215, 430))

func _add_platform(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.position = rect.position + rect.size * 0.5
	body.collision_layer = 1
	body.collision_mask = 1
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	shape_node.shape = shape
	body.add_child(shape_node)
	var fill := Polygon2D.new()
	fill.polygon = PackedVector2Array([
		-rect.size * 0.5, Vector2(rect.size.x * 0.5, -rect.size.y * 0.5), rect.size * 0.5, Vector2(-rect.size.x * 0.5, rect.size.y * 0.5)
	])
	fill.color = Color("#7f3154")
	body.add_child(fill)
	var top := Line2D.new()
	top.points = PackedVector2Array([Vector2(-rect.size.x * 0.5, -rect.size.y * 0.5), Vector2(rect.size.x * 0.5, -rect.size.y * 0.5)])
	top.width = 8.0
	top.default_color = Color("#f59c63")
	body.add_child(top)
	add_child(body)

func _add_spikes(pos: Vector2, hazard_size: Vector2) -> void:
	var hazard := HazardScript.new()
	hazard.position = pos
	add_child(hazard)
	hazard.setup(RunnerHazard.Kind.SPIKES, hazard_size)

func _add_grinder(pos: Vector2, diameter: float) -> void:
	var hazard := HazardScript.new()
	hazard.position = pos
	add_child(hazard)
	hazard.setup(RunnerHazard.Kind.GRINDER, Vector2(diameter, diameter))

func _add_checkpoint(pos: Vector2) -> void:
	var area := Area2D.new()
	area.position = pos
	area.collision_layer = 0
	area.collision_mask = 1
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(36, 180)
	shape_node.shape = shape
	area.add_child(shape_node)
	var pole := Line2D.new()
	pole.points = PackedVector2Array([Vector2(0, 75), Vector2(0, -75)])
	pole.width = 5
	pole.default_color = Color("#f4dca5")
	area.add_child(pole)
	var flag := Polygon2D.new()
	flag.polygon = PackedVector2Array([Vector2(2, -72), Vector2(65, -52), Vector2(2, -32)])
	flag.color = Color("#58d6b4")
	area.add_child(flag)
	area.body_entered.connect(func(body: Node):
		if body == player:
			checkpoint = Vector2(pos.x + 50, 400)
			flag.color = Color("#f8ca65")
			_play_sound("checkpoint", -5.0)
	)
	add_child(area)

func _add_goal(pos: Vector2) -> void:
	var area := Area2D.new()
	area.position = pos
	area.collision_layer = 0
	area.collision_mask = 1
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(80, 150)
	shape_node.shape = shape
	area.add_child(shape_node)
	var sign_label := Label.new()
	sign_label.text = "THE BUN!"
	sign_label.position = Vector2(-56, -100)
	sign_label.add_theme_font_size_override("font_size", 21)
	sign_label.add_theme_color_override("font_color", Color("#f8ca65"))
	area.add_child(sign_label)
	var bun := Polygon2D.new()
	bun.polygon = PackedVector2Array([Vector2(-43, 58), Vector2(-43, -45), Vector2(43, -45), Vector2(43, 58)])
	bun.color = Color("#dc974e")
	area.add_child(bun)
	area.body_entered.connect(func(body: Node):
		if body == player:
			_finish_run()
	)
	add_child(area)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_label = Label.new()
	hud_label.position = Vector2(24, 20)
	hud_label.add_theme_font_size_override("font_size", 22)
	hud_label.add_theme_color_override("font_color", Color("#f8e8c6"))
	layer.add_child(hud_label)

	start_panel = ColorRect.new()
	start_panel.position = Vector2(0, 0)
	start_panel.size = Vector2(960, 540)
	start_panel.color = Color(0.055, 0.03, 0.1, 0.88)
	start_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(start_panel)
	message_label = Label.new()
	message_label.position = Vector2(0, 145)
	message_label.size = Vector2(960, 90)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.text = "SAUSAGE RUSH"
	message_label.add_theme_font_size_override("font_size", 56)
	message_label.add_theme_color_override("font_color", Color("#f05d6c"))
	layer.add_child(message_label)
	sub_label = Label.new()
	sub_label.position = Vector2(0, 240)
	sub_label.size = Vector2(960, 150)
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_label.text = "SPACE / W  jump + wall jump     X / E  toothpick vault\n← →  steer     SHIFT  mustard boost\n\nMore checkpoints + forgiving jumps enabled\nPress SPACE to start"
	sub_label.add_theme_font_size_override("font_size", 21)
	sub_label.add_theme_color_override("font_color", Color("#f8e8c6"))
	layer.add_child(sub_label)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			_restart_run()
		elif not started and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_W):
			_start_run()

func _start_run() -> void:
	started = true
	won = false
	start_panel.visible = false
	message_label.visible = false
	sub_label.visible = false
	player.reset_at(checkpoint)
	_play_sound("start", -7.0)

func _restart_run() -> void:
	deaths = 0
	elapsed = 0.0
	checkpoint = Vector2(120, 450)
	started = true
	won = false
	start_panel.visible = false
	message_label.visible = false
	sub_label.visible = false
	player.reset_at(checkpoint)

func _on_player_popped() -> void:
	if respawning or won:
		return
	deaths += 1
	_play_sound("splatter", -3.0)
	respawning = true
	_make_splatter(player.global_position)
	await get_tree().create_timer(0.42).timeout
	player.reset_at(checkpoint)
	respawning = false

func _finish_run() -> void:
	if won:
		return
	won = true
	_play_sound("finish", -3.0)
	player.active = false
	start_panel.visible = true
	message_label.visible = true
	sub_label.visible = true
	message_label.text = "BUN VOYAGE!"
	sub_label.text = "%.2f seconds  •  %d splats\n\nPress R to run it again" % [elapsed, deaths]
	for i in 70:
		confetti.append({"p": Vector2(randf_range(120, 840), randf_range(-100, 100)), "v": Vector2(randf_range(-60, 60), randf_range(100, 280)), "c": [Color("#f05d6c"), Color("#f8ca65"), Color("#58d6b4")].pick_random()})
	queue_redraw()

func _build_audio() -> void:
	# Tiny synthesized effects keep the game fully self-contained.
	sounds["jump"] = _make_sound(300.0, 610.0, 0.11, 0.34, 0.0)
	sounds["vault"] = _make_sound(125.0, 760.0, 0.25, 0.42, 0.04)
	sounds["splatter"] = _make_sound(145.0, 42.0, 0.30, 0.48, 0.52)
	sounds["checkpoint"] = _make_sound(520.0, 980.0, 0.25, 0.32, 0.0)
	sounds["finish"] = _make_sound(330.0, 1120.0, 0.55, 0.38, 0.0)
	sounds["start"] = _make_sound(180.0, 430.0, 0.16, 0.30, 0.0)
	fire_audio = AudioStreamPlayer.new()
	fire_audio.stream = _make_fire_loop()
	fire_audio.volume_db = -27.0
	add_child(fire_audio)
	fire_audio.play()

func _play_sound(sound_name: String, volume_db: float = 0.0) -> void:
	if not sounds.has(sound_name):
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = sounds[sound_name]
	voice.volume_db = volume_db
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()

func _make_sound(start_hz: float, end_hz: float, duration: float, volume: float, noise_mix: float) -> AudioStreamWAV:
	var rate := 22050
	var sample_count := int(duration * rate)
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	var phase := 0.0
	for i in sample_count:
		var progress := float(i) / float(sample_count)
		var frequency := lerpf(start_hz, end_hz, progress)
		phase += TAU * frequency / float(rate)
		var envelope := sin(progress * PI) * (1.0 - progress * 0.35)
		var pure := sin(phase) + sin(phase * 2.01) * 0.20
		var noisy := randf_range(-1.0, 1.0)
		var sample := clampf(lerpf(pure, noisy, noise_mix) * envelope * volume, -1.0, 1.0)
		bytes.encode_s16(i * 2, int(sample * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = bytes
	return stream

func _make_fire_loop() -> AudioStreamWAV:
	var rate := 22050
	var sample_count := rate * 2
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	var rumble_phase := 0.0
	var crackle := 0.0
	for i in sample_count:
		rumble_phase += TAU * 52.0 / float(rate)
		if randf() < 0.0018:
			crackle = randf_range(0.45, 0.9)
		crackle *= 0.986
		var noise := randf_range(-1.0, 1.0)
		var sample := sin(rumble_phase) * 0.045 + noise * (0.045 + crackle * 0.30)
		bytes.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	stream.data = bytes
	return stream

func _make_splatter(at: Vector2) -> void:
	for i in 18:
		var dot := Polygon2D.new()
		dot.position = at
		dot.polygon = PackedVector2Array([Vector2(-4, -4), Vector2(4, -4), Vector2(4, 4), Vector2(-4, 4)])
		dot.color = Color("#d63c60")
		add_child(dot)
		var tween := create_tween()
		var target := at + Vector2(randf_range(-100, 100), randf_range(-80, 55))
		tween.set_parallel(true)
		tween.tween_property(dot, "position", target, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(dot, "modulate:a", 0.0, 0.5)
		tween.chain().tween_callback(dot.queue_free)

func _process(delta: float) -> void:
	flame_phase += delta
	if started and not won and not respawning:
		elapsed += delta
	hud_label.text = "TIME  %05.2f     SPLATS  %02d     R  restart" % [elapsed, deaths]
	if not confetti.is_empty():
		for bit in confetti:
			bit.p += bit.v * delta
			bit.v.y += 140.0 * delta
	queue_redraw()

func _draw() -> void:
	# Grimy comic-kitchen backdrop inspired by the supplied mood board.
	draw_rect(Rect2(0, 0, 5400, 540), Color("#211a28"))
	for row in 8:
		for col in 60:
			var offset := 45.0 if row % 2 else 0.0
			var tile := Rect2(col * 90.0 + offset, row * 65.0, 86, 61)
			draw_rect(tile, Color("#302733") if (row + col) % 3 else Color("#342a35"))
			draw_line(tile.position + Vector2(0, tile.size.y), tile.end, Color("#17131e"), 3.0)
	draw_rect(Rect2(0, 0, 5400, 34), Color("#11111a"))
	draw_line(Vector2(0, 34), Vector2(5400, 34), Color("#65404a"), 5.0)
	for i in 10:
		var hx := 420.0 + i * 555.0
		draw_line(Vector2(hx, 30), Vector2(hx, 118 + (i % 3) * 24), Color("#14141a"), 8.0)
		draw_arc(Vector2(hx + 18, 120 + (i % 3) * 24), 20, PI, TAU * 0.93, 18, Color("#b4a48f"), 7.0)
	for i in 14:
		var x := float(i * 410 + 95)
		var h := 85.0 + float((i * 37) % 105)
		draw_rect(Rect2(x, 500.0 - h, 125, h), Color("#191722"))
		draw_rect(Rect2(x + 18, 470.0 - h, 36, 70), Color("#28222d"))
		draw_circle(Vector2(x + 88, 480.0 - h), 9.0, Color("#9e3449"))
		draw_circle(Vector2(x + 88, 480.0 - h), 4.0, Color("#ef6a43"))
	var fire_index := 0
	for x in [805.0, 1275.0, 1800.0, 2090.0, 2670.0, 3010.0, 3605.0, 3910.0, 4415.0, 4770.0]:
		var wave := sin(flame_phase * 8.0 + fire_index * 1.7)
		var sway := sin(flame_phase * 5.3 + fire_index) * 7.0
		var tall := 8.0 + wave * 7.0
		draw_circle(Vector2(x, 525), 38.0 + wave * 4.0, Color(0.94, 0.2, 0.08, 0.16))
		# Dark-red outer flame, orange middle, and a hot yellow core.
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 25, 540), Vector2(x - 16, 511 + tall), Vector2(x - 7, 525),
			Vector2(x + sway, 477 - tall), Vector2(x + 8, 520), Vector2(x + 19, 495 + wave * 5), Vector2(x + 27, 540)
		]), Color("#b92832"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 17, 540), Vector2(x - 8, 515), Vector2(x + sway * 0.55, 493 - tall * 0.45),
			Vector2(x + 7, 520), Vector2(x + 16, 507 + wave * 4), Vector2(x + 20, 540)
		]), Color("#f06432"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 8, 540), Vector2(x - 3, 520), Vector2(x + sway * 0.25, 509 - tall * 0.25),
			Vector2(x + 9, 540)
		]), Color("#ffd36a"))
		# Embers loop upward at different rates so the fire never visibly resets together.
		for ember in 3:
			var travel := fmod(flame_phase * (32.0 + ember * 9.0) + fire_index * 13.0 + ember * 23.0, 82.0)
			var ember_x: float = float(x) + sin(flame_phase * 3.0 + ember * 2.1 + fire_index) * (8.0 + ember * 3.0)
			var ember_alpha := clampf(1.0 - travel / 82.0, 0.0, 1.0)
			draw_circle(Vector2(ember_x, 515.0 - travel), 2.5 - ember * 0.35, Color(1.0, 0.48, 0.16, ember_alpha))
		fire_index += 1
	for bit in confetti:
		draw_rect(Rect2(bit.p, Vector2(8, 13)), bit.c)
