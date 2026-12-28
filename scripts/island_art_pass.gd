extends Node3D
## Shared AAA-style polish pass for all four route islands.
## Uses deterministic MultiMesh scatter to add density without thousands of nodes.
## External landmark scenes can be placed in res://assets/islands/ and added as
## PackedScene children when the corresponding art asset is ready.

var theme: int = 0
var rng := RandomNumberGenerator.new()

const PALETTES := [
	[Color("#668f43"), Color("#9dbd61"), Color("#d5c18a"), Color("#594b3c")],
	[Color("#566b50"), Color("#8b8a78"), Color("#b9a98b"), Color("#45484a")],
	[Color("#a64f32"), Color("#dc853e"), Color("#e6bd67"), Color("#68432f")],
	[Color("#76bfd8"), Color("#d9f5ff"), Color("#a8e5f4"), Color("#557f99")]
]

func _ready() -> void:
	rng.seed = 18431 + theme * 7919
	_add_ground_scatter()
	_add_edge_detail()
	_add_accent_lighting()

func _mat(color: Color, roughness: float = 0.88, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m

func _add_multimesh(mesh: Mesh, material: Material, transforms: Array[Transform3D], name_value: String) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = name_value
	instance.multimesh = mm
	instance.material_override = material
	add_child(instance)

func _add_ground_scatter() -> void:
	var palette: Array = PALETTES[clampi(theme, 0, 3)]
	var blade_mesh := PrismMesh.new()
	blade_mesh.size = Vector3(0.12, 0.42, 0.055)
	var grass_transforms: Array[Transform3D] = []
	for i in range(105):
		var angle := rng.randf_range(0.0, TAU)
		var radius := sqrt(rng.randf()) * 8.15
		var pos := Vector3(cos(angle) * radius, 0.88, sin(angle) * radius)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		basis = basis.scaled(Vector3(rng.randf_range(0.7, 1.5), rng.randf_range(0.65, 1.4), 1.0))
		grass_transforms.append(Transform3D(basis, pos))
	_add_multimesh(blade_mesh, _mat(palette[1]), grass_transforms, "MicroFoliage")

	var pebble_mesh := SphereMesh.new()
	pebble_mesh.radial_segments = 7
	pebble_mesh.rings = 4
	var pebble_transforms: Array[Transform3D] = []
	for i in range(48):
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(6.7, 9.0)
		var pos := Vector3(cos(angle) * radius, 0.78, sin(angle) * radius)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		basis = basis.scaled(Vector3(rng.randf_range(0.12, 0.38), rng.randf_range(0.08, 0.2), rng.randf_range(0.12, 0.34)))
		pebble_transforms.append(Transform3D(basis, pos))
	_add_multimesh(pebble_mesh, _mat(palette[2]), pebble_transforms, "RimPebbles")

func _add_edge_detail() -> void:
	var palette: Array = PALETTES[clampi(theme, 0, 3)]
	var rock_mesh := SphereMesh.new()
	rock_mesh.radial_segments = 8
	rock_mesh.rings = 5
	var transforms: Array[Transform3D] = []
	for i in range(26):
		var angle := TAU * float(i) / 26.0 + rng.randf_range(-0.08, 0.08)
		var radius := rng.randf_range(8.25, 9.15)
		var pos := Vector3(cos(angle) * radius, -0.45 - rng.randf_range(0.0, 0.65), sin(angle) * radius)
		var basis := Basis(Vector3.UP, angle)
		basis = basis.scaled(Vector3(rng.randf_range(0.45, 0.95), rng.randf_range(0.28, 0.7), rng.randf_range(0.5, 1.05)))
		transforms.append(Transform3D(basis, pos))
	_add_multimesh(rock_mesh, _mat(palette[3]), transforms, "LayeredIslandRim")

	# Small theme-coded accent clusters around the outer walkable edge.
	for i in range(9):
		var angle := TAU * (float(i) + 0.35) / 9.0
		var pos := Vector3(cos(angle) * 7.65, 0.92, sin(angle) * 7.65)
		if theme == 3:
			_add_crystal_cluster(pos)
		elif theme == 2:
			_add_leaf_cluster(pos, palette)
		elif theme == 1:
			_add_ruin_marker(pos)
		else:
			_add_flower_cluster(pos, palette)

func _add_crystal_cluster(pos: Vector3) -> void:
	var crystal_mat := _mat(Color("#b8f0ff"), 0.18, 0.65)
	for i in range(3):
		var crystal := MeshInstance3D.new()
		var mesh := PrismMesh.new()
		mesh.size = Vector3(0.24 + float(i) * 0.08, 0.85 + float(i) * 0.32, 0.24 + float(i) * 0.07)
		crystal.mesh = mesh
		crystal.position = pos + Vector3((float(i) - 1.0) * 0.2, mesh.size.y * 0.5, 0.0)
		crystal.rotation.z = (float(i) - 1.0) * 0.12
		crystal.material_override = crystal_mat
		add_child(crystal)

func _add_leaf_cluster(pos: Vector3, palette: Array) -> void:
	for i in range(5):
		var leaf := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radial_segments = 7
		mesh.rings = 4
		leaf.mesh = mesh
		leaf.position = pos + Vector3(rng.randf_range(-0.38, 0.38), 0.12, rng.randf_range(-0.34, 0.34))
		leaf.scale = Vector3(0.24, 0.08, 0.15)
		leaf.rotation.y = rng.randf_range(0.0, TAU)
		leaf.material_override = _mat(palette[rng.randi_range(0, 2)])
		add_child(leaf)

func _add_ruin_marker(pos: Vector3) -> void:
	var stone := _mat(Color("#9a9282"))
	var pillar := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.16
	mesh.bottom_radius = 0.22
	mesh.height = 0.9
	mesh.radial_segments = 7
	pillar.mesh = mesh
	pillar.position = pos + Vector3(0, 0.45, 0)
	pillar.material_override = stone
	add_child(pillar)
	var cap := MeshInstance3D.new()
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(0.58, 0.14, 0.52)
	cap.mesh = cap_mesh
	cap.position = pos + Vector3(0, 0.94, 0)
	cap.material_override = stone
	add_child(cap)

func _add_flower_cluster(pos: Vector3, palette: Array) -> void:
	for i in range(4):
		var flower := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radial_segments = 7
		mesh.rings = 4
		flower.mesh = mesh
		flower.position = pos + Vector3(rng.randf_range(-0.32, 0.32), 0.12, rng.randf_range(-0.3, 0.3))
		flower.scale = Vector3(0.12, 0.09, 0.12)
		flower.material_override = _mat(Color("#f3d48b") if i % 2 == 0 else Color("#e9a5a7"))
		add_child(flower)

func _add_accent_lighting() -> void:
	var light := OmniLight3D.new()
	light.name = "IslandAccentLight"
	light.position = Vector3(0.0, 4.2, -5.8)
	light.omni_range = 10.0
	light.light_energy = 0.48 if theme != 3 else 0.72
	light.shadow_enabled = false
	match theme:
		0: light.light_color = Color("#ffe3a6")
		1: light.light_color = Color("#d9d2b8")
		2: light.light_color = Color("#ffb56e")
		3: light.light_color = Color("#8be4ff")
	add_child(light)
