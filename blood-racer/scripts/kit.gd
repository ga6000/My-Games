extends RefCounted
# Low-poly mesh helpers. Everything is flat boxes with vertex colours, so there are no textures to load.

const STONE := Color("8d8296")
const STONE_DARK := Color("4a4560")
const TRIM := Color("cfc3b4")
const IRON := Color("59606f")
const IRON_LIGHT := Color("9aa3b4")
const BONE := Color("e2d6bd")
const BLOOD := Color("d3122f")
const BLOOD_DEEP := Color("7a0a22")
const HORIZON := Color("4b6a80")
const ZENITH := Color("0f1428")
const WELL := Color("4f7886")
const WELL_DEEP := Color("2c3f5c")
const GOLD := Color("d9a441")
const P_COLORS := [Color("3fc8dc"), Color("f0a92e")]
const SUN := Vector3(0.45, 0.8, 0.4)

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var baked := false  # true = light is painted into the vertex colours (static world)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	if baked:
		var l := maxf(n.dot(SUN.normalized()), 0.0)
		var shade := Color(0.42, 0.44, 0.62).lerp(Color(1.08, 1.02, 0.96), l)
		col = Color(col.r * shade.r, col.g * shade.g, col.b * shade.b)
	for p: Vector3 in [a, b, c, a, c, d]:
		verts.append(p)
		norms.append(n)
		cols.append(col)

# A box whose top and bottom can be scaled separately, so it can also be a wedge, spike or crystal.
func box(center: Vector3, size: Vector3, col: Color, top := 1.0, bottom := 1.0, basis := Basis()) -> void:
	var h := size * 0.5
	var p: Array[Vector3] = []
	for y in [-1.0, 1.0]:
		var s: float = top if y > 0 else bottom
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			p.append(center + basis * Vector3(q.x * h.x * s, y * h.y, q.y * h.z * s))
	quad(p[4], p[5], p[6], p[7], col)
	quad(p[3], p[2], p[1], p[0], col)
	for i in 4:
		var j := (i + 1) % 4
		quad(p[i], p[j], p[j + 4], p[i + 4], col)

func mesh(mat: Material) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	return m

static func mat(lit: bool, fog := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if lit else BaseMaterial3D.SHADING_MODE_UNSHADED
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.disable_fog = not fog
	return m

static func inst(parent: Node, m: Mesh, pos := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(i)
	i.position = pos
	return i
