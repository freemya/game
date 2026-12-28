extends Node3D
## Camera/player-driven world streamer for Godot 4.3.
## World chunks are created only near the player/camera and freed outside the unload radius.

@export var chunk_size := 22.0
@export_range(1, 5, 1) var load_radius := 2
@export_range(2, 7, 1) var unload_radius := 3
@export_range(1, 32, 1) var max_loaded_chunks := 9
@export var update_interval := 0.25
@export var predictive_prefetch_seconds := 0.8
@export var asset_cache_budget_mb := 256.0

const ROUTE_CHUNK_COUNT := 6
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
	var camera_chunk := _world_to_chunk(_camera_position())
	var center := player_chunk
	if camera_chunk.distance_to(player_chunk) <= 1:
		center = Vector2i(roundi((player_chunk.x + camera_chunk.x) * 0.5), roundi((player_chunk.y + camera_chunk.y) * 0.5))

	if not force and center == _last_center:
		return
	_last_center = center

	# Unload first so newly needed chunks have room under the active-chunk cap.
	# A wider unload radius prevents repeated load/unload churn at boundaries.
	for key in loaded_chunks.keys():
		var player_distance := Vector2(key.x - player_chunk.x, key.y - player_chunk.y).length()
		var camera_distance := Vector2(key.x - camera_chunk.x, key.y - camera_chunk.y).length()
		if minf(player_distance, camera_distance) > float(unload_radius):
			_unload_chunk(key)

	var wanted: Array[Vector2i] = []
	# Keep the player's current chunk first.
	_add_wanted_chunk(wanted, player_chunk)

	# Predict movement so the next chunk can be ready before the player reaches it.
	if target is CharacterBody3D:
		var body := target as CharacterBody3D
		var predicted_position := target.global_position + Vector3(body.velocity.x, 0.0, body.velocity.z) * predictive_prefetch_seconds
		_add_wanted_chunk(wanted, _world_to_chunk(predicted_position))

	# Then load the camera neighborhood from near to far.
	for ring in range(load_radius + 1):
		for x in range(center.x - ring, center.x + ring + 1):
			for z in range(center.y - ring, center.y + ring + 1):
				if maxi(absi(x - center.x), absi(z - center.y)) != ring:
					continue
				var key := Vector2i(x, z)
				if _is_route_chunk(key) and not wanted.has(key):
					wanted.append(key)

	for key in wanted:
		if loaded_chunks.size() >= max_loaded_chunks:
			break
		if not loaded_chunks.has(key):
			_load_chunk(key)

func _add_wanted_chunk(wanted: Array[Vector2i], key: Vector2i) -> void:
	if _is_route_chunk(key) and not wanted.has(key):
		wanted.append(key)

func _is_route_chunk(key: Vector2i) -> bool:
	# First milestone route: six floating-island chunks along the X axis.
	return key.x >= 0 and key.x < ROUTE_CHUNK_COUNT and key.y == 0

func _load_chunk(key: Vector2i) -> void:
	var root := Node3D.new()
	root.name = "Chunk_%d_%d" % [key.x, key.y]
	root.position = Vector3(float(key.x) * chunk_size, float(key.x) * 0.85, sin(float(key.x) * 0.62) * 3.5)
	add_child(root)
	_build_platform(root, key)
	if _is_near_player(key):
		_build_near_details(root, key)
	else:
		_build_far_details(root, key)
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

func _build_platform(root: Node3D, key: Vector2i) -> void:
	var tint := Color("#b99a72") if key.x % 2 == 0 else Color("#9eae8a")
	var top := MeshInstance3D.new()
	var top_mesh := BoxMesh.new()
	top_mesh.size = PLATFORM_SIZE
	top.mesh = top_mesh
	top.material_override = _material(tint)
	root.add_child(top)

	var underside := MeshInstance3D.new()
	var under_mesh := BoxMesh.new()
	under_mesh.size = Vector3(PLATFORM_SIZE.x * 0.92, 2.8, PLATFORM_SIZE.z * 0.92)
	underside.mesh = under_mesh
	underside.position.y = -2.05
	underside.material_override = _material(Color(tint.r * 0.48, tint.g * 0.43, tint.b * 0.4))
	root.add_child(underside)

	var body := StaticBody3D.new()
	root.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = PLATFORM_SIZE
	collision.shape = shape
	body.add_child(collision)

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
