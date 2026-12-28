extends CharacterBody3D

const SPEED := 8.0
const SPRINT_SPEED := 12.5
const JUMP_VELOCITY := 9.0
var gravity: float = 22.0
var camera_pivot: Node3D
var visual: Node3D
var wheel: Node3D
var mouse_sensitivity := 0.0025
var camera_yaw := 0.0
var camera_pitch := -0.22

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.48
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = 0.95
	add_child(collision)
	_build_character()
	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 2.0, 0)
	add_child(camera_pivot)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 3.2, 9.5)
	camera.rotation_degrees.x = -12
	camera.current = true
	camera.fov = 72
	camera_pivot.add_child(camera)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_yaw -= event.relative.x * mouse_sensitivity
		camera_pitch = clamp(camera_pitch - event.relative.y * mouse_sensitivity, -0.75, 0.28)
		camera_pivot.rotation.y = camera_yaw
		camera_pivot.rotation.x = camera_pitch
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var forward := -camera_pivot.global_basis.z
	var right := camera_pivot.global_basis.x
	var direction := (right * input_dir.x + forward * -input_dir.y).normalized()
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else SPEED
	if direction.length() > 0.08:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(direction.x, direction.z), delta * 10.0)
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED * 3.0 * delta)
		velocity.z = move_toward(velocity.z, 0, SPEED * 3.0 * delta)
	move_and_slide()
	if wheel:
		wheel.rotation.x += Vector2(velocity.x, velocity.z).length() * delta * 0.55

func _sphere(parent: Node3D, pos: Vector3, scale: Vector3, color: Color) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.scale = scale
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.58
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _build_character() -> void:
	visual = Node3D.new()
	add_child(visual)
	_sphere(visual, Vector3(0, 1.02, 0), Vector3(0.78, 0.94, 0.62), Color("#eee9dc"))
	_sphere(visual, Vector3(0, 1.78, -0.08), Vector3(0.72, 0.68, 0.66), Color("#f5f0e5"))
	# Ears with warm pink inner surfaces.
	_sphere(visual, Vector3(-0.28, 2.25, -0.06), Vector3(0.34, 0.52, 0.22), Color("#e9d8ce"))
	_sphere(visual, Vector3(0.28, 2.25, -0.06), Vector3(0.34, 0.52, 0.22), Color("#e9d8ce"))
	_sphere(visual, Vector3(-0.28, 2.26, 0.055), Vector3(0.19, 0.34, 0.055), Color("#e9a6a2"))
	_sphere(visual, Vector3(0.28, 2.26, 0.055), Vector3(0.19, 0.34, 0.055), Color("#e9a6a2"))
	_sphere(visual, Vector3(-0.16, 1.86, 0.49), Vector3(0.075, 0.11, 0.055), Color("#282b35"))
	_sphere(visual, Vector3(0.16, 1.86, 0.49), Vector3(0.075, 0.11, 0.055), Color("#282b35"))
	_sphere(visual, Vector3(0, 1.68, 0.55), Vector3(0.09, 0.07, 0.07), Color("#d77d82"))
	# Red scarf and trailing end.
	_sphere(visual, Vector3(0, 1.48, 0.02), Vector3(0.68, 0.19, 0.58), Color("#b93643"))
	var tail := _sphere(visual, Vector3(0.42, 1.43, -0.12), Vector3(0.24, 0.13, 0.7), Color("#c9434a"))
	tail.rotation.z = -0.18
	# Small feet.
	_sphere(visual, Vector3(-0.25, 0.18, 0.12), Vector3(0.28, 0.18, 0.38), Color("#d8c8b7"))
	_sphere(visual, Vector3(0.25, 0.18, 0.12), Vector3(0.28, 0.18, 0.38), Color("#d8c8b7"))
	# A stylized rolling wheel beneath the mouse.
	wheel = Node3D.new()
	wheel.position = Vector3(0, -0.12, 0)
	visual.add_child(wheel)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.28
	torus.outer_radius = 0.43
	var rim := MeshInstance3D.new()
	rim.mesh = torus
	rim.rotation_degrees.z = 90
	rim.scale = Vector3(0.72, 0.72, 0.72)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color("#493f3a")
	wm.metallic = 0.25
	rim.material_override = wm
	wheel.add_child(rim)
