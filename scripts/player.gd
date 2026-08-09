class_name SausagePlayer
extends CharacterBody2D

signal popped
signal jumped
signal vaulted

const RUN_SPEED := 245.0
const BOOST_SPEED := 325.0
const JUMP_SPEED := -535.0
const POLE_JUMP_SPEED := -675.0
const GRAVITY := 1180.0
const WALL_JUMP_X := 315.0
const COYOTE_TIME := 0.18
const JUMP_BUFFER_TIME := 0.28

var active := false
var dead := false
var boost := 1.0
var coyote := 0.0
var jump_buffer := 0.0
var facing := 1.0
var spawn_point := Vector2.ZERO
var trail_clock := 0.0
var jump_was_down := false
var run_phase := 0.0
var squash := 0.0
var blink_time := 1.8
var blinking := false
var was_on_floor := false
var pole_was_down := false
var pole_vault_time := 0.0
var pole_cooldown := 0.0
var pole_plant_world := Vector2.ZERO
var pole_buffer := 0.0

func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	# Keep the collision capsule slightly inside the drawn character so near misses
	# feel fair instead of punishing.
	capsule.radius = 11.0
	capsule.height = 40.0
	shape.shape = capsule
	add_child(shape)
	queue_redraw()

func reset_at(where: Vector2) -> void:
	spawn_point = where
	global_position = where
	velocity = Vector2.ZERO
	rotation = 0.0
	dead = false
	visible = true
	active = true
	modulate = Color.WHITE
	jump_was_down = true
	squash = 0.0
	pole_vault_time = 0.0
	pole_cooldown = 0.0
	pole_buffer = 0.0
	queue_redraw()

func kill() -> void:
	if dead:
		return
	dead = true
	active = false
	velocity = Vector2.ZERO
	visible = false
	popped.emit()

func _physics_process(delta: float) -> void:
	if not active or dead:
		return
	var grounded_before_move := is_on_floor()

	var jump_down := Input.is_action_pressed("ui_accept") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	if jump_down and not jump_was_down:
		jump_buffer = JUMP_BUFFER_TIME
	jump_was_down = jump_down
	var pole_down := (
		Input.is_key_pressed(KEY_X) or Input.is_key_pressed(KEY_E)
		or Input.is_physical_key_pressed(KEY_X) or Input.is_physical_key_pressed(KEY_E)
	)
	var pole_pressed := pole_down and not pole_was_down
	pole_was_down = pole_down
	if pole_pressed:
		pole_buffer = 0.20
	pole_cooldown = maxf(0.0, pole_cooldown - delta)
	pole_vault_time = maxf(0.0, pole_vault_time - delta)
	pole_buffer = maxf(0.0, pole_buffer - delta)
	jump_buffer = maxf(0.0, jump_buffer - delta)
	coyote = COYOTE_TIME if is_on_floor() else maxf(0.0, coyote - delta)

	var steer := Input.get_axis("ui_left", "ui_right")
	var boosting := Input.is_key_pressed(KEY_SHIFT)
	var target_speed := (BOOST_SPEED if boosting else RUN_SPEED) + steer * 62.0
	velocity.x = move_toward(velocity.x, target_speed, (920.0 if is_on_floor() else 420.0) * delta)
	facing = signf(velocity.x) if absf(velocity.x) > 1.0 else facing

	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, 720.0)

	var on_wall := is_on_wall_only() and not is_on_floor()
	if on_wall and velocity.y > 110.0:
		velocity.y = 110.0

	# The toothpick pole-vault is a committed, higher jump from the ground.
	if pole_buffer > 0.0 and (is_on_floor() or coyote > 0.0) and pole_cooldown <= 0.0:
		# Anchor the toothpick tip to the floor ahead before launching.
		pole_plant_world = global_position + Vector2(58.0, 23.0)
		velocity.y = POLE_JUMP_SPEED
		velocity.x = maxf(velocity.x, BOOST_SPEED + 35.0)
		pole_vault_time = 0.62
		pole_cooldown = 0.85
		pole_buffer = 0.0
		squash = -0.20
		jump_buffer = 0.0
		coyote = 0.0
		vaulted.emit()

	if jump_buffer > 0.0:
		if coyote > 0.0:
			velocity.y = JUMP_SPEED
			squash = -0.13
			jump_buffer = 0.0
			coyote = 0.0
			jumped.emit()
		elif on_wall:
			var normal := get_wall_normal()
			velocity = Vector2(normal.x * WALL_JUMP_X, JUMP_SPEED * 0.92)
			squash = -0.16
			jump_buffer = 0.0
			jumped.emit()

	move_and_slide()
	if is_on_floor() and not grounded_before_move:
		squash = 0.20
	var pose_target := clampf(-velocity.y / 2600.0, -0.06, 0.10) if not is_on_floor() else 0.0
	squash = move_toward(squash, pose_target, delta * 2.8)
	run_phase += absf(velocity.x) * delta * 0.052
	blink_time -= delta
	if blink_time <= 0.0:
		blinking = not blinking
		blink_time = 0.10 if blinking else randf_range(1.4, 3.1)
	trail_clock += delta
	queue_redraw()
	rotation = lerp_angle(rotation, clampf(velocity.y / 1300.0, -0.22, 0.35), 10.0 * delta)
	if global_position.y > 700.0:
		kill()

func _draw() -> void:
	# Every pose is generated from velocity, keeping the character lively without a sprite sheet.
	var airborne := not is_on_floor()
	var wall_pose := is_on_wall_only() and airborne
	var pole_pose := pole_vault_time > 0.0
	var stride := sin(run_phase) * 10.0 if not airborne else 5.0
	var bob := absf(sin(run_phase)) * 2.0 if not airborne else 0.0
	var scale_x := 1.0 + squash
	var scale_y := 1.0 - squash
	draw_set_transform(Vector2(0, bob), 0.0, Vector2(scale_x, scale_y))

	# Motion smears, legs and arms sit behind the body.
	if absf(velocity.x) > BOOST_SPEED - 30.0 and is_on_floor():
		for i in 3:
			var y := -9.0 + i * 10.0 + sin(run_phase + i) * 2.0
			draw_line(Vector2(-23 - i * 7, y), Vector2(-40 - i * 9, y), Color(0.94, 0.35, 0.32, 0.55 - i * 0.12), 3.0)

	var foot_a := Vector2(-7.0 + stride, 24.0)
	var foot_b := Vector2(7.0 - stride, 24.0)
	if airborne:
		foot_a = Vector2(-11, 17 if velocity.y < 0 else 24)
		foot_b = Vector2(12, 23 if velocity.y < 0 else 18)
	if wall_pose:
		foot_a = Vector2(17, 12)
		foot_b = Vector2(18, 24)
	draw_line(Vector2(-6, 14), foot_a, Color("#7b2444"), 6.0, true)
	draw_line(Vector2(6, 14), foot_b, Color("#7b2444"), 6.0, true)
	draw_circle(foot_a + Vector2(2, 1), 6.2, Color("#35162d"))
	draw_circle(foot_b + Vector2(2, 1), 6.2, Color("#35162d"))

	# Toothpick stays planted in world space while the sausage pivots over it.
	if pole_pose:
		var pole_progress := 1.0 - pole_vault_time / 0.62
		var planted_tip := to_local(pole_plant_world)
		var grip := Vector2(15.0 - pole_progress * 22.0, 3.0 - sin(pole_progress * PI) * 8.0)
		var toward_grip := grip - planted_tip
		var pole_top := planted_tip + toward_grip.normalized() * maxf(128.0, toward_grip.length() + 28.0)
		draw_line(planted_tip, pole_top, Color("#4a2432"), 7.0, true)
		draw_line(planted_tip, pole_top, Color("#e9c483"), 4.0, true)
		# Pale pointed tip makes the planted end unmistakable.
		draw_circle(planted_tip, 3.2, Color("#fff0bd"))
		draw_line(planted_tip, planted_tip + (planted_tip - grip).normalized() * 7.0, Color("#fff0bd"), 2.0)

	var arm_swing := -stride * 0.65
	var hand_a := Vector2(-18, arm_swing * 0.55)
	var hand_b := Vector2(18, -arm_swing * 0.55)
	if airborne:
		hand_a = Vector2(-20, -15)
		hand_b = Vector2(20, -10)
	if wall_pose:
		hand_a = Vector2(18, -15)
		hand_b = Vector2(19, -3)
	if pole_pose:
		var vault_progress := 1.0 - pole_vault_time / 0.62
		hand_a = Vector2(10.0 - vault_progress * 20.0, -7.0)
		hand_b = Vector2(16.0 - vault_progress * 20.0, 3.0)
	draw_line(Vector2(-10, -2), hand_a, Color("#7b2444"), 5.0, true)
	draw_line(Vector2(10, -3), hand_b, Color("#7b2444"), 5.0, true)
	draw_circle(hand_a, 4.2, Color("#f05d6c"))
	draw_circle(hand_b, 4.2, Color("#f05d6c"))

	_draw_box(_body_style(), Rect2(-15, -23, 30, 46))
	draw_line(Vector2(-8, -8), Vector2(7, -3), Color("#a9324f"), 3.0)
	draw_line(Vector2(-7, 2), Vector2(8, 7), Color("#a9324f"), 3.0)

	# Expressive eyes track the direction of travel and blink independently.
	var look_x := clampf(velocity.x / 300.0, -1.0, 1.0) * 1.4
	if blinking:
		draw_line(Vector2(-10, -14), Vector2(-3, -14), Color("#261528"), 2.5)
		draw_line(Vector2(3, -14), Vector2(10, -14), Color("#261528"), 2.5)
	else:
		draw_circle(Vector2(-6, -14), 5.0, Color("#fff2d8"))
		draw_circle(Vector2(6, -14), 5.0, Color("#fff2d8"))
		draw_circle(Vector2(-6 + look_x, -14), 2.2, Color("#24152b"))
		draw_circle(Vector2(6 + look_x, -14), 2.2, Color("#24152b"))
	if airborne and velocity.y > 120.0:
		draw_circle(Vector2(1, -5), 3.8, Color("#3b1830"))
	else:
		draw_arc(Vector2(0, -8), 6.0, 0.15, PI - 0.15, 12, Color("#24152b"), 2.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _body_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#f05d6c")
	box.border_color = Color("#7b2444")
	box.set_border_width_all(3)
	box.set_corner_radius_all(15)
	return box

func _draw_box(box: StyleBox, rect: Rect2) -> void:
	box.draw(get_canvas_item(), rect)
