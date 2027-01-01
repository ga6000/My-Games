extends RefCounted
# Low-poly mesh helpers and the game's only colours: white, black and red.
# Bright red means "use this": strike it, drop through it, pick it up. Dark red is the world filling with blood.

const PAPER := Color("f4f1ea")
const INK := Color("0d0b0d")
const RED := Color("ff1f35")
const IRON := Color("3a383a")
const IRON_LIGHT := Color("8f8c8c")
const BONE := Color("efeae0")
const BLOOD := Color("d3122f")
const BLOOD_DEEP := Color("5c0714")
const GOLD := BLOOD
const P_COLORS := [INK, PAPER, Color("8a8586"), Color("a30f24")]   # black, white, ash, blood
const SUN := Vector3(0.45, 0.8, 0.4)
const STONE_TILE := 0
const BRICK := 1
const MACHINE := 2
const HIDE := 3

static var STONE := Color("d8d5d0")
static var STONE_DARK := Color("8a8788")
static var TRIM := INK
static var WELL := PAPER          # wall at the top of the stage, and at the bottom
static var WELL_DEEP := Color("d8d5d0")
static var HORIZON := PAPER       # fog at the top, and at the bottom
static var ZENITH := Color("d8d5d0")
static var RED_TOP := 0.0         # how much of the wall bleeds, top and bottom
static var RED_DEEP := 0.05
static var DARK := false          # the world is darker than it is light, so marks and outlines turn white
static var FOG := 90.0            # metres at which the fog is solid
static var SHADE := 0.5           # how dark the side away from the sun gets

static func palette(c: Array) -> void:
	WELL = Color(c[0])
	WELL_DEEP = Color(c[1])
	HORIZON = Color(c[2])
	ZENITH = Color(c[3])
	STONE = Color(c[4])
	STONE_DARK = Color(c[5])
	TRIM = Color(c[6])
	RED_TOP = c[7]
	RED_DEEP = c[8]
	FOG = c[9]
	SHADE = c[10]
	DARK = WELL.v < 0.4
	mat(false).set_shader_parameter("grain", c[11])
	mat(true).set_shader_parameter("grain", c[11])
	hull_mat.set_shader_parameter("ink", PAPER if DARK else INK)

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var uvs := PackedVector2Array()
var tiles := PackedVector2Array()
var tile := STONE_TILE    # which texture the next pieces use
var baked := false        # true = light is painted into the vertex colours (static world)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	if baked:
		var l := maxf(n.dot(SUN.normalized()), 0.0)
		var s := lerpf(SHADE, 1.06, l) if n.y > -0.5 else SHADE * 0.3
		col = Color(col.r * s, col.g * s, col.b * s)
	# Texture is laid on by size, 2.6 m to a tile, so every surface has the same grain.
	var u := maxf(a.distance_to(d), b.distance_to(c)) / 2.6
	var v := maxf(a.distance_to(b), c.distance_to(d)) / 2.6
	var t := [Vector2(0, v), Vector2(0, 0), Vector2(u, 0), Vector2(u, v)]
	var p := [a, b, c, d]
	for i: int in [0, 1, 2, 0, 2, 3]:
		verts.append(p[i])
		norms.append(n)
		cols.append(col)
		uvs.append(t[i])
		tiles.append(Vector2(tile, 0))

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

# A stack of rings: [height, radius x, radius z, shift z]. Robes, hats, helms, hoods, pipes.
func lathe(rings: Array, sides: int, col: Color, at := Vector3.ZERO, basis := Basis(), turn := 0.0) -> void:
	var pt := func(r: Array, i: int) -> Vector3:
		var a := (i + turn) * TAU / sides
		return at + basis * Vector3(cos(a) * r[1], r[0], sin(a) * r[2] + (r[3] if r.size() > 3 else 0.0))
	for i in range(1, sides - 1, 2):   # lids
		quad(pt.call(rings[-1], 0), pt.call(rings[-1], i), pt.call(rings[-1], i + 1), pt.call(rings[-1], i + 2), col)
		quad(pt.call(rings[0], i + 2), pt.call(rings[0], i + 1), pt.call(rings[0], i), pt.call(rings[0], 0), col)
	for j in rings.size() - 1:
		for i in sides:
			quad(pt.call(rings[j], i), pt.call(rings[j], i + 1), pt.call(rings[j + 1], i + 1), pt.call(rings[j + 1], i), col)

# The same as mesh(), cut into storeys of this height, so a camera only draws the part of the well it can see.
func storeys(mat: Material, tall: float) -> Array:
	var parts := {}
	for i in range(0, verts.size(), 6):
		var key := floori((verts[i].y + verts[i + 2].y) * 0.5 / tall)
		if not parts.has(key):
			parts[key] = new()
		var q: RefCounted = parts[key]
		q.verts.append_array(verts.slice(i, i + 6))
		q.norms.append_array(norms.slice(i, i + 6))
		q.cols.append_array(cols.slice(i, i + 6))
		q.uvs.append_array(uvs.slice(i, i + 6))
		q.tiles.append_array(tiles.slice(i, i + 6))
	return parts.values().map(func(q): return q.mesh(mat))

func mesh(mat: Material) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = tiles
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	return m

# PS1 habits: corners snap to a coarse grid, textures slide a little, pixels are big.
const WORLD := """
shader_type spatial;
render_mode unshaded;
uniform sampler2D art : filter_nearest, repeat_disable;
uniform bool lit = false;
uniform float grain = 1.0;
uniform float dirty = 1.0;
varying float w;
varying vec2 cell;
void vertex() {
	if (lit) {
		vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
		COLOR.rgb *= mix(0.66, 1.1, max(dot(n, normalize(vec3(0.45, 0.8, 0.4))), 0.0));
	}
	cell = UV2;
	vec4 p = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (p.w > 0.5) {
		vec2 g = VIEWPORT_SIZE * 0.5;
		p.xy = round(p.xy / p.w * g) / g * p.w;
	}
	w = mix(1.0, max(p.w, 0.2), 0.3);
	UV *= w;
	POSITION = p;
}
void fragment() {
	vec2 uv = UV / w;
	float far = clamp(fwidth(uv.x) * 9.0 + fwidth(uv.y) * 9.0 - 0.4, 0.0, 1.0);
	vec2 f = fract(uv);
	float t = textureLod(art, vec2((f.x * 0.98 + 0.01 + floor(cell.x + 0.5)) / 6.0, f.y), 0.0).r;
	// Filth: big soft stains and runs of damp over everything, from the same picture at another size.
	vec2 g = uv * 0.21 + cell.yy;
	vec2 h = vec2(fract(g.x) * 0.98 + 4.01, fract(g.y));
	float s = textureLod(art, vec2(h.x / 6.0, h.y), 0.0).r;
	vec2 i = fract(uv * vec2(0.37, 0.11) + 0.3);
	float run = textureLod(art, vec2((i.x * 0.98 + 5.01) / 6.0, i.y), 0.0).r;
	float dirt = mix(1.0, s * run, dirty * grain) * (1.0 + 0.5 * dirty * grain);  // stains darken, the clean parts make up for it
	ALBEDO = pow(COLOR.rgb * mix(1.0, mix(t, 0.86, far) * 1.12, grain) * dirt, vec3(2.2));
}
"""
const HULL := """
shader_type spatial;
render_mode unshaded, cull_front;
uniform vec4 ink : source_color = vec4(0.0, 0.0, 0.0, 1.0);
void vertex() {
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * clamp(d * 0.0045, 0.018, 0.09);
}
void fragment() { ALBEDO = ink.rgb; }
"""
static var mats := {}
static var hull_mat := _shader(HULL)

static func _shader(code: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	return m

static func mat(lit: bool, outline := false, grain := 1.0) -> ShaderMaterial:
	var key := [lit, outline, grain]
	if not mats.has(key):
		var m := _shader(WORLD)
		m.set_shader_parameter("art", preload("res://art.png"))
		m.set_shader_parameter("lit", lit)
		m.set_shader_parameter("grain", grain)
		if outline:
			m.next_pass = hull_mat
		mats[key] = m
	return mats[key]

# Flat bright things that shine through the fog: rings, sparks, signs.
static func glow() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	return m

# Dissolves right in front of a camera, so passing through it never fills the screen.
static func near_fade(m: StandardMaterial3D) -> StandardMaterial3D:
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = 1.5
	m.distance_fade_max_distance = 4.5
	return m

# The last step for each view: only white, black and red come out, dithered between a few steps of each.
const PRINT := """
shader_type canvas_item;
const mat4 BAYER = mat4(vec4(0., 8., 2., 10.), vec4(12., 4., 14., 6.), vec4(3., 11., 1., 9.), vec4(15., 7., 13., 5.));
const vec3 PAPER = vec3(0.957, 0.945, 0.918);
const vec3 INK = vec3(0.045, 0.038, 0.045);
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	ivec2 p = ivec2(UV / TEXTURE_PIXEL_SIZE) % 4;
	float d = (BAYER[p.x][p.y] + 0.5) / 16.0 - 0.5;
	float red = (c.r - max(c.g, c.b)) / (c.r + 0.02);
	float v = dot(c, vec3(0.3, 0.59, 0.11));
	float g = clamp(floor(v * 7.0 + 0.5 + d * 0.8) / 7.0, 0.0, 1.0);
	vec3 grey = mix(INK, PAPER, g);
	float q = clamp(floor(c.r * 5.0 + 0.5 + d * 0.8) / 5.0, 0.0, 1.0);
	vec3 blood = mix(INK, vec3(1.0, 0.11, 0.19), q);
	COLOR = vec4(red + d * 0.25 > 0.42 ? blood : grey, 1.0);
}
"""

static func inst(parent: Node, m: Mesh, pos := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(i)
	i.position = pos
	return i
