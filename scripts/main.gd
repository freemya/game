extends Node3D

const PlayerScript = preload("res://scripts/player.gd")

var player: CharacterBody3D
var camera: Camera3D
var hud_label: Label
var goal_reached := false
var elapsed := 0.0

# Orbit camera settings
var camera_yaw: float = 0.0
var camera_pitch: float = -0.53
var camera_distance: float = 15.7
var mouse_sensitivity: float = 0.003

func _ready() -> void:
	_build_world()
	_build_island(Vector3(-7.0, 0.0, 0.0), 0)
	_build_island(Vector3(7.0, 1.0, 0.0), 1)
	_build_player()
	_build_camera()
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	# Escape releases the mouse; left-click captures it again.
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_yaw -= event.screen_relative.x * mouse_sensitivity
		camera_pitch -= event.screen_relative.y * mouse_sensitivity
		camera_pitch = clamp(camera_pitch, -1.15, -0.12)

func _process(delta: float) -> void:
	elapsed += delta
	if is_instance_valid(player) and is_instance_valid(camera):
		var focus := player.global_position + Vector3(0.0, 1.0, 0.0)
		var offset := Vector3(0.0, 0.0, camera_distance)
		offset = offset.rotated(Vector3.RIGHT, camera_pitch)
		offset = offset.rotated(Vector3.UP, camera_yaw)
		var target := focus + offset
		camera.global_position = camera.global_position.lerp(target, min(delta * 8.0, 1.0))
		camera.look_at(focus, Vector3.UP)
	if not goal_reached and player.global_position.distance_to(Vector3(7.0, 2.5, 0.0)) < 2.0:
		goal_reached = true
		hud_label.text = "THE SECOND LIGHT AWAKENS  ✦"
		hud_label.add_theme_color_override("font_color", Color(1.0, 0.83, 0.48))
	if not goal_reached and hud_label:
		hud_label.text = "MOONFALL   •   REACH THE BEACON     |     WASD / ARROWS  MOVE     SPACE  JUMP"

func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.012, 0.021, 0.045)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.29, 0.34, 0.49)
	environment.ambient_light_energy = 0.42
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.12
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.10, 0.14, 0.23)
	environment.fog_density = 0.006
	world_env.environment = environment
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SoftDuskSun"
	sun.rotation_degrees = Vector3(-48.0, -32.0, -12.0)
	sun.light_color = Color(0.72, 0.79, 1.0)
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)

	var moon_fill := OmniLight3D.new()
	moon_fill.position = Vector3(0.0, 10.0, -7.0)
	moon_fill.light_color = Color(0.25, 0.42, 0.85)
	moon_fill.light_energy = 1.1
	moon_fill.omni_range = 32.0
	add_child(moon_fill)

func _build_island(origin: Vector3, island_id: int) -> void:
	var island := StaticBody3D.new()
	island.name = "MoonlitGrove" if island_id == 0 else "AshenCitadel"
	island.position = origin
	add_child(island)

	var top_material := StandardMaterial3D.new()
	top_material.vertex_color_use_as_albedo = true
	top_material.roughness = 0.92
	top_material.metallic = 0.04
	var top_mesh := _make_top_mesh(island_id)
	var top_instance := MeshInstance3D.new()
	top_instance.mesh = top_mesh
	top_instance.material_override = top_material
	island.add_child(top_instance)

	var under_material := StandardMaterial3D.new()
	under_material.vertex_color_use_as_albedo = true
	under_material.roughness = 1.0
	var underside := MeshInstance3D.new()
	underside.mesh = _make_underside_mesh(island_id)
	underside.material_override = under_material
	island.add_child(underside)

	var collision := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 5.15
	cylinder.height = 1.25
	collision.shape = cylinder
	collision.position.y = 0.12
	island.add_child(collision)

	_scatter_rocks(island, island_id)
	if island_id == 0:
		_add_grove(island)
	else:
		_add_ruins(island)

func _make_top_mesh(island_id: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 56
	var rings := 10
	var center_color := Color(0.12, 0.24, 0.18) if island_id == 0 else Color(0.23, 0.20, 0.18)
	var outer_color := Color(0.20, 0.30, 0.22) if island_id == 0 else Color(0.32, 0.27, 0.23)
	var center := Vector3(0.0, 0.63, 0.0)
	for ring in range(1, rings + 1):
		var inner_r := float(ring - 1) / float(rings)
		var outer_r := float(ring) / float(rings)
		for seg in range(segments):
			var a0 := TAU * float(seg) / float(segments)
			var a1 := TAU * float(seg + 1) / float(segments)
			var p00 := _terrain_point(inner_r, a0, island_id)
			var p01 := _terrain_point(inner_r, a1, island_id)
			var p10 := _terrain_point(outer_r, a0, island_id)
			var p11 := _terrain_point(outer_r, a1, island_id)
			var blend := outer_r
			var c := center_color.lerp(outer_color, blend)
			if ring == 1:
				_push_triangle(st, center, p11, p10, c)
			else:
				_push_triangle(st, p00, p11, p10, c)
				_push_triangle(st, p00, p01, p11, c)
	st.generate_normals()
	return st.commit()

func _terrain_point(radius_ratio: float, angle: float, island_id: int) -> Vector3:
	var edge := 1.0 + 0.035 * sin(angle * 5.0 + float(island_id)) + 0.022 * cos(angle * 9.0)
	var r := 5.35 * radius_ratio * edge
	var x := cos(angle) * r
	var z := sin(angle) * r
	var y := 0.58 + 0.15 * sin(angle * 4.0 + radius_ratio * 5.0) + 0.09 * cos(angle * 11.0 - radius_ratio * 3.0)
	return Vector3(x, y, z)

func _make_underside_mesh(island_id: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 56
	var upper: Array[Vector3] = []
	var lower: Array[Vector3] = []
	for i in range(segments):
		var a := TAU * float(i) / float(segments)
		upper.append(_terrain_point(1.0, a, island_id) + Vector3(0.0, -0.04, 0.0))
		lower.append(Vector3(cos(a) * 3.7, -1.65 + 0.25 * sin(a * 6.0), sin(a) * 3.7))
	for i in range(segments):
		var j := (i + 1) % segments
		var shade: float = 0.12 + 0.08 * abs(sin(float(i) * 0.7))
		var rock_color := Color(shade * 1.1, shade * 1.12, shade * 1.25)
		_push_triangle(st, upper[i], lower[i], lower[j], rock_color)
		_push_triangle(st, upper[i], lower[j], upper[j], rock_color.lightened(0.08))
		_push_triangle(st, lower[i], Vector3(0.0, -3.35, 0.0), lower[j], rock_color.darkened(0.15))
	st.generate_normals()
	return st.commit()

func _push_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	st.set_color(color)
	st.add_vertex(a)
	st.set_color(color)
	st.add_vertex(b)
	st.set_color(color)
	st.add_vertex(c)

func _scatter_rocks(parent: Node3D, island_id: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9031 + island_id * 771
	for i in range(28):
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(3.7, 5.0)
		var rock := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = rng.randf_range(0.22, 0.52)
		mesh.height = mesh.radius * 1.55
		rock.mesh = mesh
		rock.position = Vector3(cos(angle) * radius, 0.56, sin(angle) * radius)
		rock.scale = Vector3(rng.randf_range(0.8, 1.7), rng.randf_range(0.5, 1.25), rng.randf_range(0.8, 1.5))
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.17, 0.22, 0.25) if island_id == 0 else Color(0.27, 0.23, 0.21)
		mat.roughness = 0.95
		rock.material_override = mat
		parent.add_child(rock)

func _add_grove(parent: Node3D) -> void:
	_add_tree(parent, Vector3(-1.7, 0.7, -1.0), 1.0)
	_add_tree(parent, Vector3(1.7, 0.7, 1.1), 0.72)
	_add_crystal(parent, Vector3(0.6, 0.75, -2.0), Color(0.28, 0.78, 0.91), 1.45)
	_add_crystal(parent, Vector3(1.15, 0.72, -1.7), Color(0.47, 0.48, 1.0), 0.9)
	_add_crystal(parent, Vector3(-0.7, 0.72, 2.0), Color(0.25, 0.78, 0.68), 0.85)
	_add_stone_column(parent, Vector3(-3.1, 0.7, 1.8), 2.2, Color(0.30, 0.39, 0.37))

func _add_ruins(parent: Node3D) -> void:
	_add_stone_column(parent, Vector3(-2.1, 0.7, -1.5), 3.0, Color(0.39, 0.34, 0.29))
	_add_stone_column(parent, Vector3(2.0, 0.7, -1.4), 2.3, Color(0.38, 0.33, 0.28))
	_add_stone_column(parent, Vector3(-2.2, 0.7, 1.8), 1.6, Color(0.33, 0.31, 0.29))
	_add_crystal(parent, Vector3(0.0, 0.78, 0.0), Color(1.0, 0.62, 0.25), 2.25)
	_add_crystal(parent, Vector3(0.6, 0.75, 0.2), Color(1.0, 0.34, 0.19), 1.2)
	_add_beacon(parent, Vector3(1.3, 0.8, 1.6))

func _add_tree(parent: Node3D, at: Vector3, size: float) -> void:
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.18 * size
	trunk_mesh.bottom_radius = 0.34 * size
	trunk_mesh.height = 2.8 * size
	trunk.mesh = trunk_mesh
	trunk.position = at + Vector3(0.0, 1.35 * size, 0.0)
	trunk.rotation.z = 0.12
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.18, 0.13, 0.12)
	bark.roughness = 0.9
	trunk.material_override = bark
	parent.add_child(trunk)
	for i in range(4):
		var crown := MeshInstance3D.new()
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 1.15 * size * (1.0 - float(i) * 0.12)
		crown_mesh.height = crown_mesh.radius * 1.65
		crown.mesh = crown_mesh
		crown.position = at + Vector3(0.0, (2.55 + float(i) * 0.34) * size, 0.0)
		crown.scale = Vector3(1.0, 0.82, 0.92)
		var leaf := StandardMaterial3D.new()
		leaf.albedo_color = Color(0.035, 0.16, 0.14) if i % 2 == 0 else Color(0.06, 0.23, 0.19)
		leaf.roughness = 0.88
		crown.material_override = leaf
		parent.add_child(crown)

func _add_crystal(parent: Node3D, at: Vector3, tint: Color, height: float) -> void:
	var crystal := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 0.38
	mesh.height = height
	mesh.radial_segments = 6
	crystal.mesh = mesh
	crystal.position = at + Vector3(0.0, height * 0.5, 0.0)
	crystal.rotation_degrees = Vector3(0.0, 18.0, 7.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = 0.25
	mat.roughness = 0.18
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 1.3
	crystal.material_override = mat
	parent.add_child(crystal)

func _add_stone_column(parent: Node3D, at: Vector3, height: float, tint: Color) -> void:
	var pillar := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.38
	mesh.bottom_radius = 0.48
	mesh.height = height
	mesh.radial_segments = 8
	pillar.mesh = mesh
	pillar.position = at + Vector3(0.0, height * 0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.95
	pillar.material_override = mat
	parent.add_child(pillar)
	var cap := MeshInstance3D.new()
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(1.05, 0.22, 1.05)
	cap.mesh = cap_mesh
	cap.position = at + Vector3(0.0, height, 0.0)
	cap.material_override = mat
	parent.add_child(cap)

func _add_beacon(parent: Node3D, at: Vector3) -> void:
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.72
	base_mesh.bottom_radius = 0.9
	base_mesh.height = 0.55
	base.mesh = base_mesh
	base.position = at + Vector3(0.0, 0.27, 0.0)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.22, 0.22, 0.25)
	base.material_override = stone
	parent.add_child(base)
	_add_crystal(parent, at + Vector3(0.0, 0.55, 0.0), Color(1.0, 0.67, 0.31), 2.5)
	var glow := OmniLight3D.new()
	glow.position = at + Vector3(0.0, 2.0, 0.0)
	glow.light_color = Color(1.0, 0.55, 0.22)
	glow.light_energy = 2.4
	glow.omni_range = 8.0
	parent.add_child(glow)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Wanderer"
	player.set_script(PlayerScript)
	player.position = Vector3(-7.0, 1.8, 0.0)
	add_child(player)

	var body_mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.34
	capsule.height = 1.65
	body_mesh.mesh = capsule
	body_mesh.position.y = 0.82
	var suit := StandardMaterial3D.new()
	suit.albedo_color = Color(0.16, 0.26, 0.38)
	suit.metallic = 0.28
	suit.roughness = 0.38
	body_mesh.material_override = suit
	player.add_child(body_mesh)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.27
	head_mesh.height = 0.54
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.72, 0.0)
	var face := StandardMaterial3D.new()
	face.albedo_color = Color(0.78, 0.67, 0.53)
	head.material_override = face
	player.add_child(head)

	var shape := CollisionShape3D.new()
	var collision := CapsuleShape3D.new()
	collision.radius = 0.34
	collision.height = 1.65
	shape.shape = collision
	shape.position.y = 0.82
	player.add_child(shape)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "FollowCamera"
	camera.position = Vector3(-7.0, 9.0, 13.5)
	camera.fov = 54.0
	camera.current = true
	add_child(camera)
	camera.look_at(Vector3(-7.0, 1.0, 0.0), Vector3.UP)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_label = Label.new()
	hud_label.position = Vector2(28.0, 24.0)
	hud_label.add_theme_font_size_override("font_size", 17)
	hud_label.add_theme_color_override("font_color", Color(0.78, 0.85, 0.96))
	hud_label.text = "MOONFALL   •   REACH THE BEACON     |     WASD / ARROWS  MOVE     SPACE  JUMP"
	layer.add_child(hud_label)
