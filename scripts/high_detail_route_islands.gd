extends Node3D
## Art-directed high-detail islands for route islands 2-4.
## theme 1: ancient cliff ruins; theme 2: autumn woodland; theme 3: frozen citadel.

var theme: int = 1
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 7300 + theme * 991
	_build_base()
	match theme:
		1: _build_ruins()
		2: _build_autumn()
		3: _build_ice()

func _mat(color: Color, roughness: float = 0.86, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material, scale_value: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = pos
	n.scale = scale_value
	n.rotation = rot
	n.material_override = material
	parent.add_child(n)
	return n

func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mesh(parent, m, pos, material, Vector3.ONE, rot)

func _rock(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radial_segments = 9
	m.rings = 6
	var n := _mesh(parent, m, pos, material, size, Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(0.0, TAU), rng.randf_range(-0.35, 0.35)))
	return n

func _cone(parent: Node3D, pos: Vector3, height: float, radius: float, material: Material, sides: int = 7) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = 0.025
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = sides
	return _mesh(parent, m, pos, material)

func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, sides: int = 12) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = sides
	return _mesh(parent, m, pos, material)

func _tree(pos: Vector3, height: float, palette: Array, pine: bool = false) -> void:
	var trunk_mat := _mat(Color("#65452f"))
	_cone(self, pos + Vector3(0, height * 0.28, 0), height * 0.58, 0.19, trunk_mat, 7)
	if pine:
		for layer in range(4):
			var h: float = height * (0.34 - float(layer) * 0.045)
			_cone(self, pos + Vector3(0, height * 0.42 + float(layer) * height * 0.12, 0), h, height * (0.18 - float(layer) * 0.018), _mat(palette[layer % palette.size()]), 7)
	else:
		for clump in range(5):
			var offset := Vector3(rng.randf_range(-0.35, 0.35), height * 0.68 + rng.randf_range(-0.1, 0.22), rng.randf_range(-0.35, 0.35))
			var s := SphereMesh.new()
			s.radial_segments = 10
			s.rings = 7
			_mesh(self, s, pos + offset, _mat(palette[clump % palette.size()]), Vector3(height * 0.19, height * 0.17, height * 0.19))

func _building(pos: Vector3, size: Vector3, wall: Color, roof: Color, tower: bool = false) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	_box(self, pos + Vector3(0, h * 0.5, 0), Vector3(w, h, d), _mat(wall))
	_box(self, pos + Vector3(0, h * 0.3, d * 0.51), Vector3(w * 0.2, h * 0.55, 0.06), _mat(Color("#302d32")))
	for side in [-1.0, 1.0]:
		_box(self, pos + Vector3(side * w * 0.32, h * 0.66, d * 0.515), Vector3(w * 0.13, h * 0.2, 0.055), _mat(Color("#f4d99a"), 0.34))
	var roof_mat := _mat(roof, 0.72)
	var roof_mesh := PrismMesh.new()
	roof_mesh.size = Vector3(w * 1.28, h * 0.42, d * 1.28)
	_mesh(self, roof_mesh, pos + Vector3(0, h + h * 0.18, 0), roof_mat)
	if tower:
		_cylinder(self, pos + Vector3(0, h + 1.1, 0), w * 0.3, 2.0, _mat(wall), 10)
		_cone(self, pos + Vector3(0, h + 2.35, 0), 0.9, w * 0.38, roof_mat, 9)

func _path(points: int, material: Material, width: float = 1.5) -> void:
	for i in range(points):
		var t: float = float(i) / float(maxi(1, points - 1))
		var z: float = 7.0 - t * 14.0
		var x: float = sin(t * PI * 1.35) * 2.0
		_box(self, Vector3(x, 0.77, z), Vector3(width + rng.randf_range(-0.18, 0.18), 0.16, 0.78), material, Vector3(0, sin(t * 8.0) * 0.12, 0))

func _waterfall(x: float, z: float, height: float, width: float, color: Color) -> void:
	var m := PlaneMesh.new()
	m.size = Vector2(width, height)
	var water := _mat(color, 0.16, 0.12)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mesh(self, m, Vector3(x, -height * 0.5 - 0.1, z), water, Vector3.ONE, Vector3(PI * 0.5, 0, 0))
	for i in range(4):
		_rock(self, Vector3(x + rng.randf_range(-width, width), -height + 0.3, z + rng.randf_range(-0.5, 0.5)), Vector3(0.45, 0.2, 0.4), _mat(Color("#d9f7fb")))

func _build_base() -> void:
	var stone := _mat(Color("#625d59") if theme == 1 else (Color("#655047") if theme == 2 else Color("#668da3")))
	var top := _mat(Color("#77786d") if theme == 1 else (Color("#8e6948") if theme == 2 else Color("#d9f2fa")))
	_cylinder(self, Vector3(0, -1.65, 0), 9.5, 2.0, stone, 18)
	for i in range(22):
		var a: float = TAU * float(i) / 22.0
		var r: float = 7.3 + rng.randf_range(-0.9, 1.1)
		_rock(self, Vector3(cos(a) * r, -2.5 - rng.randf_range(0.0, 1.4), sin(a) * r), Vector3(rng.randf_range(1.0, 1.9), rng.randf_range(1.4, 2.4), rng.randf_range(1.0, 1.8)), stone)
	_cylinder(self, Vector3(0, 0.38, 0), 9.8, 0.58, top, 32)
	var body := StaticBody3D.new()
	body.name = "WalkableSurface"
	add_child(body)
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 9.45
	shape.height = 0.72
	collision.shape = shape
	collision.position.y = 0.38
	body.add_child(collision)
	_path(17, _mat(Color("#b6a58b") if theme == 1 else (Color("#76523a") if theme == 2 else Color("#a9dbe9"))), 1.7)

func _build_ruins() -> void:
	var rock_dark := _mat(Color("#484c50"))
	var rock_light := _mat(Color("#999187"))
	var moss := _mat(Color("#64734e"))
	for i in range(30):
		var a: float = rng.randf_range(0.0, TAU)
		var r: float = rng.randf_range(7.0, 9.1)
		_rock(self, Vector3(cos(a) * r, rng.randf_range(0.65, 1.25), sin(a) * r), Vector3(rng.randf_range(0.7, 1.7), rng.randf_range(0.5, 1.2), rng.randf_range(0.7, 1.6)), rock_light if i % 3 == 0 else rock_dark)
	for i in range(7):
		var x: float = -7.0 + float(i) * 2.3
		_cylinder(self, Vector3(x, 1.65, -5.5), 0.42, 2.2, rock_light, 10)
		_cylinder(self, Vector3(x, 2.82, -5.5), 0.58, 0.22, _mat(Color("#c2a66f")), 10)
		if i % 2 == 0:
			_box(self, Vector3(x, 3.35, -5.5), Vector3(0.18, 0.9, 0.18), moss)
	_building(Vector3(-2.0, 0.72, -2.9), Vector3(4.2, 2.8, 3.2), Color("#aaa08f"), Color("#56504a"), true)
	_building(Vector3(5.3, 0.72, -3.0), Vector3(2.2, 2.0, 2.3), Color("#8f877c"), Color("#4b4b4a"), true)
	_building(Vector3(-6.0, 0.72, 1.5), Vector3(2.4, 1.6, 2.1), Color("#938b7e"), Color("#5a5149"))
	for i in range(5):
		_box(self, Vector3(-5.0 + float(i) * 2.1, 0.9, 3.2), Vector3(1.7, 0.22, 0.8), rock_light, Vector3(0, 0.08 * float(i), 0))
	_waterfall(-7.3, 2.0, 5.6, 1.8, Color("#77d7ed"))
	_waterfall(6.5, 3.0, 6.2, 2.0, Color("#8ce4f3"))
	for i in range(9):
		_tree(Vector3(rng.randf_range(-8, 8), 0.72, rng.randf_range(-7, 7)), rng.randf_range(2.0, 3.1), [Color("#385a42"), Color("#55714b"), Color("#77825a")], true)

func _build_autumn() -> void:
	var leaves: Array = [Color("#b94f32"), Color("#dc7838"), Color("#e6a34b"), Color("#8e4938"), Color("#d5b45b")]
	var wood := _mat(Color("#765039"))
	var rail := _mat(Color("#9a6841"))
	for i in range(25):
		var x: float = rng.randf_range(-8.0, 8.0)
		var z: float = rng.randf_range(-7.0, 7.0)
		_tree(Vector3(x, 0.72, z), rng.randf_range(3.0, 4.5), leaves, false)
	# Raised timber boardwalk with visible joists and handrails.
	for i in range(15):
		var z: float = 6.8 - float(i) * 0.96
		var x: float = sin(float(i) * 0.28) * 1.9
		_box(self, Vector3(x, 1.02, z), Vector3(2.9, 0.16, 0.86), wood)
		_box(self, Vector3(x, 0.78, z), Vector3(3.0, 0.16, 0.16), rail)
		if i % 3 == 0:
			for side in [-1.0, 1.0]:
				_cone(self, Vector3(x + side * 1.25, 1.55, z), 1.1, 0.09, rail, 6)
	_building(Vector3(-3.9, 0.72, -3.8), Vector3(3.1, 2.1, 2.8), Color("#b27b50"), Color("#713f30"))
	_building(Vector3(4.2, 0.72, -4.0), Vector3(2.6, 2.4, 2.5), Color("#c18a59"), Color("#824631"), true)
	for x in [-6.0, 6.0]:
		_cone(self, Vector3(x, 1.65, 1.6), 2.0, 0.08, wood)
		var glow := _mat(Color("#ffc66d"), 0.24, 0.08)
		glow.emission_enabled = true
		glow.emission = Color("#ff9c42")
		glow.emission_energy_multiplier = 1.4
		_box(self, Vector3(x, 2.55, 1.6), Vector3(0.42, 0.52, 0.42), glow)
	for i in range(18):
		var a: float = TAU * float(i) / 18.0
		_rock(self, Vector3(cos(a) * 8.6, 0.82, sin(a) * 7.8), Vector3(0.35, 0.16, 0.28), _mat(leaves[i % leaves.size()]))

func _build_ice() -> void:
	var ice := _mat(Color("#a8e8f7"), 0.18, 0.12)
	var deep_ice := _mat(Color("#5ab7d6"), 0.2, 0.16)
	var snow := _mat(Color("#f0fbff"), 0.28)
	var glow := _mat(Color("#9ceaff"), 0.16, 0.1)
	glow.emission_enabled = true
	glow.emission = Color("#55cfff")
	glow.emission_energy_multiplier = 1.1
	for i in range(22):
		var x: float = rng.randf_range(-8.0, 8.0)
		var z: float = rng.randf_range(-7.0, 7.0)
		var h: float = rng.randf_range(1.2, 3.8)
		_cone(self, Vector3(x, 0.9 + h * 0.5, z), h, rng.randf_range(0.28, 0.62), ice if i % 2 == 0 else deep_ice, 5)
		_cone(self, Vector3(x + 0.12, 0.9 + h * 0.42, z + 0.06), h * 0.68, 0.12, snow, 5)
	_building(Vector3(-2.2, 0.72, -3.2), Vector3(4.0, 2.8, 3.0), Color("#b8e4ef"), Color("#4c9bbd"), true)
	_building(Vector3(5.0, 0.72, -3.8), Vector3(2.4, 2.0, 2.3), Color("#d8f4fa"), Color("#6bbbd4"), true)
	_building(Vector3(-6.0, 0.72, 2.0), Vector3(2.2, 1.7, 2.0), Color("#c8eaf2"), Color("#5ca9c8"))
	for i in range(8):
		var x: float = -7.0 + float(i) * 2.0
		_cone(self, Vector3(x, 1.8, -6.4), 2.2 + float(i % 3) * 0.5, 0.48, ice, 5)
	for i in range(12):
		var a: float = TAU * float(i) / 12.0
		_rock(self, Vector3(cos(a) * 8.2, 0.84, sin(a) * 7.8), Vector3(0.9, 0.24, 0.7), snow)
	for x in [-6.8, 6.8]:
		_waterfall(x, 2.5, 5.8, 1.3, Color("#b5f2ff"))
		_cylinder(self, Vector3(x, 1.35, 4.2), 0.09, 1.3, glow, 8)
	for i in range(8):
		_rock(self, Vector3(rng.randf_range(-7, 7), 0.84, rng.randf_range(-6, 6)), Vector3(0.8, 0.12, 0.6), snow)
