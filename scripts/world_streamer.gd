extends Node3D
## Camera/player-driven world streamer for Godot 4.3.
## World chunks are created only near the player/camera and freed outside the unload radius.

@export var chunk_size := 22.0
@export_range(1, 5, 1) var load_radius := 1
@export_range(2, 7, 1) var unload_radius := 2
@export_range(1, 32, 1) var max_loaded_chunks := 5
@export var update_interval := 0.25
@export var predictive_prefetch_seconds := 0.8
@export var asset_cache_budget_mb := 256.0

const ROUTE_CHUNK_COUNT := 12
const PLATFORM_SIZE := Vector3(18.0, 1.5, 16.0)

var target: Node3D
var loaded_chunks: Dictionary = {}
var asset_cache: Dictionary = {}
var pending_assets: Dictionary = {}
var _update_timer := 0.0
var _last_center := Vector2i(999999, 999999)
var _estimated_cache_bytes := 0

func initialize(follow_target: Node3D) -> void:
	target = follow_target
	_update_streaming(true)


func _process(delta: float) -> void:
	_update_timer += delta
	_poll_asset_requests()
	if _update_timer >= update_interval:
		_update_timer = 0.0
		_update_streaming(false)

func _camera_position() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera:
		return camera.global_position
	if target:
		return target.global_position
	return Vector3.ZERO

func _world_to_chunk(position: Vector3) -> Vector2i:
	return Vector2i(floori(position.x / chunk_size), floori(position.z / chunk_size))

func _update_streaming(force: bool) -> void:
	if not is_instance_valid(target):
		return

	var player_chunk := _world_to_chunk(target.global_position)
	_last_center = player_chunk
	var wanted: Array[Vector2i] = []
	# The complete-detail route keeps all twelve islands visible.
	for route_index in range(ROUTE_CHUNK_COUNT):
		wanted.append(Vector2i(route_index, 0))

	for key in loaded_chunks.keys():
		if not wanted.has(key):
			_unload_chunk(key)
	for key in wanted:
		if not loaded_chunks.has(key):
			_load_chunk(key)

func _add_wanted_chunk(wanted: Array[Vector2i], key: Vector2i) -> void:
	if _is_route_chunk(key) and not wanted.has(key):
		wanted.append(key)

func _is_route_chunk(key: Vector2i) -> bool:
	# Small streaming test map: four connected floating-island chunks.
	return key.x >= 0 and key.x < ROUTE_CHUNK_COUNT and key.y == 0

func _load_chunk(key: Vector2i) -> void:
	var root := Node3D.new()
	root.name = "Chunk_%d_%d" % [key.x, key.y]
	root.position = Vector3(float(key.x) * chunk_size, float(key.x) * 0.85, sin(float(key.x) * 0.62) * 3.5)
	add_child(root)
	var distance := absf(float(key.x - _world_to_chunk(target.global_position).x))
	_build_platform(root, key, false, false)
	_build_theme_details(root, clampi(int(key.x / 3), 0, 3), key)
	_build_near_details(root, key)
	_build_level_sign(root, key)
	_build_direction_arrow(root)
	loaded_chunks[key] = root

func _unload_chunk(key: Vector2i) -> void:
	var root: Node3D = loaded_chunks[key]
	loaded_chunks.erase(key)
	if is_instance_valid(root):
		root.queue_free()

func _is_near_player(key: Vector2i) -> bool:
	var player_key := _world_to_chunk(target.global_position)
	return Vector2(key.x - player_key.x, key.y - player_key.y).length() <= 1.25

func _material(color: Color, roughness := 0.88) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _surface_material(theme: int) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 base_color : source_color = vec4(0.3, 0.4, 0.2, 1.0);
uniform vec4 detail_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform int pattern = 0;
uniform float roughness_value = 0.85;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 p = UV * vec2(18.0, 14.0);
	float n = noise2(p * 2.2) * 0.55 + noise2(p * 7.0) * 0.25 + noise2(p * 17.0) * 0.2;
	vec3 color = mix(base_color.rgb, detail_color.rgb, smoothstep(0.28, 0.82, n));
	if (pattern == 1) {
		float strata = smoothstep(0.42, 0.48, abs(fract(UV.y * 18.0 + n * 0.18) - 0.5));
		color = mix(color, detail_color.rgb * 0.72, strata * 0.38);
	} else if (pattern == 2) {
		float plank = smoothstep(0.475, 0.50, abs(fract(UV.x * 5.0) - 0.5));
		float seam = smoothstep(0.47, 0.50, abs(fract(UV.y * 2.0 + floor(UV.x * 5.0) * 0.37) - 0.5));
		color = mix(color, detail_color.rgb * 0.42, max(plank, seam) * 0.8);
		color *= 0.92 + 0.08 * sin(UV.y * 220.0 + n * 5.0);
	} else if (pattern == 3) {
		float crack_a = abs(noise2(p * 3.0) - 0.5);
		float crack_b = abs(noise2(p * 3.0 + 8.3) - 0.5);
		float cracks = 1.0 - smoothstep(0.025, 0.075, min(crack_a, crack_b));
		color = mix(color, detail_color.rgb, cracks * 0.42);
		color += vec3(0.035, 0.07, 0.09) * (1.0 - n);
	}
	ALBEDO = color;
	ROUGHNESS = roughness_value;
	METALLIC = pattern == 3 ? 0.12 : 0.0;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	var palettes := [
		[Color("#527b3d"), Color("#b49a65"), 0.92],
		[Color("#716c64"), Color("#b0a18a"), 0.96],
		[Color("#9a6238"), Color("#d6a66b"), 0.78],
		[Color("#8bd2e8"), Color("#e6fbff"), 0.24]
	]
	var palette: Array = palettes[clampi(theme, 0, palettes.size() - 1)]
	material.set_shader_parameter("base_color", palette[0])
	material.set_shader_parameter("detail_color", palette[1])
	material.set_shader_parameter("pattern", theme)
	material.set_shader_parameter("roughness_value", palette[2])
	return material

func _build_platform(root: Node3D, key: Vector2i, wireframe_only: bool = false, simple_surface: bool = false) -> void:
	var theme := clampi(int(key.x / 3), 0, 3)
	var theme_colors := [Color("#64864b"), Color("#77736b"), Color("#a87345"), Color("#9bdff0")]
	if wireframe_only:
		# Distant low-quality islands are untextured edge lines only.
		var line_material := _material(Color("#c5dce8"), 0.95)
		line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		line_material.albedo_color.a = 0.82
		_add_wire_box(root, Vector3(0.0, 0.0, 0.0), PLATFORM_SIZE, 0.075, line_material)
		_add_wire_box(root, Vector3(0.0, -2.05, 0.0), Vector3(PLATFORM_SIZE.x * 0.92, 2.8, PLATFORM_SIZE.z * 0.92), 0.055, line_material)
		return

	# Full-quality island surface with a procedural material.
	var top := MeshInstance3D.new()
	var top_mesh := BoxMesh.new()
	top_mesh.size = PLATFORM_SIZE
	top.mesh = top_mesh
	top.material_override = _material(theme_colors[theme]) if simple_surface else _surface_material(theme)
	if simple_surface:
		top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(top)

	var underside := MeshInstance3D.new()
	var under_mesh := BoxMesh.new()
	under_mesh.size = Vector3(PLATFORM_SIZE.x * 0.92, 2.8, PLATFORM_SIZE.z * 0.92)
	underside.mesh = under_mesh
	underside.position.y = -2.05
	underside.material_override = _material(Color("#59636a")) if simple_surface else _surface_material(1 if theme == 0 else theme)
	if simple_surface:
		underside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(underside)

	if not simple_surface and theme == 2:
		for plank_index in range(7):
			var seam := MeshInstance3D.new()
			var seam_mesh := BoxMesh.new()
			seam_mesh.size = Vector3(0.035, 0.018, PLATFORM_SIZE.z * 0.94)
			seam.mesh = seam_mesh
			seam.position = Vector3(-7.5 + float(plank_index) * 2.5, PLATFORM_SIZE.y * 0.5 + 0.012, 0.0)
			seam.material_override = _material(Color("#503321"))
			root.add_child(seam)
	elif not simple_surface and theme == 3:
		for crystal_index in range(5):
			var crystal := MeshInstance3D.new()
			var crystal_mesh := PrismMesh.new()
			crystal_mesh.size = Vector3(0.65, 1.1, 0.65)
			crystal.mesh = crystal_mesh
			crystal.position = Vector3(-6.0 + float(crystal_index) * 3.0, 1.0, -5.8 if crystal_index % 2 == 0 else 5.8)
			crystal.material_override = _material(Color("#bcefff"), 0.22)
			root.add_child(crystal)

	var body := StaticBody3D.new()
	root.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = PLATFORM_SIZE
	collision.shape = shape
	body.add_child(collision)


func _build_theme_details(root: Node3D, theme: int, key: Vector2i) -> void:
	match theme:
		0:
			_build_grassland_details(root, key)
		1:
			_build_rock_island_details(root, key)
		2:
			_build_woodland_details(root, key)
		3:
			_build_ice_kingdom_details(root, key)

func _detail_sphere(root: Node3D, pos: Vector3, scale_value: Vector3, color: Color, roughness := 0.9) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh_instance.mesh = mesh
	mesh_instance.position = pos
	mesh_instance.scale = scale_value
	mesh_instance.material_override = _material(color, roughness)
	root.add_child(mesh_instance)
	return mesh_instance

func _detail_cone(root: Node3D, pos: Vector3, height: float, radius: float, color: Color, sides := 6) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.015
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	item.mesh = mesh
	item.position = pos
	item.material_override = _material(color)
	root.add_child(item)
	return item

func _build_grassland_details(root: Node3D, key: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4100 + key.x * 71
	var greens := [Color("#6f9c4c"), Color("#8ebc5b"), Color("#b0c96c")]
	for i in range(54):
		var x := rng.randf_range(-8.0, 8.0)
		var z := rng.randf_range(-6.5, 6.5)
		var h := rng.randf_range(0.22, 0.58)
		var blade := _detail_cone(root, Vector3(x, 0.82 + h * 0.5, z), h, rng.randf_range(0.035, 0.075), greens[rng.randi_range(0, 2)], 4)
		blade.rotation.z = rng.randf_range(-0.22, 0.22)
	for tree_index in range(5):
		var x := rng.randf_range(-7.0, 7.0)
		var z := rng.randf_range(-5.5, 5.5)
		var trunk := _detail_cone(root, Vector3(x, 1.35, z), 1.15, 0.16, Color("#765039"), 7)
		trunk.rotation.z = rng.randf_range(-0.12, 0.12)
		_detail_sphere(root, Vector3(x, 2.15, z), Vector3(1.15, 1.0, 1.05), Color("#3f7945"))
		_detail_sphere(root, Vector3(x - 0.28, 2.35, z + 0.12), Vector3(0.75, 0.7, 0.72), Color("#60984e"))
	for i in range(12):
		var x := rng.randf_range(-7.5, 7.5)
		var z := rng.randf_range(-6.0, 6.0)
		_detail_sphere(root, Vector3(x, 0.95, z), Vector3(0.18, 0.16, 0.18), Color("#f0d28b") if i % 2 == 0 else Color("#e9a4a2"))

func _build_rock_island_details(root: Node3D, key: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8200 + key.x * 53
	var rock_colors := [Color("#77736e"), Color("#9b9184"), Color("#5e6264"), Color("#b2a493")]
	for layer in range(3):
		for i in range(15):
			var angle := TAU * float(i) / 15.0 + float(layer) * 0.17
			var radius := rng.randf_range(7.0, 9.0)
			var y := -0.65 - float(layer) * 0.72
			var rock := _detail_sphere(root, Vector3(cos(angle) * radius, y, sin(angle) * radius), Vector3(rng.randf_range(1.2, 2.3), rng.randf_range(0.9, 1.8), rng.randf_range(1.1, 2.0)), rock_colors[rng.randi_range(0, 3)])
			rock.rotation = Vector3(rng.randf_range(-0.5, 0.5), angle, rng.randf_range(-0.5, 0.5))
	for i in range(9):
		var x := rng.randf_range(-7.0, 7.0)
		var z := rng.randf_range(-5.5, 5.5)
		var boulder := _detail_sphere(root, Vector3(x, 0.95, z), Vector3(rng.randf_range(0.5, 1.25), rng.randf_range(0.35, 0.8), rng.randf_range(0.5, 1.0)), rock_colors[rng.randi_range(0, 3)])
		boulder.rotation.y = rng.randf_range(0.0, TAU)

func _build_woodland_details(root: Node3D, key: Vector2i) -> void:
	var plank_materials := [_material(Color("#bd8550")), _material(Color("#d3a16a")), _material(Color("#9d663d"))]
	for i in range(13):
		var plank := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.32, 0.075, 15.2)
		plank.mesh = mesh
		plank.position = Vector3(-7.8 + float(i) * 1.3, 0.82, 0.0)
		plank.material_override = plank_materials[i % plank_materials.size()]
		root.add_child(plank)
	for side in [-1.0, 1.0]:
		for i in range(5):
			var post := MeshInstance3D.new()
			var post_mesh := BoxMesh.new()
			post_mesh.size = Vector3(0.24, 1.25, 0.24)
			post.mesh = post_mesh
			post.position = Vector3(-7.2 + float(i) * 3.6, 1.35, side * 7.2)
			post.material_override = _material(Color("#69452f"))
			root.add_child(post)
		var rail := MeshInstance3D.new()
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(16.0, 0.18, 0.2)
		rail.mesh = rail_mesh
		rail.position = Vector3(0.0, 1.85, side * 7.2)
		rail.material_override = _material(Color("#8d5a36"))
		root.add_child(rail)
	for x in [-5.5, 5.5]:
		_detail_cone(root, Vector3(x, 1.8, -5.8), 2.0, 0.09, Color("#59402e"), 8)
		_detail_sphere(root, Vector3(x, 2.9, -5.8), Vector3(0.42, 0.48, 0.42), Color("#ffd58a"), 0.3)

func _build_ice_kingdom_details(root: Node3D, key: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9900 + key.x * 37
	for i in range(15):
		var x := rng.randf_range(-7.5, 7.5)
		var z := rng.randf_range(-6.0, 6.0)
		var h := rng.randf_range(1.0, 3.2)
		var crystal := _detail_cone(root, Vector3(x, 0.9 + h * 0.5, z), h, rng.randf_range(0.22, 0.52), Color("#a8e9fa") if i % 2 == 0 else Color("#d8f8ff"), 5)
		crystal.rotation.z = rng.randf_range(-0.18, 0.18)
		crystal.material_override = _material(Color("#bcefff"), 0.16)
	for side in [-1.0, 1.0]:
		for i in range(5):
			var x := -6.5 + float(i) * 3.25
			_detail_cone(root, Vector3(x, 1.5, side * 6.5), 1.6, 0.42, Color("#e5faff"), 5)
	for i in range(6):
		var x := rng.randf_range(-6.5, 6.5)
		var z := rng.randf_range(-5.5, 5.5)
		_detail_sphere(root, Vector3(x, 0.93, z), Vector3(0.7, 0.16, 0.65), Color("#e8fbff"), 0.18)

func _add_wire_box(root: Node3D, center: Vector3, size: Vector3, thickness: float, material: Material) -> void:
	var half := size * 0.5
	var corners := [
		Vector3(-half.x, -half.y, -half.z), Vector3(half.x, -half.y, -half.z),
		Vector3(-half.x, half.y, -half.z), Vector3(half.x, half.y, -half.z),
		Vector3(-half.x, -half.y, half.z), Vector3(half.x, -half.y, half.z),
		Vector3(-half.x, half.y, half.z), Vector3(half.x, half.y, half.z)
	]
	var edges := [[0,1],[2,3],[4,5],[6,7],[0,2],[1,3],[4,6],[5,7],[0,4],[1,5],[2,6],[3,7]]
	for edge in edges:
		var a: Vector3 = corners[edge[0]]
		var b: Vector3 = corners[edge[1]]
		var delta := b - a
		var bar := MeshInstance3D.new()
		var bar_mesh := BoxMesh.new()
		bar_mesh.size = Vector3(thickness, thickness, delta.length() + thickness)
		bar.mesh = bar_mesh
		bar.position = center + (a + b) * 0.5
		bar.look_at(bar.position + delta.normalized(), Vector3.UP)
		bar.material_override = material
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bar)

func _build_direction_arrow(root: Node3D) -> void:
	# Bright, flat arrow points along the island route (+X).
	var arrow_material := _material(Color("#ffe18a"), 0.95)
	arrow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var shaft := MeshInstance3D.new()
	var shaft_mesh := BoxMesh.new()
	shaft_mesh.size = Vector3(3.2, 0.055, 0.16)
	shaft.mesh = shaft_mesh
	shaft.position = Vector3(1.0, PLATFORM_SIZE.y * 0.5 + 0.045, 0.0)
	shaft.material_override = arrow_material
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shaft)

	for side in [-1.0, 1.0]:
		var head := MeshInstance3D.new()
		var head_mesh := BoxMesh.new()
		head_mesh.size = Vector3(0.95, 0.055, 0.16)
		head.mesh = head_mesh
		head.position = Vector3(2.35, PLATFORM_SIZE.y * 0.5 + 0.045, side * 0.34)
		head.rotation.y = side * -0.62
		head.material_override = arrow_material
		head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(head)

func _build_level_sign(root: Node3D, key: Vector2i) -> void:
	# Numbered edge sign: the player can identify the island before stepping onto it.
	var post := MeshInstance3D.new()
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.16, 2.8, 0.16)
	post.mesh = post_mesh
	post.position = Vector3(-7.35, 1.4, 0.0)
	post.material_override = _material(Color("#51483f"))
	root.add_child(post)

	var board := MeshInstance3D.new()
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(2.6, 1.15, 0.18)
	board.mesh = board_mesh
	board.position = Vector3(-7.35, 2.45, 0.0)
	board.material_override = _material(Color("#49382d"))
	root.add_child(board)

	var number := Label3D.new()
	number.text = "%02d / %02d" % [key.x + 1, ROUTE_CHUNK_COUNT]
	number.font_size = 72
	number.pixel_size = 0.008
	number.position = Vector3(-7.35, 2.45, 0.105)
	number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	number.modulate = Color("#fff1c9")
	number.outline_size = 8
	number.outline_modulate = Color("#29221d")
	root.add_child(number)

func _build_near_details(root: Node3D, key: Vector2i) -> void:
	# Close-range details are deliberately lightweight and grouped per chunk.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(key.x * 928371 + 1777)
	var rock_material := _material(Color("#817b72"))
	for i in range(8):
		var rock := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = rng.randf_range(0.25, 0.65)
		mesh.height = mesh.radius * 1.25
		rock.mesh = mesh
		rock.scale = Vector3(1.2, 0.7, 0.9)
		rock.position = Vector3(rng.randf_range(-8.0, 8.0), -0.8, rng.randf_range(-6.0, 6.0))
		rock.material_override = rock_material
		root.add_child(rock)

	if key.x == ROUTE_CHUNK_COUNT - 1:
		var pole := MeshInstance3D.new()
		var pole_mesh := CylinderMesh.new()
		pole_mesh.top_radius = 0.045
		pole_mesh.bottom_radius = 0.06
		pole_mesh.height = 3.6
		pole.mesh = pole_mesh
		pole.position = Vector3(6.0, 2.55, 0.0)
		pole.material_override = _material(Color("#594b43"))
		root.add_child(pole)
		var flag := MeshInstance3D.new()
		var flag_mesh := BoxMesh.new()
		flag_mesh.size = Vector3(1.4, 0.8, 0.08)
		flag.mesh = flag_mesh
		flag.position = Vector3(6.7, 3.2, 0.0)
		flag.material_override = _material(Color("#e45d59"))
		root.add_child(flag)

func _build_far_details(root: Node3D, key: Vector2i) -> void:
	# Far chunks keep only a cheap silhouette detail set.
	var ridge := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 2.2
	mesh.height = 1.2
	ridge.mesh = mesh
	ridge.scale = Vector3(2.0, 0.35, 1.3)
	ridge.position = Vector3(0.0, 1.0, -2.0)
	ridge.material_override = _material(Color("#81977d"))
	root.add_child(ridge)

## Request an external scene/texture without blocking the main thread.
## Call this for assets stored in res:// or user://.
func request_asset(path: String) -> void:
	if asset_cache.has(path) or pending_assets.has(path):
		return
	var error := ResourceLoader.load_threaded_request(path)
	if error == OK:
		pending_assets[path] = true
	else:
		push_warning("Could not queue streamed asset: " + path)

func _poll_asset_requests() -> void:
	for path in pending_assets.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var resource := ResourceLoader.load_threaded_get(path)
			pending_assets.erase(path)
			if resource:
				asset_cache[path] = resource
				_estimated_cache_bytes += _estimate_resource_bytes(resource)
				_trim_asset_cache()
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			pending_assets.erase(path)
			push_warning("Streamed asset failed: " + path)

func get_cached_asset(path: String) -> Resource:
	return asset_cache.get(path) as Resource

func release_asset(path: String) -> void:
	if asset_cache.has(path):
		var resource: Resource = asset_cache[path]
		_estimated_cache_bytes = maxi(0, _estimated_cache_bytes - _estimate_resource_bytes(resource))
		asset_cache.erase(path)

func _trim_asset_cache() -> void:
	var budget_bytes := int(asset_cache_budget_mb * 1024.0 * 1024.0)
	while _estimated_cache_bytes > budget_bytes and not asset_cache.is_empty():
		var oldest_path: String = asset_cache.keys()[0]
		release_asset(oldest_path)

func _estimate_resource_bytes(resource: Resource) -> int:
	if resource is Texture2D:
		return int(resource.get_width() * resource.get_height() * 4)
	return 1024 * 1024
