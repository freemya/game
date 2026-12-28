extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
var player
var hud_label: Label
var checkpoint := Vector3(0, 3, 0)
var elapsed := 0.0
var finished := false

func _ready() -> void:
	_build_environment()
	_build_world()
	_spawn_player()
	_build_hud()

func _process(delta: float) -> void:
	if not finished:
		elapsed += delta
	if player and player.global_position.y < -18.0:
		player.global_position = checkpoint + Vector3(0, 2, 0)
		player.velocity = Vector3.ZERO
		player.rotation = Vector3.ZERO
	if Input.is_action_just_pressed("restart") and player:
		player.global_position = checkpoint + Vector3(0, 2, 0)
		player.velocity = Vector3.ZERO
	if hud_label:
		hud_label.text = "SKYWHEEL     %02d:%02d     CHECKPOINT %s\nWASD Move   SPACE Jump   SHIFT Sprint   R Restart" % [int(elapsed) / 60, int(elapsed) % 60, "ISLAND 02" if checkpoint.x > 15 else "START"]

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.12, 0.32, 0.62)
	sky_mat.sky_horizon_color = Color(0.72, 0.84, 0.96)
	sky_mat.ground_bottom_color = Color(0.18, 0.28, 0.38)
	sky_mat.ground_horizon_color = Color(0.62, 0.75, 0.86)
	sky_mat.sun_angle_max = 18.0
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.72, 0.88)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.81, 0.93)
	env.fog_density = 0.003
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)

func _mat(color: Color, roughness := 0.82) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, bevel := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi

func _platform(pos: Vector3, size: Vector3, tint: Color, stone := false) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var top := _mat(tint)
	var side := _mat(Color(tint.r * 0.48, tint.g * 0.43, tint.b * 0.40))
	_box(root, Vector3(0, 0, 0), size, top)
	_box(root, Vector3(0, -size.y * 0.56, 0), Vector3(size.x * 0.94, size.y * 0.22, size.z * 0.94), side)
	for i in range(5):
		var pebble := _box(root, Vector3(randf_range(-size.x*0.42,size.x*0.42), -size.y*0.72, randf_range(-size.z*0.42,size.z*0.42)), Vector3(0.35, randf_range(0.25,0.7),0.35), side)
		pebble.rotation_degrees = Vector3(randf_range(-20,20),randf_range(0,90),randf_range(-20,20))
	var body := StaticBody3D.new()
	body.position = Vector3.ZERO
	root.add_child(body)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	body.position.y = 0

func _build_world() -> void:
	_platform(Vector3(0, 0, 0), Vector3(13, 1.5, 11), Color("#bd9564"))
	_platform(Vector3(13, 1.0, -2), Vector3(5, 1.0, 5), Color("#d0a879"))
	_platform(Vector3(21, 2.1, -5), Vector3(7, 1.3, 7), Color("#a9b78b"))
	_platform(Vector3(30, 3.2, -1), Vector3(5, 1.0, 5), Color("#d4a66f"))
	_platform(Vector3(38, 4.0, 4), Vector3(10, 1.5, 9), Color("#b68b62"))
	_platform(Vector3(49, 5.0, 1), Vector3(6, 1.0, 6), Color("#c7a06f"))
	_platform(Vector3(59, 6.2, -3), Vector3(13, 1.5, 11), Color("#a6b78d"))
	# Scenic floating rocks and soft cloud puffs.
	for i in range(34):
		var cloud := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = randf_range(1.1, 2.8)
		sphere.height = sphere.radius * 1.2
		cloud.mesh = sphere
		cloud.material_override = _mat(Color(0.91, 0.96, 1.0, 0.78))
		cloud.position = Vector3(randf_range(-18, 78), randf_range(-5, 18), randf_range(-24, 24))
		add_child(cloud)
	# Decorative flags on the destination island.
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.06
	cyl.height = 4.0
	pole.mesh = cyl
	pole.position = Vector3(62, 8.3, -3)
	pole.material_override = _mat(Color("#594b43"))
	add_child(pole)
	var flag := _box(self, Vector3(62.8, 9.5, -3), Vector3(1.5, 0.85, 0.08), _mat(Color("#e45d59")))
	flag.rotation_degrees.y = -12

func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.set_script(PLAYER_SCRIPT)
	player.position = Vector3(0, 2.2, 0)
	add_child(player)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(28, 24)
	panel.add_theme_stylebox_override("panel", _panel_style())
	layer.add_child(panel)
	hud_label = Label.new()
	hud_label.text = "SKYWHEEL"
	hud_label.add_theme_color_override("font_color", Color("#fff4df"))
	hud_label.add_theme_font_size_override("font_size", 18)
	hud_label.add_theme_constant_override("line_spacing", 8)
	panel.add_child(hud_label)
	var title := Label.new()
	title.text = "THE FLOATING ISLES"
	title.position = Vector2(30, 130)
	title.add_theme_color_override("font_color", Color("#ffffff"))
	title.add_theme_font_size_override("font_size", 28)
	layer.add_child(title)

func _panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.055, 0.09, 0.15, 0.78)
	s.set_corner_radius_all(12)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s
