class_name RunnerHazard
extends Area2D

enum Kind { SPIKES, GRINDER }
var kind := Kind.SPIKES
var size := Vector2(80, 24)
var spin := 0.0

func setup(new_kind: Kind, new_size: Vector2) -> void:
	kind = new_kind
	size = new_size
	collision_layer = 2
	collision_mask = 1
	monitoring = true
	var hitbox := CollisionShape2D.new()
	if kind == Kind.GRINDER:
		var circle := CircleShape2D.new()
		# The dangerous core is well inside the teeth, preserving readable near misses.
		circle.radius = size.x * 0.24
		hitbox.shape = circle
	else:
		var rect := RectangleShape2D.new()
		# Only the inner/lower portion of the spikes is lethal. The visible tips and
		# outside edges provide a generous grace zone.
		rect.size = Vector2(size.x * 0.72, size.y * 0.42)
		hitbox.position.y = size.y * 0.28
		hitbox.shape = rect
	add_child(hitbox)
	body_entered.connect(_on_body_entered)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if kind == Kind.GRINDER:
		spin += delta * 4.8
		queue_redraw()

func _on_body_entered(body: Node) -> void:
	if body is SausagePlayer:
		body.kill()

func _draw() -> void:
	if kind == Kind.SPIKES:
		var count := maxi(1, int(size.x / 22.0))
		var step := size.x / count
		for i in count:
			var left := -size.x * 0.5 + i * step
			draw_colored_polygon(PackedVector2Array([
				Vector2(left, size.y * 0.5), Vector2(left + step * 0.5, -size.y * 0.5), Vector2(left + step, size.y * 0.5)
			]), Color("#f0e1ba"))
			draw_polyline(PackedVector2Array([Vector2(left, size.y * 0.5), Vector2(left + step * 0.5, -size.y * 0.5), Vector2(left + step, size.y * 0.5)]), Color("#5a2943"), 3.0)
	else:
		var radius := size.x * 0.48
		var points := PackedVector2Array()
		for i in 24:
			var angle := spin + TAU * float(i) / 24.0
			var r := radius if i % 2 == 0 else radius * 0.72
			points.append(Vector2.from_angle(angle) * r)
		draw_colored_polygon(points, Color("#f4dca5"))
		draw_polyline(points + PackedVector2Array([points[0]]), Color("#592844"), 3.0)
		draw_circle(Vector2.ZERO, radius * 0.38, Color("#b83b55"))
		draw_circle(Vector2.ZERO, radius * 0.14, Color("#3c2039"))
