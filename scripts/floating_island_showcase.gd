extends Node3D
## Art-directed first floating island inspired by the supplied reference image.
## Built from reusable meshes so the whole scene remains editable in Godot.

const GREEN := Color("#6e9a45")
const DEEP_GREEN := Color("#315d3a")
const STONE := Color("#75685a")
const LIGHT_STONE := Color("#b29a78")
const GOLD := Color("#d6a84f")
const WATER := Color("#36b9df")
const WATER_DARK := Color("#167eaf")
const WOOD := Color("#795036")
const CREAM := Color("#d8bd8c")

func _ready() -> void:
	_build_island()

func _mat(color: Color, roughness: float = 0.82, metallic: float = 0.0) -> StandardMaterial3D:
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

func _cylinder(parent: Node3D, pos: Vector3, top_r: float, bottom_r: float, height: float, material: Material, sides: int = 12) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = height
	m.radial_segments = sides
	m.rings = 2
	return _mesh(parent, m, pos, material)

func _sphere(parent: Node3D, pos: Vector3, size: Vector3, material: Material, detail: int = 12) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radial_segments = detail
	m.rings = maxi(6, detail / 2)
	return _mesh(parent, m, pos, material, size)

func _roof(parent: Node3D, center: Vector3, width: float, depth: float, height: float, material: Material) -> void:
	# Four sloped roof planes, with a slightly raised ridge for a crafted silhouette.
	var base := [
		Vector3(-width * 0.5, 0, -depth * 0.5), Vector3(width * 0.5, 0, -depth * 0.5),
		Vector3(width * 0.5, 0, depth * 0.5), Vector3(-width * 0.5, 0, depth * 0.5)
	]
	var ridge := [
		Vector3(-width * 0.12, height, 0), Vector3(width * 0.12, height, 0)
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tri(st, base[0], base[1], ridge[1])
	_add_tri(st, base[0], ridge[1], ridge[0])
	_add_tri(st, base[1], base[2], ridge[1])
	_add_tri(st, base[2], base[3], ridge[0])
	_add_tri(st, base[2], ridge[0], ridge[1])
	_add_tri(st, base[3], base[0], ridge[0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = center
	mi.material_override = material
	parent.add_child(mi)
	_box(parent, center + Vector3(0, 0.035, 0), Vector3(width * 1.08, 0.09, depth * 1.08), _mat(GOLD, 0.42, 0.45))

func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 0)); st.add_vertex(b)
	st.set_uv(Vector2(0.5, 1)); st.add_vertex(c)

func _building(parent: Node3D, pos: Vector3, size: Vector3, tiers: int = 2, tower: bool = false) -> void:
	var b := Node3D.new()
	b.position = pos
	parent.add_child(b)
	var wall := _mat(Color("#a98a61"))
	var dark := _mat(Color("#493c32"))
	var roof_mat := _mat(Color("#765039"))
	var trim := _mat(GOLD, 0.38, 0.42)
	var w := size.x
	var d := size.z
	var h := size.y
	_box(b, Vector3(0, h * 0.5, 0), Vector3(w, h, d), wall)
	_box(b, Vector3(0, 0.18, d * 0.505), Vector3(w * 0.9, 0.22, 0.08), trim)
	# Deep doorway and small inset windows.
	_box(b, Vector3(0, h * 0.34, d * 0.507), Vector3(w * 0.22, h * 0.54, 0.045), dark)
	for side in [-1.0, 1.0]:
		_box(b, Vector3(side * w * 0.31, h * 0.63, d * 0.51), Vector3(w * 0.13, h * 0.2, 0.05), _mat(Color("#e9c77c"), 0.35))
		_box(b, Vector3(side * w * 0.31, h * 0.63, d * 0.535), Vector3(0.045, h * 0.24, 0.035), dark)
	for tier in range(tiers):
		var factor := 1.0 - float(tier) * 0.22
		var roof_width := w * factor * 1.35
		var roof_depth := d * factor * 1.35
		var y := h + float(tier) * (h * 0.32 + 0.16)
		_roof(b, Vector3(0, y, 0), roof_width, roof_depth, h * 0.42, roof_mat)
		_box(b, Vector3(0, y + h * 0.42 + 0.06, 0), Vector3(roof_width * 0.18, 0.16, roof_depth * 0.18), trim)
	if tower:
		_cylinder(b, Vector3(0, h + 1.0, 0), w * 0.23, w * 0.31, 2.0, wall, 10)
		_cylinder(b, Vector3(0, h + 2.1, 0), w * 0.4, w * 0.28, 0.5, trim, 10)
		_cylinder(b, Vector3(0, h + 2.7, 0), 0.0, w * 0.34, 0.85, roof_mat, 10)
		_sphere(b, Vector3(0, h + 3.18, 0), Vector3(0.18, 0.22, 0.18), trim, 10)

func _tree(parent: Node3D, pos: Vector3, tall: float, pine: bool = false) -> void:
	var t := Node3D.new()
	t.position = pos
	parent.add_child(t)
	_cylinder(t, Vector3(0, tall * 0.32, 0), 0.12, 0.22, tall * 0.65, _mat(Color("#63442f")), 8)
	if pine:
		for layer in range(4):
			var h := tall * (0.36 - float(layer) * 0.055)
			_cylinder(t, Vector3(0, tall * 0.45 + float(layer) * tall * 0.13, 0), 0.02, tall * (0.18 - float(layer) * 0.018), h, _mat([Color("#28563b"), Color("#326b43"), Color("#477d49"), Color("#65934c")][layer]), 7)
	else:
		_sphere(t, Vector3(0, tall * 0.8, 0), Vector3(tall * 0.42, tall * 0.32, tall * 0.4), _mat(Color("#4e8648")))
		_sphere(t, Vector3(-tall * 0.17, tall * 0.83, 0.04), Vector3(tall * 0.28, tall * 0.25, tall * 0.3), _mat(Color("#75a950")))
		_sphere(t, Vector3(tall * 0.15, tall * 0.91, -0.05), Vector3(tall * 0.26, tall * 0.24, tall * 0.27), _mat(Color("#609947")))

func _pool(parent: Node3D, pos: Vector3, radius: float) -> void:
	_cylinder(parent, pos + Vector3(0, -0.08, 0), radius, radius * 0.96, 0.18, _mat(Color("#d7c18e")), 32)
	_cylinder(parent, pos, radius * 0.91, radius * 0.91, 0.09, _mat(WATER, 0.16, 0.18), 32)
	_sphere(parent, pos + Vector3(-radius * 0.22, 0.06, -radius * 0.12), Vector3(radius * 0.28, 0.018, radius * 0.12), _mat(Color("#a6ecf5"), 0.12), 20)

func _waterfall(parent: Node3D, pos: Vector3, width: float, height: float) -> void:
	var water_mat := _mat(Color(0.24, 0.78, 0.94, 0.82), 0.12, 0.12)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(width, height)
	_mesh(parent, sheet, pos, water_mat, Vector3.ONE, Vector3(PI * 0.5, 0, 0))
	var foam := _mat(Color("#d8fbff"), 0.2)
	_sphere(parent, pos + Vector3(-width * 0.32, -height * 0.45, 0.08), Vector3(width * 0.18, 0.18, 0.12), foam)

func _path(parent: Node3D) -> void:
	var path_mat := _mat(Color("#c9b58e"))
	var dark_mat := _mat(Color("#8c765b"))
	for i in range(18):
		var z := -7.2 + float(i) * 0.82
		var x := sin(float(i) * 0.23) * 1.4
		var stone := _box(parent, Vector3(x, 0.62, z), Vector3(1.55, 0.16, 0.72), path_mat, Vector3(0, sin(float(i)) * 0.08, 0))
		stone.material_override = path_mat if i % 3 != 0 else dark_mat

func _build_island() -> void:
	# Floating crag: broad crown with a broken, tapered underside rather than a flat cylinder.
	_cylinder(self, Vector3(0, -1.55, 0), 10.8, 2.0, 4.6, _mat(STONE), 18)
	for i in range(18):
		var a := TAU * float(i) / 18.0
		var r := 7.6 + sin(float(i) * 2.3) * 1.2
		var rock := _sphere(self, Vector3(cos(a) * r, -2.35 - float(i % 3) * 0.65, sin(a) * r), Vector3(1.5, 2.2, 1.45), _mat(LIGHT_STONE if i % 4 == 0 else STONE), 10)
		rock.rotation = Vector3(0.2 * sin(a), a, 0.18 * cos(a))
	for i in range(7):
		var a := float(i) * TAU / 7.0
		_cylinder(self, Vector3(cos(a) * 4.1, -4.25 - float(i % 2) * 0.5, sin(a) * 4.1), 0.15, 0.9, 2.6, _mat(STONE), 7)

	# Broad grassy crown and safe, level walking surface.
	_cylinder(self, Vector3(0, 0.43, 0), 10.9, 10.4, 0.55, _mat(GREEN), 32)
	var body := StaticBody3D.new()
	body.name = "WalkableSurface"
	add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(20.2, 0.65, 18.2)
	collision.shape = shape
	collision.position = Vector3(0, 0.48, 0)
	body.add_child(collision)

	# Two pools, stepping-stone walkways and cascading falls.
	_pool(self, Vector3(-5.6, 0.78, 1.1), 2.7)
	_pool(self, Vector3(4.6, 0.78, 1.6), 3.25)
	_path(self)
	_waterfall(self, Vector3(-5.5, -1.45, 2.0), 1.9, 5.6)
	_waterfall(self, Vector3(5.0, -1.5, 3.3), 2.2, 6.1)
	_waterfall(self, Vector3(0.4, -2.0, -7.6), 1.45, 4.2)

	# Forested ridge behind the settlement.
	for i in range(17):
		var x := -8.4 + float(i) * 0.98
		var z := -6.4 + sin(float(i) * 0.72) * 1.1
		_tree(self, Vector3(x, 0.7, z), 3.1 + float(i % 4) * 0.35, true)
	for i in range(7):
		_tree(self, Vector3(-8.2 + float(i) * 2.7, 0.72, 5.6 + sin(float(i)) * 0.8), 2.5 + float(i % 3) * 0.4, false)

	# Main stepped sanctuary, side tower and small cliffside houses.
	_building(self, Vector3(-0.8, 0.72, -3.2), Vector3(3.7, 2.25, 3.0), 3, false)
	_building(self, Vector3(5.8, 0.72, -3.7), Vector3(2.4, 2.1, 2.5), 2, true)
	_building(self, Vector3(-6.8, 0.72, -2.0), Vector3(2.5, 1.8, 2.4), 2, true)
	_building(self, Vector3(2.6, 0.72, 5.3), Vector3(2.1, 1.55, 2.0), 1, false)
	_building(self, Vector3(-3.7, 0.72, 5.2), Vector3(1.9, 1.45, 1.8), 1, false)

	# Small bridges, retaining walls, lamps and flowers add scale cues.
	_box(self, Vector3(-2.4, 0.86, 1.8), Vector3(3.8, 0.2, 0.62), _mat(WOOD), Vector3(0, -0.18, 0))
	_box(self, Vector3(2.0, 0.86, 2.4), Vector3(3.3, 0.2, 0.62), _mat(WOOD), Vector3(0, 0.2, 0))
	for side in [-1.0, 1.0]:
		for i in range(4):
			var px: float = float(side) * (8.7 - float(i) * 0.28)
			_box(self, Vector3(px, 0.92, -1.5 + float(i) * 1.05), Vector3(0.36, 0.52, 0.72), _mat(LIGHT_STONE))
	for i in range(22):
		var a := float(i) * TAU / 22.0
		var p := Vector3(cos(a) * 8.7, 0.91, sin(a) * 7.7)
		_sphere(self, p, Vector3(0.16, 0.2, 0.16), _mat(Color("#f0d17e") if i % 2 == 0 else Color("#e9a0a0")), 8)
	for x in [-7.0, 7.2]:
		_cylinder(self, Vector3(x, 1.35, 4.2), 0.07, 0.09, 1.2, _mat(WOOD), 8)
		_sphere(self, Vector3(x, 2.05, 4.2), Vector3(0.32, 0.36, 0.32), _mat(Color("#ffd98a"), 0.22, 0.1), 10)
