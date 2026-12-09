extends RefCounted
# Efectos visuales pequeños que usan varias escenas (jugador, coleccionables,
# villanos, checkpoints...). Todos se crean en código y se borran solos.
#
#   const Efectos := preload("res://escenas/efectos.gd")
#   Efectos.chispas(nivel, posicion, Color.GOLD)
#   Efectos.polvo(nivel, pies, 10)
#   Efectos.texto_flotante(nivel, posicion, "+10", Color.YELLOW)
#   Efectos.onda(nivel, pies)

const FUENTE := preload("res://fuentes/fredoka_bold.tres")

static var _material_particulas: StandardMaterial3D
static var _malla_particula: SphereMesh
static var _malla_confeti: BoxMesh


# Explosión de partículas que salen en todas direcciones y caen (monedas, pisotón)
static func chispas(padre: Node, posicion: Vector3, color: Color, cantidad: int = 14,
		velocidad: float = 4.0, tamano: float = 1.0) -> void:
	var p := _particulas(cantidad, 0.6, color, tamano)
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, -9.0, 0)
	p.initial_velocity_min = velocidad * 0.6
	p.initial_velocity_max = velocidad
	_colocar(padre, p, posicion)


# Nube de polvo a ras de suelo (aterrizar, pisar una plataforma frágil)
static func polvo(padre: Node, posicion: Vector3, cantidad: int = 10,
		color: Color = Color(0.85, 0.8, 0.7, 0.9)) -> void:
	var p := _particulas(cantidad, 0.5, color, 1.4)
	p.direction = Vector3.UP
	p.spread = 85.0
	p.gravity = Vector3(0, -3.0, 0)
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.6
	p.damping_min = 2.0
	p.damping_max = 3.0
	_colocar(padre, p, posicion)


# Chorro hacia arriba (checkpoint, celebración)
static func fuente(padre: Node, posicion: Vector3, color: Color, cantidad: int = 18) -> void:
	var p := _particulas(cantidad, 0.9, color, 1.0)
	p.direction = Vector3.UP
	p.spread = 30.0
	p.gravity = Vector3(0, -6.0, 0)
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 8.0
	_colocar(padre, p, posicion)


# Confeti de colores que cae despacio (meta, checkpoint). Si continuo = true no se borra.
static func confeti(padre: Node, posicion: Vector3, cantidad: int = 40, continuo: bool = false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = cantidad
	p.lifetime = 2.4
	p.one_shot = not continuo
	p.explosiveness = 0.0 if continuo else 0.9
	p.mesh = _confeti_malla()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(3.5, 0.2, 3.5)
	p.direction = Vector3.UP
	p.spread = 60.0
	p.gravity = Vector3(0, -1.6, 0)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.4
	var gradiente := Gradient.new()
	gradiente.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	gradiente.colors = PackedColorArray([
		Color(1.0, 0.3, 0.4), Color(1.0, 0.85, 0.2), Color(0.3, 0.8, 1.0),
		Color(0.4, 0.95, 0.5), Color(0.9, 0.4, 1.0), Color(1.0, 0.6, 0.2)])
	p.color_initial_ramp = gradiente
	p.emitting = true
	if not continuo:
		p.finished.connect(p.queue_free)
	_colocar(padre, p, posicion, false)
	return p


# Texto 3D que sube y se desvanece ("+10", "Checkpoint")
static func texto_flotante(padre: Node, posicion: Vector3, texto: String, color: Color,
		tamano: int = 96) -> void:
	var etiqueta := Label3D.new()
	etiqueta.text = texto
	etiqueta.font = FUENTE
	etiqueta.font_size = tamano
	etiqueta.outline_size = 18
	etiqueta.pixel_size = 0.012
	etiqueta.modulate = color
	etiqueta.outline_modulate = Color(0.1, 0.05, 0.1)
	etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiqueta.no_depth_test = true
	etiqueta.render_priority = 10
	padre.add_child(etiqueta)
	etiqueta.global_position = posicion
	var tween := etiqueta.create_tween().set_parallel(true)
	tween.tween_property(etiqueta, "global_position:y", posicion.y + 1.6, 0.8) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(etiqueta, "modulate:a", 0.0, 0.35).set_delay(0.45)
	tween.chain().tween_callback(etiqueta.queue_free)


# Anillo que crece y se desvanece en el suelo (doble salto, dash)
static func onda(padre: Node, posicion: Vector3, color: Color = Color(1, 1, 1, 0.8)) -> void:
	var anillo := MeshInstance3D.new()
	var malla := TorusMesh.new()
	malla.inner_radius = 0.35
	malla.outer_radius = 0.5
	malla.rings = 24
	malla.ring_segments = 8
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	malla.material = material
	anillo.mesh = malla
	anillo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(anillo)
	anillo.global_position = posicion + Vector3(0, 0.05, 0)
	anillo.scale = Vector3(0.6, 1.0, 0.6)
	var tween := anillo.create_tween().set_parallel(true)
	tween.tween_property(anillo, "scale", Vector3(2.8, 1.0, 2.8), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.35)
	tween.chain().tween_callback(anillo.queue_free)


# ---------- internos ----------

static func _particulas(cantidad: int, vida: float, color: Color, tamano: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = cantidad
	p.lifetime = vida
	p.mesh = _particula_malla()
	p.color = color
	p.scale_amount_min = 0.7 * tamano
	p.scale_amount_max = 1.3 * tamano
	# Se encoge hasta desaparecer al final de su vida
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 1.0))
	curva.add_point(Vector2(0.7, 0.9))
	curva.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curva
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


static func _colocar(padre: Node, p: CPUParticles3D, posicion: Vector3, borrar_al_final: bool = true) -> void:
	padre.add_child(p)
	p.global_position = posicion
	if borrar_al_final and not p.finished.is_connected(p.queue_free):
		p.finished.connect(p.queue_free)


static func _particula_malla() -> Mesh:
	if _malla_particula == null:
		_malla_particula = SphereMesh.new()
		_malla_particula.radius = 0.09
		_malla_particula.height = 0.18
		_malla_particula.radial_segments = 8
		_malla_particula.rings = 4
		_malla_particula.material = _material()
	return _malla_particula


static func _confeti_malla() -> Mesh:
	if _malla_confeti == null:
		_malla_confeti = BoxMesh.new()
		_malla_confeti.size = Vector3(0.22, 0.04, 0.14)
		_malla_confeti.material = _material()
	return _malla_confeti


# Material compartido: toma el color de cada partícula
static func _material() -> StandardMaterial3D:
	if _material_particulas == null:
		_material_particulas = StandardMaterial3D.new()
		_material_particulas.vertex_color_use_as_albedo = true
		_material_particulas.roughness = 0.8
	return _material_particulas
