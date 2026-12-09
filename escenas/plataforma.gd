@tool
extends StaticBody3D
# Plataforma fija del circuito. La malla y la colisión se construyen solas a
# partir de `tamano`, `color` y `patron`, así que en el Inspector basta con
# cambiar esos tres valores (también se ve en el editor).
#
#   tamano  ancho (X) × grosor (Y) × profundidad (Z); el origen es el centro
#   color   color plano estilo Fall Guys
#   patron  LISO o CUADROS (franja de salida / meta)
#   radio   redondeo de las aristas (el look inflable)
#   resbaladiza  hielo: el jugador patina encima (ver jugador.gd) y se dibuja brillante

enum Patron { LISO, CUADROS }

const SHADER_CUADROS := preload("res://escenas/materiales/cuadros.gdshader")
const Mallas := preload("res://escenas/mallas.gd")

@export var tamano: Vector3 = Vector3(4, 1, 4):
	set(valor):
		tamano = valor.max(Vector3(0.1, 0.05, 0.1))
		_reconstruir()
@export var color: Color = Color(1.0, 0.45, 0.7):
	set(valor):
		color = valor
		_reconstruir()
@export var patron: Patron = Patron.LISO:
	set(valor):
		patron = valor
		_reconstruir()
@export var radio: float = 0.28:
	set(valor):
		radio = maxf(valor, 0.0)
		_reconstruir()
@export var resbaladiza: bool = false:
	set(valor):
		resbaladiza = valor
		_reconstruir()

static var _materiales: Dictionary = {}

var _malla: MeshInstance3D
var _forma: CollisionShape3D


func _ready() -> void:
	add_to_group("plataformas")
	_reconstruir()


static var _material_hielo: StandardMaterial3D


# Hielo: azul claro, liso y con algo de transparencia
static func material_hielo() -> Material:
	if _material_hielo == null:
		_material_hielo = StandardMaterial3D.new()
		_material_hielo.albedo_color = Color(0.72, 0.9, 1.0, 0.92)
		_material_hielo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material_hielo.roughness = 0.08
		_material_hielo.metallic = 0.1
		_material_hielo.emission_enabled = true
		_material_hielo.emission = Color(0.5, 0.8, 1.0)
		_material_hielo.emission_energy_multiplier = 0.08
	return _material_hielo


func _reconstruir() -> void:
	if not is_inside_tree():
		return
	if _malla == null:
		_malla = get_node_or_null("Malla") as MeshInstance3D
		if _malla == null:
			_malla = MeshInstance3D.new()
			_malla.name = "Malla"
			add_child(_malla)
	if _forma == null:
		_forma = get_node_or_null("Forma") as CollisionShape3D
		if _forma == null:
			_forma = CollisionShape3D.new()
			_forma.name = "Forma"
			add_child(_forma)
	_malla.mesh = malla_para(tamano, radio)
	_malla.set_surface_override_material(0, material_hielo() if resbaladiza else material_para(color, patron))
	if resbaladiza and not is_in_group("hielo"):
		add_to_group("hielo")
	elif not resbaladiza and is_in_group("hielo"):
		remove_from_group("hielo")
	var forma := BoxShape3D.new()
	forma.size = tamano
	_forma.shape = forma


# Caja redondeada (o normal si el radio es 0); las mallas se comparten por tamaño
static func malla_para(tam: Vector3, r: float) -> Mesh:
	var r_max := minf(tam.x, minf(tam.y, tam.z)) * 0.45
	if r <= 0.001 or r_max <= 0.01:
		var caja := BoxMesh.new()
		caja.size = tam
		return caja
	return Mallas.caja_redondeada(tam, minf(r, r_max))


# Los materiales se comparten entre todas las plataformas del mismo color
static func material_para(c: Color, p: Patron) -> Material:
	var clave := "%s|%d" % [c.to_html(), p]
	if not _materiales.has(clave):
		if p == Patron.CUADROS:
			var shader := ShaderMaterial.new()
			shader.shader = SHADER_CUADROS
			shader.set_shader_parameter("color_a", Color(0.96, 0.96, 0.98))
			shader.set_shader_parameter("color_b", c)
			shader.set_shader_parameter("escala", 1.0)
			_materiales[clave] = shader
		else:
			var material := StandardMaterial3D.new()
			material.albedo_color = c
			material.roughness = 0.7
			_materiales[clave] = material
	return _materiales[clave]
