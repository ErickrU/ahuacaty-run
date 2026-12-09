extends Node3D
# Fantasma: otro jugador de la carrera en línea. Es el mismo modelo de Ahuacaty
# pintado de su color, con el nombre encima y sin colisión: se mueve hacia la
# última posición que mandó el servidor (20 veces por segundo) suavizando el
# trayecto, y copia su animación (quieto / corriendo), si está «muerto»
# (desaparece hasta que reaparece en su checkpoint) o si celebra en la meta.
#
# Los crea red.gd debajo de /root/Red/Fantasmas, fuera de la escena del nivel,
# para que sobrevivan cuando el nivel se recarga al morir.
const CAMINANDO := 1
const MUERTO := 2
const CELEBRANDO := 4
const SUAVIZADO := 14.0        # cuanto mayor, más pegado a la posición recibida
const SALTO_TELETRANSPORTE := 8.0  # m: más lejos que esto, se salta sin interpolar

@onready var modelo: Node3D = $Modelo
@onready var etiqueta: Label3D = $Nombre

var objetivo := Vector3.ZERO
var giro_objetivo := 0.0
var bits := 0
var anim: AnimationPlayer
var _giro_celebracion := 0.0


func _ready() -> void:
	anim = modelo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	objetivo = global_position
	if anim:
		anim.play("Idle")


func configurar(nombre: String, color: Color) -> void:
	etiqueta.text = nombre
	etiqueta.modulate = color
	pintar(modelo, color)


func actualizar(posicion: Vector3, giro: float, nuevos_bits: int) -> void:
	if posicion.distance_to(objetivo) > SALTO_TELETRANSPORTE:
		global_position = posicion
	objetivo = posicion
	giro_objetivo = giro
	bits = nuevos_bits


func _process(delta: float) -> void:
	var peso := minf(1.0, SUAVIZADO * delta)
	global_position = global_position.lerp(objetivo, peso)
	visible = (bits & MUERTO) == 0
	if bits & CELEBRANDO:
		_giro_celebracion += delta * TAU * 1.5
		modelo.rotation.y = _giro_celebracion
		modelo.position.y = absf(sin(_giro_celebracion * 0.5)) * 0.8
	else:
		modelo.rotation.y = lerp_angle(modelo.rotation.y, giro_objetivo, peso)
		modelo.position.y = 0.0
	if anim == null:
		return
	var quiere := "WALK" if (bits & CAMINANDO) and not (bits & CELEBRANDO) else "Idle"
	if anim.current_animation != quiere:
		anim.play(quiere, 0.15)


# Tiñe el cuerpo del Fall Guy (la superficie blanca sin textura) con el color
# del jugador; la cara, la hoja y el hueso conservan su textura. También lo usa
# jugador.gd para pintar al jugador local con su color en las carreras.
static func pintar(nodo: Node, color: Color) -> void:
	for malla in nodo.find_children("*", "MeshInstance3D", true, false):
		var m := malla as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var original := m.mesh.surface_get_material(i) as BaseMaterial3D
			if original == null or original.albedo_texture != null:
				continue
			var copia := original.duplicate() as BaseMaterial3D
			copia.albedo_color = color
			m.set_surface_override_material(i, copia)
