@tool
extends Node3D
# Lanzador: un cañón a un lado del camino que dispara proyectiles (bolas de
# nieve o albóndigas) en parábola hacia el otro lado. Los proyectiles rebotan
# una vez en el suelo y se deshacen; si tocan a Ahuacaty lo empujan. Colócalo
# con la base sobre el suelo, apuntando hacia -Z local (gira el nodo para
# apuntar a donde quieras).
#
# En el Inspector: tipo (NIEVE o ALBONDIGA), intervalo, angulo, alcance (a qué
# distancia horizontal debe dar el primer bote: la velocidad se calcula sola para
# que el proyectil cruce el camino a la altura del jugador), fase y fuerza del
# golpe. Con alcance 0 se usa velocidad tal cual.

const Mallas := preload("res://escenas/mallas.gd")
const Plataforma := preload("res://escenas/plataforma.gd")
const Sfx := preload("res://escenas/sfx.gd")
const Efectos := preload("res://escenas/efectos.gd")

enum Tipo { NIEVE, ALBONDIGA }

@export var tipo: Tipo = Tipo.NIEVE:
	set(v):
		tipo = v
		_construir()
@export var intervalo: float = 2.2
@export var fase: float = 0.0
@export var velocidad: float = 11.0
@export var angulo: float = 20.0
@export var alcance: float = 0.0
@export var radio_proyectil: float = 0.6
@export var fuerza: float = 12.0

const GRAVEDAD := 18.0
const ALTURA_CANON := 1.0   # pivote del cañón sobre la base
const LARGO_CANON := 2.2    # de la base del tubo a la boca

var _canon: Node3D
var _tiempo := 0.0
var _proyectiles: Array = []  # [nodo, velocidad, rebotes]
var _malla_proyectil: Mesh
var _material_proyectil: Material


func _ready() -> void:
	_construir()
	if Engine.is_editor_hint():
		return
	_tiempo = intervalo - fase


func _construir() -> void:
	if not is_inside_tree():
		return
	for hijo in get_children():
		hijo.queue_free()
	var color_canon := Color(0.45, 0.75, 1.0) if tipo == Tipo.NIEVE else Color(0.55, 0.36, 0.3)
	var metal := Plataforma.material_para(color_canon, Plataforma.Patron.LISO)
	var amarillo := Plataforma.material_para(Color(1.0, 0.85, 0.3), Plataforma.Patron.LISO)
	var base := MeshInstance3D.new()
	base.mesh = Mallas.cilindro_redondeado(1.0, 0.6, 0.2)
	base.set_surface_override_material(0, Plataforma.material_para(Color(0.3, 0.31, 0.38), Plataforma.Patron.LISO))
	base.position.y = 0.3
	add_child(base)
	_canon = Node3D.new()
	_canon.name = "Canon"
	_canon.position.y = ALTURA_CANON
	_canon.rotation.x = deg_to_rad(angulo)   # positivo = la boca sube (el tubo apunta a -Z)
	add_child(_canon)
	var tubo := MeshInstance3D.new()
	tubo.mesh = Mallas.cilindro_redondeado(0.55, 2.2, 0.2)
	tubo.set_surface_override_material(0, metal)
	tubo.rotation.x = PI / 2.0
	tubo.position.z = -0.8
	_canon.add_child(tubo)
	var boca := MeshInstance3D.new()
	boca.mesh = Mallas.cilindro_redondeado(0.62, 0.35, 0.12)
	boca.set_surface_override_material(0, amarillo)
	boca.rotation.x = PI / 2.0
	boca.position.z = -1.85
	_canon.add_child(boca)
	var bola := MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = 0.7
	esfera.height = 1.4
	esfera.material = metal
	bola.mesh = esfera
	_canon.add_child(bola)
	# Malla del proyectil (compartida)
	var esfera_p := SphereMesh.new()
	esfera_p.radius = radio_proyectil
	esfera_p.height = radio_proyectil * 2.0
	esfera_p.radial_segments = 20
	esfera_p.rings = 10
	_malla_proyectil = esfera_p
	var mat := StandardMaterial3D.new()
	if tipo == Tipo.NIEVE:
		mat.albedo_color = Color(0.97, 0.99, 1.0)
		mat.roughness = 1.0
	else:
		mat.albedo_color = Color(0.5, 0.3, 0.22)
		mat.roughness = 0.6
	_material_proyectil = mat


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_tiempo += delta
	if _tiempo >= intervalo:
		_tiempo = 0.0
		_disparar()
	for p in _proyectiles.duplicate():
		var nodo: Node3D = p[0]
		var v: Vector3 = p[1]
		v.y -= GRAVEDAD * delta
		nodo.global_position += v * delta
		nodo.rotate_x(-v.length() / radio_proyectil * delta * 0.5)
		# Suelo: altura del lanzador. Rebota una vez y luego se deshace
		if nodo.global_position.y < global_position.y + radio_proyectil and v.y < 0.0:
			if p[2] == 0:
				v.y = -v.y * 0.45
				v.x *= 0.8
				v.z *= 0.8
				p[2] = 1
				nodo.global_position.y = global_position.y + radio_proyectil
				Efectos.polvo(get_parent(), nodo.global_position - Vector3(0, radio_proyectil * 0.8, 0), 8,
					Color(1, 1, 1, 0.9) if tipo == Tipo.NIEVE else Color(0.55, 0.35, 0.25, 0.9))
				Sfx.tocar("aterrizar", -14.0, 0.8)
			else:
				_deshacer(nodo)
				_proyectiles.erase(p)
				continue
		p[1] = v
		if nodo.global_position.y < global_position.y - 15.0 or nodo.global_position.distance_to(global_position) > 60.0:
			_proyectiles.erase(p)
			nodo.queue_free()


func _disparar() -> void:
	var nodo := Node3D.new()
	nodo.name = "Proyectil"
	get_parent().add_child(nodo)
	var boca := _canon.global_position + _canon.global_transform.basis * Vector3(0, 0, -LARGO_CANON)
	nodo.global_position = boca
	var visual := MeshInstance3D.new()
	visual.mesh = _malla_proyectil
	visual.set_surface_override_material(0, _material_proyectil)
	nodo.add_child(visual)
	var zona := Area3D.new()
	zona.collision_layer = 0
	zona.collision_mask = 2
	var forma := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = radio_proyectil * 0.95
	forma.shape = esfera
	zona.add_child(forma)
	nodo.add_child(zona)
	zona.body_entered.connect(_on_proyectil_body_entered.bind(nodo))
	var direccion := (_canon.global_transform.basis * Vector3(0, 0, -1)).normalized()
	_proyectiles.append([nodo, direccion * velocidad_real(), 0])
	# Retroceso del cañón y humo
	_canon.position.z = 0.35
	create_tween().tween_property(_canon, "position:z", 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Efectos.polvo(get_parent(), boca, 8, Color(1, 1, 1, 0.7))
	Sfx.tocar("disparo", -8.0, 1.0 if tipo == Tipo.NIEVE else 0.8)


# Velocidad de salida. Si hay alcance, la justa para que el primer bote caiga a
# esa distancia horizontal del cañón (tiro parabólico desde la boca hasta la
# altura del bote, que es la base del cañón más el radio del proyectil).
func velocidad_real() -> float:
	if alcance <= 0.0:
		return velocidad
	var th := deg_to_rad(angulo)
	var altura := ALTURA_CANON + LARGO_CANON * sin(th) - radio_proyectil   # boca sobre el punto de bote
	var d := alcance - LARGO_CANON * cos(th)                               # horizontal boca → bote
	var denominador := 2.0 * cos(th) * cos(th) * (altura + d * tan(th))
	if d <= 0.0 or denominador <= 0.0:
		return velocidad
	return sqrt(GRAVEDAD * d * d / denominador)


func _deshacer(nodo: Node3D) -> void:
	Efectos.chispas(get_parent(), nodo.global_position, Color(1, 1, 1) if tipo == Tipo.NIEVE else Color(0.55, 0.35, 0.25), 12, 3.5, 0.9)
	nodo.queue_free()


func _on_proyectil_body_entered(body: Node3D, nodo: Node3D) -> void:
	if not body.is_in_group("jugador") or not body.has_method("empujar"):
		return
	for p in _proyectiles:
		if p[0] == nodo:
			var v: Vector3 = p[1]
			v.y = 0.0
			var dir := v.normalized() if v.length() > 0.1 else -global_transform.basis.z
			body.empujar(dir * fuerza + Vector3.UP * 6.0, 0.45, "golpe")
			_proyectiles.erase(p)
			break
	_deshacer(nodo)
